use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};

use crate::io::{info, log, warn};
use crate::paths::c_cache_dir;

pub fn run(
    message: Vec<String>,
    daemon: bool,
    show: bool,
    log_flag: bool,
    kill: bool,
    log_rules: Option<String>,
) {
    if !message.is_empty() {
        let action = message[0].to_lowercase();
        match action.as_str() {
            "start" | "stop" | "restart" | "status" => {
                manage_service(&action);
                return;
            }
            "reload" => {
                log("Reloading Quickshell configuration...");
                match qs_output(&["reload"]) {
                    Ok(_) => info("Shell reloaded successfully."),
                    Err(e) => warn(&format!("Failed to reload shell: {e}")),
                }
                return;
            }
            "log" | "logs" => {
                print_systemd_log();
                return;
            }
            _ => {
                send_ipc(&message);
                return;
            }
        }
    }

    if show {
        if let Ok(out) = qs_output(&["ipc", "show"]) {
            print!("{out}");
        }
    } else if log_flag {
        let args: Vec<&str> = if let Some(ref rules) = log_rules {
            vec!["log", "-r", rules.as_str()]
        } else {
            vec!["log"]
        };
        if let Ok(out) = qs_output(&args) {
            let cache_prefix = format!("Cannot open: file://{}/imagecache/", c_cache_dir().display());
            for line in out.lines() {
                if !line.contains(&cache_prefix) {
                    println!("{line}");
                }
            }
        }
    } else if kill {
        let _ = qs_output(&["kill"]);
    } else {
        let mut cmd = Command::new("qs");
        cmd.args(["-c", "niri-nilastia-shell", "-n"]);
        if let Some(ref rules) = log_rules {
            cmd.args(["--log-rules", rules]);
        }
        if daemon {
            cmd.arg("-d");
            let _ = cmd.status();
        } else {
            cmd.stdout(Stdio::piped());
            if let Ok(mut child) = cmd.spawn() {
                if let Some(stdout) = child.stdout.take() {
                    let cache_prefix =
                        format!("Cannot open: file://{}/imagecache/", c_cache_dir().display());
                    let reader = BufReader::new(stdout);
                    for line in reader.lines().map_while(Result::ok) {
                        if !line.contains(&cache_prefix) {
                            println!("{line}");
                        }
                    }
                }
                let _ = child.wait();
            }
        }
    }
}

fn manage_service(action: &str) {
    let service_name = "niri-nilastia-shell.service";
    if action == "status" {
        info(&format!("=== Service Status: {service_name} ==="));
        let _ = Command::new("systemctl")
            .args(["--user", "status", service_name])
            .status();
        println!();
        info("=== Service Status: niri.service ===");
        let _ = Command::new("systemctl")
            .args(["--user", "status", "niri.service"])
            .status();
    } else {
        log(&format!("Running systemctl --user {action} {service_name}..."));
        let ok = Command::new("systemctl")
            .args(["--user", action, service_name])
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
        if ok {
            info(&format!("Successfully executed {action} on {service_name}"));
        } else {
            warn(&format!("Failed to execute {action} on {service_name}"));
        }
    }
}

fn print_systemd_log() {
    let service_name = "niri-nilastia-shell.service";
    log(&format!(
        "Tailing journalctl logs for {service_name} (Press Ctrl+C to exit)..."
    ));
    let _ = Command::new("journalctl")
        .args(["--user", "-f", "-u", service_name])
        .status();
    println!();
    info("Log tail stopped.");
}

fn qs_output(args: &[&str]) -> Result<String, String> {
    let out = Command::new("qs")
        .args(["-c", "niri-nilastia-shell"])
        .args(args)
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    } else {
        let err = String::from_utf8_lossy(&out.stderr).trim().to_string();
        let stdout = String::from_utf8_lossy(&out.stdout).trim().to_string();
        Err(if !err.is_empty() { err } else { stdout })
    }
}

fn send_ipc(args: &[String]) {
    let mut full: Vec<&str> = vec!["ipc", "call"];
    for a in args {
        full.push(a.as_str());
    }
    match qs_output(&full) {
        Ok(out) => print!("{out}"),
        Err(e) => {
            warn(&format!("Failed to send IPC message to Quickshell: {e}"));
            warn("Is the shell currently running?");
        }
    }
}
