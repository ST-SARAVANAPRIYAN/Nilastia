use std::collections::HashMap;
use std::io::{BufRead, BufReader};
use std::os::unix::net::UnixStream;
use std::time::{SystemTime, UNIX_EPOCH};

use regex::Regex;
use serde_json::Value;

use crate::hypr;
use crate::io::{error, info, warn};
use crate::paths::get_config;

struct WindowRule {
    name: String,
    match_type: String,
    width: String,
    height: String,
    actions: Vec<String>,
}

fn now_secs() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs_f64())
        .unwrap_or(0.0)
}

fn load_rules() -> Vec<WindowRule> {
    let default_rules = vec![
        WindowRule {
            name: "(Bitwarden".into(),
            match_type: "titleContains".into(),
            width: "20%".into(),
            height: "54%".into(),
            actions: vec!["float".into(), "center".into()],
        },
        WindowRule {
            name: "^[Pp]icture(-| )in(-| )[Pp]icture$".into(),
            match_type: "titleRegex".into(),
            width: String::new(),
            height: String::new(),
            actions: vec!["pip".into()],
        },
    ];

    let cfg = get_config();
    if let Some(rules_arr) = cfg
        .get("resizer")
        .and_then(|r| r.get("rules"))
        .and_then(|r| r.as_array())
    {
        let mut out = Vec::new();
        for rc in rules_arr {
            let (Some(name), Some(mt), Some(w), Some(h), Some(acts)) = (
                rc.get("name").and_then(|v| v.as_str()),
                rc.get("matchType").and_then(|v| v.as_str()),
                rc.get("width").and_then(|v| v.as_str()),
                rc.get("height").and_then(|v| v.as_str()),
                rc.get("actions").and_then(|v| v.as_array()),
            ) else {
                warn("invalid config, falling back to default rules");
                return default_rules;
            };
            out.push(WindowRule {
                name: name.into(),
                match_type: mt.into(),
                width: w.into(),
                height: h.into(),
                actions: acts
                    .iter()
                    .filter_map(|x| x.as_str().map(str::to_string))
                    .collect(),
            });
        }
        return out;
    }

    default_rules
}

fn make_resize_cmd(w: &str, h: &str, address: &str) -> String {
    if hypr::is_lua_config() {
        format!("dispatch hl.dsp.window.resize({{x = {w}, y = {h}, exact = true, window = \"address:{address}\"}})")
    } else {
        format!("dispatch resizewindowpixel exact {w} {h},address:{address}")
    }
}

fn make_move_cmd(x: i64, y: i64, address: &str) -> String {
    if hypr::is_lua_config() {
        format!("dispatch hl.dsp.window.move({{x = {x}, y = {y}, window = \"address:{address}\"}})")
    } else {
        format!("dispatch movewindowpixel exact {x} {y},address:{address}")
    }
}

fn make_float_cmd(address: &str) -> String {
    if hypr::is_lua_config() {
        format!("dispatch hl.dsp.window.float({{action = \"toggle\", window = \"address:{address}\"}})")
    } else {
        format!("dispatch togglefloating address:{address}")
    }
}

fn make_center_cmd() -> &'static str {
    if hypr::is_lua_config() {
        "dispatch hl.dsp.window.center()"
    } else {
        "dispatch centerwindow"
    }
}

fn batch_cmds(cmds: &[String]) {
    if cmds.is_empty() {
        return;
    }
    let payload = format!("[[BATCH]]{}", cmds.join(";"));
    let _ = hypr::message_raw(&payload, false);
}

fn get_clients() -> Vec<Value> {
    hypr::message_json("clients")
        .ok()
        .and_then(|v| v.as_array().cloned())
        .unwrap_or_default()
}

fn apply_pip(window_id: &str) {
    let address = format!("0x{window_id}");
    let clients = get_clients();
    let Some(win) = clients
        .iter()
        .find(|c| c.get("address").and_then(|a| a.as_str()) == Some(&address))
    else {
        return;
    };
    if !win.get("floating").and_then(|f| f.as_bool()).unwrap_or(false) {
        return;
    }
    let ws_name = win
        .get("workspace")
        .and_then(|w| w.get("name"))
        .and_then(|n| n.as_str())
        .unwrap_or("");
    let workspaces = hypr::message_json("workspaces")
        .ok()
        .and_then(|v| v.as_array().cloned())
        .unwrap_or_default();
    let Some(ws) = workspaces
        .iter()
        .find(|w| w.get("name").and_then(|n| n.as_str()) == Some(ws_name))
    else {
        return;
    };
    let mon_id = ws.get("monitorID").and_then(|i| i.as_i64());
    let monitors = hypr::message_json("monitors")
        .ok()
        .and_then(|v| v.as_array().cloned())
        .unwrap_or_default();
    let Some(mon) = monitors
        .iter()
        .find(|m| m.get("id").and_then(|i| i.as_i64()) == mon_id)
    else {
        return;
    };
    let Some(size) = win.get("size").and_then(|s| s.as_array()) else {
        return;
    };
    if size.len() < 2 {
        return;
    }
    let w = size[0].as_f64().unwrap_or(0.0);
    let h = size[1].as_f64().unwrap_or(0.0);
    let mh = mon.get("height").and_then(|v| v.as_f64()).unwrap_or(1080.0);
    let mw = mon.get("width").and_then(|v| v.as_f64()).unwrap_or(1920.0);
    let ms = mon.get("scale").and_then(|v| v.as_f64()).unwrap_or(1.0);
    let mx = mon.get("x").and_then(|v| v.as_f64()).unwrap_or(0.0);
    let my = mon.get("y").and_then(|v| v.as_f64()).unwrap_or(0.0);

    if h <= 0.0 || ms <= 0.0 {
        return;
    }
    let mh = mh / ms;
    let mw = mw / ms;
    let factor = mh / 4.0 / h;
    let sw = ((w * factor) as i64).max(200);
    let sh = ((h * factor) as i64).max(150);
    let offset = mw.min(mh) * 0.03;
    let move_x = (mx + mw - sw as f64 - offset) as i64;
    let move_y = (my + mh - sh as f64 - offset) as i64;

    batch_cmds(&[
        make_resize_cmd(&sw.to_string(), &sh.to_string(), &address),
        make_move_cmd(move_x, move_y, &address),
    ]);
    info(&format!(
        "Applied PiP action to window {address}: {sw}x{sh} at ({move_x}, {move_y})"
    ));
}

