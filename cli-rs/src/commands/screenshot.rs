use std::fs;
use std::io::Write;
use std::process::{Command, Stdio};

use chrono::Local;
use serde_json::Value;

use crate::io::{notify, notify_args};
use crate::paths::{screenshots_cache_dir, screenshots_dir};

pub fn run(region: Option<String>, freeze: bool) {
    if let Some(reg) = region {
        if reg == "slurp" {
            let call = if freeze { "openFreeze" } else { "open" };
            let _ = Command::new("qs")
                .args(["-c", "niri-nilastia-shell", "ipc", "call", "picker", call])
                .status();
        } else {
            let out = Command::new("grim")
                .args(["-l", "0", "-g", reg.trim(), "-"])
                .output();
            if let Ok(o) = out {
                if o.status.success() {
                    if let Ok(mut sw) = Command::new("swappy")
                        .args(["-f", "-"])
                        .stdin(Stdio::piped())
                        .spawn()
                    {
                        if let Some(mut stdin) = sw.stdin.take() {
                            let _ = stdin.write_all(&o.stdout);
                        }
                    }
                }
            }
        }
    } else {
        fullscreen();
    }
}

fn fullscreen() {
    let mut cmd = Command::new("grim");
    if let Ok(out) = Command::new("niri").args(["msg", "-j", "focused-output"]).output() {
        if out.status.success() {
            if let Ok(v) = serde_json::from_slice::<Value>(&out.stdout) {
                if let Some(name) = v.get("name").and_then(|n| n.as_str()) {
                    cmd.args(["-o", name]);
                }
            }
        }
    }
    cmd.arg("-");

    let sc_data = match cmd.output() {
        Ok(o) if o.status.success() => o.stdout,
        _ => return,
    };

    if let Ok(mut cp) = Command::new("wl-copy").stdin(Stdio::piped()).spawn() {
        if let Some(mut stdin) = cp.stdin.take() {
            let _ = stdin.write_all(&sc_data);
        }
        let _ = cp.wait();
    }

    let cache = screenshots_cache_dir();
    let _ = fs::create_dir_all(&cache);
    let ts = Local::now().format("%Y%m%d%H%M%S").to_string();
    let dest = cache.join(&ts);
    let _ = fs::write(&dest, &sc_data);

    let dest_str = dest.to_string_lossy().into_owned();
    let img_hint = format!("STRING:image-path:{dest_str}");
    let body = format!("Screenshot stored in {dest_str} and copied to clipboard");
    let action = notify_args(&[
        "-i",
        "image-x-generic-symbolic",
        "-h",
        &img_hint,
        "--action=open=Open",
        "--action=save=Save",
        "Screenshot taken",
        &body,
    ]);

    if action == "open" {
        let _ = Command::new("swappy").arg("-f").arg(&dest).spawn();
    } else if action == "save" {
        let new_dest = screenshots_dir().join(format!("{ts}.png"));
        if let Some(p) = new_dest.parent() {
            let _ = fs::create_dir_all(p);
        }
        let _ = fs::rename(&dest, &new_dest);
        notify(
            "Screenshot saved",
            &format!("Saved to {}", new_dest.display()),
            None,
        );
    }
}
