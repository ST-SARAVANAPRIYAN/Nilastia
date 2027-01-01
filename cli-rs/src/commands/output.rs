use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use regex::Regex;

use crate::paths::home_dir;

fn resolve_config_path() -> PathBuf {
    if let Some(p) = env::var_os("NIRI_CONFIG").map(PathBuf::from) {
        if p.exists() {
            return p;
        }
    }
    if let Ok(out) = Command::new("systemctl")
        .args(["--user", "show-environment"])
        .output()
    {
        for line in String::from_utf8_lossy(&out.stdout).lines() {
            if let Some(val) = line.strip_prefix("NIRI_CONFIG=") {
                let p = PathBuf::from(val.trim());
                if p.exists() {
                    return p;
                }
            }
        }
    }
    if let Ok(out) = Command::new("pgrep").args(["-x", "niri"]).output() {
        for pid in String::from_utf8_lossy(&out.stdout).split_whitespace() {
            if let Ok(bytes) = fs::read(format!("/proc/{pid}/environ")) {
                for item in bytes.split(|&b| b == 0) {
                    let s = String::from_utf8_lossy(item);
                    if let Some(val) = s.strip_prefix("NIRI_CONFIG=") {
                        let p = PathBuf::from(val.trim());
                        if p.exists() {
                            return p;
                        }
                    }
                }
            }
        }
    }
    home_dir().join(".config/niri/config.kdl")
}

pub fn run(
    name: String,
    mode_arg: Option<String>,
    scale_arg: Option<f64>,
    vrr_on: bool,
    vrr_off: bool,
    off_flag: bool,
    on_flag: bool,
) {
    let config_path = resolve_config_path();
    let mut content = match fs::read_to_string(&config_path) {
        Ok(c) => c,
        Err(_) => {
            println!("Error: Niri config not found at {}", config_path.display());
            return;
        }
    };

    let block_re = Regex::new(&format!(r#"output\s+"{}"\s*\{{([^}}]*)\}}"#, regex::escape(&name))).unwrap();
    let mut existing_mode: Option<String> = None;
    let mut existing_scale: Option<String> = None;
    let mut existing_vrr = false;
    let mut existing_off = false;

    let had_match = if let Some(caps) = block_re.captures(&content) {
        let block = caps.get(1).map(|m| m.as_str()).unwrap_or("");
        if let Some(m) = Regex::new(r#"mode\s+"([^"]+)""#).unwrap().captures(block) {
            existing_mode = Some(m[1].to_string());
        }
        if let Some(m) = Regex::new(r"scale\s+([0-9.]+)").unwrap().captures(block) {
            existing_scale = Some(m[1].to_string());
        }
        if block.contains("variable-refresh-rate") {
            existing_vrr = true;
        }
        if block.contains("off") {
            existing_off = true;
        }
        true
    } else {
        false
    };

    let off = if off_flag {
        true
    } else if on_flag {
        false
    } else {
        existing_off
    };
    let mode = mode_arg.or(existing_mode);
    let scale = scale_arg.map(|s| s.to_string()).or(existing_scale);
    let vrr_arg = if vrr_on {
        Some(true)
    } else if vrr_off {
        Some(false)
    } else {
        None
    };
    let vrr = vrr_arg.unwrap_or(existing_vrr);

    // Live Niri IPC updates
    if off_flag {
        let _ = Command::new("niri").args(["msg", "output", &name, "off"]).status();
    } else if on_flag {
        let _ = Command::new("niri").args(["msg", "output", &name, "on"]).status();
    }
    if !off {
        if let Some(ref m) = mode {
            let _ = Command::new("niri").args(["msg", "output", &name, "mode", m]).status();
        }
        if let Some(ref s) = scale {
            let _ = Command::new("niri").args(["msg", "output", &name, "scale", s]).status();
        }
        if let Some(v) = vrr_arg {
            if v {
                let _ = Command::new("niri")
                    .args(["msg", "output", &name, "vrr", "--on-demand", "on"])
                    .status();
            } else {
                let _ = Command::new("niri")
                    .args(["msg", "output", &name, "vrr", "off"])
                    .status();
            }
        }
    }

    let build_block = |target: &str| -> String {
        let mut lines = vec![format!("output \"{target}\" {{")];
        if off {
            lines.push("    off".into());
        } else {
            if let Some(ref m) = mode {
                lines.push(format!("    mode \"{m}\""));
            }
            if let Some(ref s) = scale {
                lines.push(format!("    scale {s}"));
            }
            if vrr {
                lines.push("    variable-refresh-rate on-demand=true".into());
            }
        }
        lines.push("}".into());
        lines.join("\n")
    };

    let new_block = build_block(&name);
    let fname = Path::new(&config_path)
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or("config.kdl");

    if had_match {
        content = block_re.replace(&content, new_block.as_str()).into_owned();
        println!("Updated output '{name}' in {fname}");
    } else {
        content = format!("{}\n\n{}\n", content.trim_end(), new_block);
        println!("Added output '{name}' to {fname}");
    }

    if Regex::new(r"^eDP-\d+$").unwrap().is_match(&name) {
        let sibling = if name == "eDP-1" { "eDP-2" } else { "eDP-1" };
        let sib_re = Regex::new(&format!(r#"output\s+"{sibling}"\s*\{{([^}}]*)\}}"#)).unwrap();
        if sib_re.is_match(&content) {
            content = sib_re.replace(&content, build_block(sibling).as_str()).into_owned();
            println!("Synchronized sibling output '{sibling}' in {fname}");
        }
    }

    let _ = fs::write(&config_path, content);
}