fn apply_actions(window_id: &str, width: &str, height: &str, actions: &[String]) {
    if actions.iter().any(|a| a == "pip") {
        apply_pip(window_id);
        return;
    }
    let address = format!("0x{window_id}");
    let mut cmds = Vec::new();
    if actions.iter().any(|a| a == "float") {
        let floating = get_clients()
            .iter()
            .find(|c| c.get("address").and_then(|a| a.as_str()) == Some(&address))
            .and_then(|c| c.get("floating").and_then(|f| f.as_bool()))
            .unwrap_or(false);
        if !floating {
            cmds.push(make_float_cmd(&address));
        }
    }
    cmds.push(make_resize_cmd(width, height, &address));
    if actions.iter().any(|a| a == "center") {
        cmds.push(make_center_cmd().to_string());
    }
    batch_cmds(&cmds);
}

fn match_rule<'a>(rules: &'a [WindowRule], title: &str, initial_title: &str) -> Option<&'a WindowRule> {
    for r in rules {
        let ok = match r.match_type.as_str() {
            "initialTitle" => initial_title == r.name,
            "titleContains" => title.contains(&r.name),
            "titleExact" => title == r.name,
            "titleRegex" => Regex::new(&r.name)
                .map(|re| re.is_match(title))
                .unwrap_or(false),
            _ => false,
        };
        if ok {
            return Some(r);
        }
    }
    None
}

pub fn run(
    daemon: bool,
    pattern: Option<String>,
    match_type: Option<String>,
    width: Option<String>,
    height: Option<String>,
    actions: Option<String>,
) {
    let rules = load_rules();
    if daemon {
        let sock_path = hypr::socket2_path();
        let Ok(stream) = UnixStream::connect(&sock_path) else {
            error(&format!("Failed to connect to Hyprland socket2 at {sock_path}"));
            return;
        };
        info("Resizer daemon started.");
        let mut timeouts: HashMap<String, f64> = HashMap::new();
        let reader = BufReader::new(stream);
        for line in reader.lines().map_while(Result::ok) {
            if line.starts_with("windowtitle") || line.starts_with("openwindow") {
                let payload = line
                    .split_once(">>>")
                    .or_else(|| line.split_once(">>"))
                    .map(|x| x.1)
                    .unwrap_or("");
                let parts: Vec<&str> = payload.splitn(4, ',').collect();
                let win_id = parts.first().copied().unwrap_or("").trim_start_matches("0x");
                if win_id.is_empty() {
                    continue;
                }
                let now = now_secs();
                if timeouts.get(win_id).copied().unwrap_or(0.0) + 1.0 > now {
                    continue;
                }
                timeouts.insert(win_id.to_string(), now);
                let title = parts.last().copied().unwrap_or("");
                if let Some(rule) = match_rule(&rules, title, title) {
                    apply_actions(win_id, &rule.width, &rule.height, &rule.actions);
                }
            }
        }
        return;
    }

    let Some(pat) = pattern else {
        info("Usage: nilastia resizer [--daemon | active | pip | <pattern> <match_type> <w> <h> [actions]]");
        return;
    };

    if pat == "pip" {
        if let Ok(win) = hypr::message_json("activewindow") {
            if let Some(addr) = win.get("address").and_then(|a| a.as_str()) {
                apply_pip(addr.trim_start_matches("0x"));
            }
        }
        return;
    }

    if pat == "active" {
        if let Ok(win) = hypr::message_json("activewindow") {
            let addr = win.get("address").and_then(|a| a.as_str()).unwrap_or("");
            let title = win.get("title").and_then(|t| t.as_str()).unwrap_or("");
            let init = win
                .get("initialTitle")
                .and_then(|t| t.as_str())
                .unwrap_or("");
            if let Some(rule) = match_rule(&rules, title, init) {
                apply_actions(
                    addr.trim_start_matches("0x"),
                    &rule.width,
                    &rule.height,
                    &rule.actions,
                );
            }
        }
        return;
    }

    let mt = match_type.unwrap_or_else(|| "titleContains".into());
    let w = width.unwrap_or_else(|| "50%".into());
    let h = height.unwrap_or_else(|| "50%".into());
    let acts: Vec<String> = actions
        .unwrap_or_else(|| "float,center".into())
        .split(',')
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .collect();
    let rule = WindowRule {
        name: pat,
        match_type: mt,
        width: w,
        height: h,
        actions: acts,
    };
    let single = [rule];
    for c in get_clients() {
        let addr = c.get("address").and_then(|a| a.as_str()).unwrap_or("");
        let title = c.get("title").and_then(|t| t.as_str()).unwrap_or("");
        let init = c.get("initialTitle").and_then(|t| t.as_str()).unwrap_or("");
        if let Some(r) = match_rule(&single, title, init) {
            apply_actions(
                addr.trim_start_matches("0x"),
                &r.width,
                &r.height,
                &r.actions,
            );
        }
    }
}
