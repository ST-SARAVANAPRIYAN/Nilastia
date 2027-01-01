use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};

use crate::commands::backup::create_backup;
use crate::commands::doctor::install_greeter;
use crate::commands::install::build_and_link;
use crate::dots_state::DotsState;
use crate::io::{error, info, log, success, warn};
use crate::paths::{c_cache_dir, find_repo_root};
use crate::system::detect_system;
use crate::tui_wizard::{run_checklist_tui, stream_command, ChecklistItem};

pub fn run(aur_helper: Option<String>, no_tui: bool, noconfirm: bool) {
    let mut profile = detect_system();
    if let Some(ref h) = aur_helper {
        profile.aur_helper = Some(h.clone());
    }

    let Some(root) = find_repo_root() else {
        error("Could not locate Nilastia repository root.");
        std::process::exit(1);
    };

    let is_dirty = Command::new("git")
        .args(["-C", &root.to_string_lossy(), "status", "--porcelain", "-uno"])
        .output()
        .map(|o| !o.stdout.is_empty())
        .unwrap_or(false);

    let mut items = vec![
        ChecklistItem {
            id: "upd:backup".into(),
            label: "Back up current configurations".into(),
            description: "Create a safety archive via 'nilastia backup create'".into(),
            enabled: true,
            locked: false,
        },
        ChecklistItem {
            id: "upd:sys_pkgs".into(),
            label: "Update system packages".into(),
            description: "Upgrade OS packages before rebuilding".into(),
            enabled: false,
            locked: false,
        },
        ChecklistItem {
            id: "upd:git_pull".into(),
            label: "Pull latest Nilastia commits".into(),
            description: "Fast-forward repository from origin (auto-skipped if dirty)".into(),
            enabled: !is_dirty,
            locked: false,
        },
        ChecklistItem {
            id: "upd:rebuild".into(),
            label: "Rebuild & Relink C++/QML Plugins".into(),
            description: "Recompile with CMake & update ~/.config/quickshell/niri-nilastia-shell".into(),
            enabled: true,
            locked: true,
        },
        ChecklistItem {
            id: "upd:restart_shell".into(),
            label: "Restart niri-nilastia-shell.service".into(),
            description: "Reload the running Quickshell user service".into(),
            enabled: profile.has_systemd,
            locked: false,
        },
    ];

    if profile.has_systemd {
        let enabled = Command::new("systemctl")
            .args(["is-enabled", "--quiet", "greetd.service"])
            .stderr(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
        let has_bin = Path::new("/usr/local/bin/nilastia-greeter").is_file();
        if !(enabled && has_bin) {
            items.push(ChecklistItem {
                id: "upd:greeter".into(),
                label: "Install & enable Nilastia Greeter (greetd)".into(),
                description: "Set up Nilastia's login greeter (disables conflicting DM if active)".into(),
                enabled: profile.display_manager.is_none() && !noconfirm,
                locked: false,
            });
        }
    }

    let info_lines = vec![
        format!("Repo: {}", root.display()),
        format!("OS: {} ({})", profile.distro_name, profile.family),
        format!("Working tree: {}", if is_dirty { "modified" } else { "clean" }),
    ];

    if !noconfirm && !no_tui && !run_checklist_tui("Updater", &info_lines, &mut items) {
        warn("Update cancelled by user.");
        return;
    }

    if items.iter().any(|i| i.id == "upd:backup" && i.enabled) {
        let broot = c_cache_dir().join("backups");
        let _ = fs::create_dir_all(&broot);
        create_backup(&broot, None);
    }

    if items.iter().any(|i| i.id == "upd:sys_pkgs" && i.enabled) {
        if profile.pkg_manager.as_deref() == Some("pacman") {
            if let Some(ref helper) = profile.aur_helper {
                let _ = stream_command(helper, &["-Syu", "--noconfirm"], None, false);
            } else {
                let _ = stream_command("sudo", &["pacman", "-Syu", "--noconfirm"], None, false);
            }
        } else if profile.pkg_manager.as_deref() == Some("dnf") {
            let _ = stream_command("sudo", &["dnf", "upgrade", "-y"], None, false);
        }
    }

    if items.iter().any(|i| i.id == "upd:git_pull" && i.enabled) {
        log("Pulling latest Nilastia repository changes...");
        let rstr = root.to_string_lossy().into_owned();
        if stream_command("git", &["-C", &rstr, "pull", "--ff-only"], None, false).unwrap_or(1) != 0 {
            let _ = stream_command("git", &["-C", &rstr, "fetch", "origin", "main"], None, false);
            let _ = stream_command("git", &["-C", &rstr, "rebase", "origin/main"], None, false);
        }
    }

    if let Err(e) = build_and_link(&root) {
        error(&e);
        std::process::exit(1);
    }

    if items.iter().any(|i| i.id == "upd:greeter" && i.enabled) && profile.has_systemd {
        let active_dm = profile.display_manager.as_deref().filter(|&d| d != "greetd");
        let _ = install_greeter(&profile, active_dm);
    }

    let mut state = DotsState::load();
    if let Ok(out) = Command::new("git")
        .args(["-C", &root.to_string_lossy(), "rev-parse", "--short", "HEAD"])
        .output()
    {
        let rev = String::from_utf8_lossy(&out.stdout).trim().to_string();
        if !rev.is_empty() {
            state.applied_rev = Some(rev);
        }
    }
    state.save();

    if items.iter().any(|i| i.id == "upd:restart_shell" && i.enabled) && profile.has_systemd {
        log("Restarting niri-nilastia-shell.service...");
        let _ = Command::new("systemctl")
            .args(["--user", "restart", "niri-nilastia-shell.service"])
            .status();
    }

    info("Nilastia updated and rebuilt successfully.");
    let _ = success;
}
