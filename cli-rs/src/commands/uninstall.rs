use std::fs;
use std::path::Path;
use std::process::Command;

use crate::commands::backup::{confirm, create_backup};
use crate::io::{info, log, warn};
use crate::paths::{c_cache_dir, config_dir, home_dir};

pub fn run() {
    info("=== Nilastia Uninstallation Utility ===");
    warn("This will remove your Nilastia and Niri configurations and services!");

    if confirm("Would you like to create a backup of your configuration before uninstalling?", true) {
        let broot = c_cache_dir().join("backups");
        let _ = fs::create_dir_all(&broot);
        create_backup(&broot, Some("pre_uninstall".into()));
    }

    if !confirm("Are you sure you want to proceed with full uninstallation?", false) {
        info("Uninstallation cancelled.");
        return;
    }

    log("Disabling and stopping Nilastia user services...");
    let _ = Command::new("systemctl")
        .args(["--user", "disable", "--now", "niri-nilastia-shell.service"])
        .status();
    let _ = Command::new("systemctl")
        .args(["--user", "disable", "niri.service"])
        .status();

    log("Removing configuration files...");
    let cdir = config_dir();
    for path in [
        cdir.join("niri"),
        cdir.join("quickshell/niri-nilastia-shell"),
        cdir.join("quickshell/niri-caelestia-shell"),
        cdir.join("nilastia"),
    ] {
        if path.exists() || path.is_symlink() {
            let res = if path.is_symlink() || path.is_file() {
                fs::remove_file(&path)
            } else {
                fs::remove_dir_all(&path)
            };
            match res {
                Ok(_) => info(&format!("  Removed: {}", path.display())),
                Err(e) => warn(&format!("  Failed to remove {}: {e}", path.display())),
            }
        }
    }

    let session_file = Path::new("/usr/share/wayland-sessions/niri.desktop");
    if session_file.exists() {
        log("Removing Niri session desktop entry (requires root)...");
        if Command::new("sudo").args(["rm", "/usr/share/wayland-sessions/niri.desktop"]).status().map(|s| s.success()).unwrap_or(false) {
            info("  Removed Niri session desktop entry.");
        }
    }

    for f in [
        cdir.join("systemd/user/niri-nilastia-shell.service"),
        cdir.join("systemd/user/niri.service.d/override.conf"),
    ] {
        if f.exists() {
            let _ = fs::remove_file(&f);
        }
    }
    let _ = Command::new("systemctl").args(["--user", "daemon-reload"]).status();

    let global_bin = home_dir().join(".local/bin/nilastia");
    if (global_bin.exists() || global_bin.is_symlink())
        && confirm("Would you like to remove the global 'nilastia' command from ~/.local/bin?", true)
    {
        let _ = fs::remove_file(&global_bin);
        info("  Removed global 'nilastia' command.");
    }

    info("Nilastia uninstallation completed successfully.");
}
