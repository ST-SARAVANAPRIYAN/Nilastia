use std::process::Command;

pub fn run() {
    let _ = Command::new("quickshell")
        .args(["-c", "niri-nilastia-shell", "ipc", "call", "lock", "lock"])
        .status();
}
