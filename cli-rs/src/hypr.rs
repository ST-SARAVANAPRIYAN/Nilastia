use std::env;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::sync::OnceLock;

use serde_json::Value;

fn socket_path() -> String {
    let runtime = env::var("XDG_RUNTIME_DIR").unwrap_or_default();
    let sig = env::var("HYPRLAND_INSTANCE_SIGNATURE").unwrap_or_default();
    format!("{runtime}/hypr/{sig}/.socket.sock")
}

pub fn socket2_path() -> String {
    let runtime = env::var("XDG_RUNTIME_DIR").unwrap_or_default();
    let sig = env::var("HYPRLAND_INSTANCE_SIGNATURE").unwrap_or_default();
    format!("{runtime}/hypr/{sig}/.socket2.sock")
}

pub fn message_raw(msg: &str, is_json: bool) -> Result<String, String> {
    let path = socket_path();
    let mut stream = UnixStream::connect(&path).map_err(|e| e.to_string())?;
    let payload = if is_json {
        format!("j/{msg}")
    } else {
        msg.to_string()
    };
    stream
        .write_all(payload.as_bytes())
        .map_err(|e| e.to_string())?;
    let mut resp = String::new();
    stream.read_to_string(&mut resp).map_err(|e| e.to_string())?;
    Ok(resp)
}

pub fn message_json(msg: &str) -> Result<Value, String> {
    let raw = message_raw(msg, true)?;
    serde_json::from_str(&raw).map_err(|e| e.to_string())
}

pub fn is_lua_config() -> bool {
    static CACHE: OnceLock<bool> = OnceLock::new();
    *CACHE.get_or_init(|| {
        message_json("status")
            .ok()
            .and_then(|v| v.get("configProvider").and_then(|p| p.as_str()).map(|s| s == "lua"))
            .unwrap_or(false)
    })
}

pub fn dispatch(dispatcher: &str, args: &[&str]) -> bool {
    if is_lua_config() {
        let lua_cmd = match dispatcher {
            "togglespecialworkspace" => {
                if let Some(first) = args.first() {
                    Some(format!("hl.dsp.workspace.toggle_special(\"{first}\")"))
                } else {
                    Some("hl.dsp.workspace.toggle_special()".to_string())
                }
            }
            "movetoworkspacesilent" => {
                if let Some(first) = args.first() {
                    let parts: Vec<&str> = first.split(',').collect();
                    if parts.len() >= 2 {
                        let ws = parts[0];
                        let addr = parts[1].replace("address:", "");
                        Some(format!(
                            "hl.dsp.window.move({{window = \"address:{addr}\", workspace = \"{ws}\", follow = false}})"
                        ))
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
            "exec" => {
                let joined = args.join(" ").replace('\\', "\\\\").replace('"', "\\\"");
                Some(format!("hl.dsp.exec_cmd(\"{joined}\")"))
            }
            _ => None,
        };
        if let Some(cmd) = lua_cmd {
            return message_raw(&format!("dispatch {cmd}"), false)
                .map(|r| r == "ok")
                .unwrap_or(false);
        }
    }

    let joined = args.join(" ");
    let full = if joined.is_empty() {
        format!("dispatch {dispatcher}")
    } else {
        format!("dispatch {dispatcher} {joined}")
    };
    message_raw(&full, false)
        .map(|r| r == "ok")
        .unwrap_or(false)
}
