use std::fs;
use std::os::unix::fs::symlink;
use std::path::Path;
use std::process::{Command, Stdio};

use crate::commands::doctor::install_greeter;
use crate::dots_state::DotsState;
use crate::io::{error, info, log, success, warn, which};
use crate::paths::{c_state_dir, config_dir, find_repo_root, home_dir};
use crate::system::{detect_system, PACKAGE_GROUPS};
use crate::tui_wizard::{run_checklist_tui, stream_command, ChecklistItem};

pub fn run(
    aur_helper: Option<String>,
    skip_packages: bool,
    no_tui: bool,
    noconfirm: bool,
    minimal: bool,
    extras: bool,
) {
    let mut profile = detect_system();
    if let Some(ref h) = aur_helper {
        profile.aur_helper = Some(h.clone());
    }

    let Some(root) = find_repo_root() else {
        error("Could not locate Nilastia repository root. Set NILASTIA_DIR or run from the repo.");
        std::process::exit(1);
    };

    if extras {
        info("=== Nilastia Extras Installer ===");
        let extra_ids = ["fonts_icons", "screen_capture", "bluetooth"];
        install_package_groups(&mut profile, &extra_ids, noconfirm);
        let _ = fs::remove_file(c_state_dir().join("minimal_pending"));
        success("Optional extras installed!");
        return;
    }

    let mut items: Vec<ChecklistItem> = PACKAGE_GROUPS
        .iter()
        .map(|g| {
            let mut enabled = if minimal {
                g.required || g.id == "greeter"
            } else {
                g.default_enabled
            };
            if g.id == "power_daemon" && profile.is_vm {
                enabled = false;
            }
            if g.id == "greeter"
                && profile.display_manager.as_deref().is_some_and(|d| d != "greetd")
            {
                enabled = false;
            }
            ChecklistItem {
                id: format!("pkg:{}", g.id),
                label: g.title.into(),
                description: g.description.into(),
                enabled,
                locked: g.required,
            }
        })
        .collect();

    items.push(ChecklistItem {
        id: "step:build".into(),
        label: "Build C++/QML plugins & install Nilastia".into(),
        description: "Compile Qt6 plugins with CMake and link ~/.local/bin/nilastia".into(),
        enabled: true,
        locked: true,
    });
    items.push(ChecklistItem {
        id: "step:niri_config".into(),
        label: "Backup & deploy Niri configuration".into(),
        description: "Deploy ~/.config/niri/config.kdl & config.d/*.kdl".into(),
        enabled: true,
        locked: false,
    });
    items.push(ChecklistItem {
        id: "step:systemd".into(),
        label: "Configure systemd user service & desktop entry".into(),
        description: "Enable niri-nilastia-shell.service and install nilastia-nexus.desktop".into(),
        enabled: profile.has_systemd,
        locked: false,
    });

    let info_lines = vec![
        format!("OS: {} ({})", profile.distro_name, profile.family),
        format!("Repo: {}", root.display()),
        format!(
            "Mode: {}",
            if minimal {
                "Minimal Core"
            } else {
                "Standard"
            }
        ),
    ];

    if !noconfirm && !no_tui && !minimal && !run_checklist_tui("Installer", &info_lines, &mut items) {
        warn("Installation cancelled by user.");
        return;
    }

    if !skip_packages {
        let selected_pkgs: Vec<&str> = items
            .iter()
            .filter(|i| i.enabled && i.id.starts_with("pkg:"))
            .map(|i| i.id.trim_start_matches("pkg:"))
            .collect();
        install_package_groups(&mut profile, &selected_pkgs, noconfirm);
    }

    if let Err(e) = build_and_link(&root) {
        error(&e);
        std::process::exit(1);
    }

    if items.iter().any(|i| i.id == "step:niri_config" && i.enabled) {
        deploy_niri(&root);
    }

    if items.iter().any(|i| i.id == "step:systemd" && i.enabled) {
        setup_systemd(&root);
    }

    if items.iter().any(|i| i.id == "pkg:greeter" && i.enabled) && profile.has_systemd {
        let active_dm = profile.display_manager.as_deref().filter(|&d| d != "greetd");
        let _ = install_greeter(&profile, active_dm);
    }

    if minimal {
        let marker = c_state_dir().join("minimal_pending");
        if let Some(p) = marker.parent() {
            let _ = fs::create_dir_all(p);
        }
        let _ = fs::write(&marker, "1\n");
    }

    let mut state = DotsState::load();
    state.aur_helper = profile.aur_helper.unwrap_or_else(|| "paru".into());
    state.enabled_components = items
        .iter()
        .filter(|i| i.enabled)
        .map(|i| i.id.clone())
        .collect();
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

    println!();
    success("All done! Nilastia has been installed successfully.");
    info("Next steps:");
    println!("  - Reboot (or run 'niri-session' from TTY) to boot into Niri + Nilastia Shell.");
    println!("  - Run 'nilastia doctor' to verify system health.");
    println!("  - Run 'nilastia update' anytime to pull & rebuild.");
}

