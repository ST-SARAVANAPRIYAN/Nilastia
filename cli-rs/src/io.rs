use std::env;
use std::path::PathBuf;
use std::process::{Command, Stdio};

pub fn info(msg: &str) {
    println!("\x1b[34m::\x1b[0m {msg}");
}

pub fn log(msg: &str) {
    println!("\x1b[36m::\x1b[0m {msg}");
}

pub fn success(msg: &str) {
    println!("\x1b[32m::\x1b[0m {msg}");
}

pub fn warn(msg: &str) {
    eprintln!("\x1b[33m:: Warning:\x1b[0m {msg}");
}

pub fn error(msg: &str) {
    eprintln!("\x1b[31m:: Error:\x1b[0m {msg}");
}

pub fn notify(title: &str, body: &str, icon: Option<&str>) {
    let mut cmd = Command::new("notify-send");
    cmd.arg("-a").arg("nilastia");
    if let Some(ic) = icon {
        cmd.arg("-i").arg(ic);
    }
    cmd.arg(title).arg(body);
    let _ = cmd.output();
}

pub fn notify_args(args: &[&str]) -> String {
    Command::new("notify-send")
        .arg("-a")
        .arg("nilastia")
        .args(args)
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default()
}

pub fn close_notification(id: &str) {
    let _ = Command::new("gdbus")
        .args([
            "call",
            "--session",
            "--dest=org.freedesktop.Notifications",
            "--object-path=/org/freedesktop/Notifications",
            "--method=org.freedesktop.Notifications.CloseNotification",
            id,
        ])
        .stdout(Stdio::null())
        .status();
}

pub fn which(bin: &str) -> Option<PathBuf> {
    let path_var = env::var_os("PATH")?;
    for dir in env::split_paths(&path_var) {
        let candidate = dir.join(bin);
        if candidate.is_file() {
            return Some(candidate);
        }
    }
    None
}