fn install_package_groups(
    profile: &mut crate::system::SystemProfile,
    group_ids: &[&str],
    _noconfirm: bool,
) {
    let mut native: Vec<&str> = Vec::new();
    let mut aur: Vec<&str> = Vec::new();
    for g in PACKAGE_GROUPS {
        if !group_ids.contains(&g.id) {
            continue;
        }
        let list = if profile.family == "fedora" {
            g.fedora
        } else {
            g.arch_official
        };
        for &p in list {
            if !native.contains(&p) {
                native.push(p);
            }
        }
        if profile.family == "arch" {
            for &p in g.arch_aur {
                if !aur.contains(&p) {
                    aur.push(p);
                }
            }
        }
    }

    if profile.family == "arch" {
        if !native.is_empty() {
            log("Checking & installing Arch official packages...");
            let mut cmd_args = vec!["pacman", "-S", "--needed", "--noconfirm"];
            cmd_args.extend(native);
            let _ = stream_command("sudo", &cmd_args, None, false);
        }
        if !aur.is_empty() {
            let helper = profile.aur_helper.clone().unwrap_or_else(|| {
                log("Bootstrapping yay-bin for AUR packages...");
                let tmp = "/tmp/nilastia-yay-bin";
                let _ = fs::remove_dir_all(tmp);
                let _ = stream_command(
                    "git",
                    &["clone", "--depth", "1", "https://aur.archlinux.org/yay-bin.git", tmp],
                    None,
                    false,
                );
                let _ = stream_command("makepkg", &["-si", "--noconfirm"], Some(Path::new(tmp)), false);
                let _ = fs::remove_dir_all(tmp);
                "yay".into()
            });
            profile.aur_helper = Some(helper.clone());
            let mut args = vec!["-S", "--needed", "--noconfirm"];
            args.extend(aur);
            let _ = stream_command(&helper, &args, None, false);
        }
    } else if profile.family == "fedora" && !native.is_empty() {
        log("Installing Fedora DNF packages...");
        let mut args = vec!["dnf", "install", "-y"];
        args.extend(native);
        let _ = stream_command("sudo", &args, None, false);
    }
}

pub fn build_and_link(root: &Path) -> Result<(), String> {
    log("Building C++/QML plugins with CMake...");
    let build_dir = root.join("build");
    let install_prefix = build_dir.join("install");
    stream_command(
        "cmake",
        &[
            "-B",
            &build_dir.to_string_lossy(),
            "-S",
            &root.to_string_lossy(),
            &format!("-DCMAKE_INSTALL_PREFIX={}", install_prefix.display()),
            "-DCMAKE_BUILD_TYPE=Release",
        ],
        Some(root),
        true,
    )?;
    let nproc = std::thread::available_parallelism()
        .map(|n| n.get().to_string())
        .unwrap_or_else(|_| "4".into());
    stream_command(
        "cmake",
        &["--build", &build_dir.to_string_lossy(), "-j", &nproc],
        Some(root),
        true,
    )?;
    stream_command(
        "cmake",
        &["--install", &build_dir.to_string_lossy()],
        Some(root),
        true,
    )?;

    // Link quickshell config directory
    let qs_dir = config_dir().join("quickshell");
    let _ = fs::create_dir_all(&qs_dir);
    let qs_link = qs_dir.join("niri-nilastia-shell");
    let qs_target = install_prefix.join("etc/xdg/quickshell/nilastia");
    if qs_target.exists() {
        let _ = fs::remove_file(&qs_link);
        let _ = fs::remove_dir_all(&qs_link);
        let _ = symlink(&qs_target, &qs_link);
    }

    // Link Rust binary if compiled in cli-rs/target/release/nilastia
    let local_bin = home_dir().join(".local/bin");
    let _ = fs::create_dir_all(&local_bin);
    let rs_bin = root.join("cli-rs/target/release/nilastia");
    if rs_bin.is_file() {
        let dst = local_bin.join("nilastia");
        let _ = fs::remove_file(&dst);
        let _ = symlink(&rs_bin, &dst);
    } else if which("cargo").is_some() && root.join("cli-rs/Cargo.toml").is_file() {
        log("Building Rust CLI binary...");
        let _ = stream_command(
            "cargo",
            &["build", "--release"],
            Some(&root.join("cli-rs")),
            false,
        );
        if rs_bin.is_file() {
            let dst = local_bin.join("nilastia");
            let _ = fs::remove_file(&dst);
            let _ = symlink(&rs_bin, &dst);
        }
    }

    Ok(())
}

fn deploy_niri(root: &Path) {
    let src = root.join("niri");
    if !src.is_dir() {
        return;
    }
    let dest = config_dir().join("niri");
    let _ = fs::create_dir_all(&dest);
    let _ = Command::new("cp")
        .args(["-a", &format!("{}/.", src.display()), &dest.to_string_lossy()])
        .status();
    info(&format!("Deployed Niri configuration to {}", dest.display()));
}

fn setup_systemd(root: &Path) {
    let sys_dir = config_dir().join("systemd/user");
    let _ = fs::create_dir_all(&sys_dir);
    let service_src = root.join("extras/niri-nilastia-shell.service");
    if service_src.is_file() {
        if let Ok(content) = fs::read_to_string(&service_src) {
            let rendered = content.replace("@REPO_ROOT@", &root.to_string_lossy());
            let _ = fs::write(sys_dir.join("niri-nilastia-shell.service"), rendered);
        }
    }
    let desktop_src = root.join("assets/nilastia-nexus.desktop");
    if desktop_src.is_file() {
        let apps_dir = home_dir().join(".local/share/applications");
        let _ = fs::create_dir_all(&apps_dir);
        let _ = fs::copy(&desktop_src, apps_dir.join("nilastia-nexus.desktop"));
    }
    let _ = Command::new("systemctl")
        .args(["--user", "daemon-reload"])
        .stderr(Stdio::null())
        .status();
    let _ = Command::new("systemctl")
        .args(["--user", "enable", "niri-nilastia-shell.service"])
        .stderr(Stdio::null())
        .status();
}
