use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};

use regex::Regex;

use crate::commands::backup::confirm;
use crate::io::{info, log, warn, which};
use crate::paths::{config_dir, find_repo_root};
use crate::system::{detect_system, SystemProfile};

pub fn run() {
    info("=== Nilastia System Doctor ===");
    log("Running diagnostic checks...");

    let gpu_ok = check_gpu_driver();
    let prio_ok = check_process_priorities();
    let deps_ok = check_dependencies();
    let session_ok = check_sessions();
    let greeter_ok = check_greeter();

    println!();
    if gpu_ok && prio_ok && deps_ok && session_ok && greeter_ok {
        info("Everything looks great! Your system is healthy.");
    } else {
        warn("Some diagnostic checks returned warnings/errors. See above for details.");
    }
}

fn check_gpu_driver() -> bool {
    println!();
    log("[1/5] Checking GPU Driver configurations...");
    let Ok(out) = Command::new("lspci").arg("-k").output() else {
        warn("  Unable to run lspci to check graphics drivers.");
        return false;
    };
    let text = String::from_utf8_lossy(&out.stdout);
    let lines: Vec<&str> = text.lines().collect();
    let mut has_intel_gpu = false;
    let mut intel_driver = String::new();
    for i in 0..lines.len() {
        let l = lines[i];
        let is_gpu_line = l.contains("VGA compatible controller")
            || l.contains("3D controller")
            || l.contains("Display controller");
        if is_gpu_line && l.contains("Intel") {
            has_intel_gpu = true;
            for j in i + 1..(i + 5).min(lines.len()) {
                if lines[j].contains("Kernel driver in use") {
                    intel_driver = lines[j].split(':').next_back().unwrap_or("").trim().to_string();
                    break;
                }
            }
            break;
        }
    }
    if !has_intel_gpu {
        info("  No Intel integrated GPU detected. Skipping driver checks.");
        return true;
    }
    info(&format!("  Active Intel GPU driver: '{intel_driver}'"));
    if intel_driver == "xe" {
        warn("  WARNING: Your Intel iGPU is using the experimental 'xe' driver (can stutter with QML shaders).");
        let cmdline = fs::read_to_string("/proc/cmdline").unwrap_or_default();
        if (!cmdline.contains("i915.force_probe") || !cmdline.contains("xe.force_probe"))
            && confirm("Would you like to configure GRUB to force the stable 'i915' driver?", true)
        {
            fix_intel_driver();
        }
        return false;
    }
    info("  Intel GPU is utilizing the stable 'i915' driver.");
    true
}

fn fix_intel_driver() {
    let grub_path = Path::new("/etc/default/grub");
    let Ok(mut content) = fs::read_to_string(grub_path) else {
        warn("  Could not locate /etc/default/grub.");
        return;
    };
    let dev_id = "a78b";
    if content.contains("i915.force_probe") {
        content = Regex::new(r#"i915\.force_probe=[^\s"]+"#).unwrap().replace_all(&content, format!("i915.force_probe={dev_id}")).into_owned();
        content = Regex::new(r#"xe\.force_probe=[^\s"]+"#).unwrap().replace_all(&content, format!("xe.force_probe=!{dev_id}")).into_owned();
    } else if content.contains("GRUB_CMDLINE_LINUX_DEFAULT=\"") {
        content = content.replace(
            "GRUB_CMDLINE_LINUX_DEFAULT=\"",
            &format!("GRUB_CMDLINE_LINUX_DEFAULT=\"i915.force_probe={dev_id} xe.force_probe=!{dev_id} "),
        );
    }
    let tmp = "/tmp/grub.tmp";
    if fs::write(tmp, content).is_ok()
        && Command::new("sudo").args(["mv", tmp, "/etc/default/grub"]).status().map(|s| s.success()).unwrap_or(false)
    {
        let _ = Command::new("sudo").args(["grub-mkconfig", "-o", "/boot/grub/grub.cfg"]).status();
        info("  GRUB configured successfully! Reboot to apply.");
    }
}

fn get_process_nice(name: &str) -> Option<i32> {
    let out = Command::new("ps").args(["-eo", "ni,comm"]).output().ok()?;
    for line in String::from_utf8_lossy(&out.stdout).lines() {
        let mut parts = line.split_whitespace();
        if let (Some(ni), Some(comm)) = (parts.next(), parts.next()) {
            if comm.to_lowercase().contains(name) {
                if let Ok(v) = ni.parse::<i32>() {
                    return Some(v);
                }
            }
        }
    }
    None
}

fn check_process_priorities() -> bool {
    println!();
    log("[2/5] Checking CPU scheduling priorities (Nice levels)...");
    let niri_nice = get_process_nice("niri");
    let shell_nice = get_process_nice("quickshell");
    let mut ok = true;

    match niri_nice {
        Some(n) if n >= 0 => {
            warn(&format!("  WARNING: Niri is running at Nice={n} (recommended: Nice=-15)."));
            ok = false;
        }
        Some(n) => info(&format!("  Niri compositor running at high priority (Nice={n}).")),
        None => warn("  Niri compositor is not currently running."),
    }
    match shell_nice {
        Some(n) if n < 0 => {
            warn(&format!("  WARNING: Quickshell is running at Nice={n} (recommended: Nice=0)."));
            ok = false;
        }
        Some(n) => info(&format!("  Quickshell daemon running at normal priority (Nice={n}).")),
        None => {}
    }

    if !ok && confirm("Would you like to write systemd user service priority overrides?", true) {
        let cdir = config_dir();
        let qs_service = cdir.join("systemd/user/niri-nilastia-shell.service");
        if let Ok(content) = fs::read_to_string(&qs_service) {
            if content.contains("Nice=") {
                let updated = Regex::new(r"Nice=[^\n]+").unwrap().replace_all(&content, "Nice=0").into_owned();
                let _ = fs::write(&qs_service, updated);
            }
        }
        let niri_dir = cdir.join("systemd/user/niri.service.d");
        let _ = fs::create_dir_all(&niri_dir);
        let _ = fs::write(niri_dir.join("override.conf"), "[Service]\nNice=-15\n");
        let _ = Command::new("systemctl").args(["--user", "daemon-reload"]).status();
        info("  Systemd overrides updated.");
    }
    ok
}

fn check_dependencies() -> bool {
    println!();
    log("[3/5] Scanning required packages and binaries...");
    let required = [
        ("niri", "Wayland Tiling Compositor"),
        ("quickshell", "Shell layout framework"),
        ("wl-copy", "Clipboard copy utilities (wl-clipboard)"),
        ("mpv", "Video wallpaper renderer"),
        ("swaybg", "Static wallpaper renderer"),
        ("pipewire", "Audio/Video streams server"),
    ];
    let mut missing = Vec::new();
    for (cmd, desc) in required {
        if which(cmd).is_none() {
            missing.push((cmd, desc));
        }
    }
    if missing.is_empty() {
        info("  All core binary dependencies are installed.");
        true
    } else {
        warn("  Missing required utilities:");
        for (cmd, desc) in missing {
            warn(&format!("    - {cmd:<15} ({desc})"));
        }
        false
    }
}

fn check_sessions() -> bool {
    println!();
    log("[4/5] Verifying display manager sessions...");
    let session = Path::new("/usr/share/wayland-sessions/niri.desktop");
    if session.exists() {
        info("  Niri Wayland session is correctly registered.");
        true
    } else {
        warn("  WARNING: Niri Wayland session file is missing from /usr/share/wayland-sessions/.");
        if confirm("Would you like to register Niri in your display manager sessions?", true) {
            let tmp = "/tmp/niri.desktop";
            let content = "[Desktop Entry]\nName=Niri\nComment=A scrollable-tiling Wayland compositor\nExec=niri-session\nType=Application\nDesktopNames=niri\n";
            if fs::write(tmp, content).is_ok() {
                let _ = Command::new("sudo").args(["mkdir", "-p", "/usr/share/wayland-sessions"]).status();
                let _ = Command::new("sudo").args(["mv", tmp, "/usr/share/wayland-sessions/niri.desktop"]).status();
                info("  Niri session registered successfully!");
            }
        }
        false
    }
}

pub fn check_greeter() -> bool {
    println!();
    log("[5/5] Checking Nilastia Greeter (greetd)...");
    let profile = detect_system();
    if !profile.has_systemd {
        info("  Systemd not active; skipping greetd check.");
        return true;
    }
    let enabled = Command::new("systemctl")
        .args(["is-enabled", "--quiet", "greetd.service"])
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false);
    let has_bin = Path::new("/usr/local/bin/nilastia-greeter").is_file();
    if enabled && has_bin {
        info("  Nilastia Greeter (greetd) is installed and enabled.");
        return true;
    }

    let active_dm = profile.display_manager.as_deref().filter(|&d| d != "greetd");
    if let Some(dm) = active_dm {
        warn(&format!("  Another display manager is currently enabled ({dm})."));
    } else {
        warn("  Nilastia Greeter (greetd) is not installed/enabled.");
    }

    if confirm("Would you like to install and enable Nilastia Greeter (greetd)?", active_dm.is_none()) {
        return install_greeter(&profile, active_dm);
    }
    info("  Keeping current login setup (greetd skipped).");
    true
}

pub fn install_greeter(profile: &SystemProfile, active_dm: Option<&str>) -> bool {
    let Some(root) = find_repo_root() else {
        warn("  Could not locate Nilastia repository root.");
        return false;
    };
    let greeter_src = root.join("extras/greeter");
    if !greeter_src.is_dir() {
        warn(&format!("  Greeter assets not found at {}.", greeter_src.display()));
        return false;
    }
    let missing = ["greetd", "cage", "foot"].iter().any(|b| which(b).is_none());
    if missing {
        match profile.pkg_manager.as_deref() {
            Some("pacman") => {
                let _ = Command::new("sudo")
                    .args(["pacman", "-S", "--needed", "--noconfirm", "greetd", "cage", "foot"])
                    .status();
            }
            Some("dnf") => {
                let _ = Command::new("sudo")
                    .args(["dnf", "install", "-y", "greetd", "cage", "foot"])
                    .status();
            }
            _ => {
                warn("  Install greetd, cage, and foot manually first.");
                return false;
            }
        }
    }
    if let Some(dm) = active_dm {
        let _ = Command::new("sudo").args(["systemctl", "disable", &format!("{dm}.service")]).status();
    }
    let _ = Command::new("sudo").args(["mkdir", "-p", "/etc/greetd", "/var/lib/greetd/.cache"]).status();
    let _ = Command::new("sudo")
        .args(["install", "-m", "755", &greeter_src.join("nilastia-greeter").to_string_lossy(), "/usr/local/bin/nilastia-greeter"])
        .status();
    for f in ["foot.ini", "nilastia-scheme.json", "config.toml"] {
        let src = greeter_src.join(f);
        if src.is_file() {
            let _ = Command::new("sudo")
                .args(["install", "-m", "644", &src.to_string_lossy(), &format!("/etc/greetd/{f}")])
                .status();
        }
    }
    let _ = Command::new("sudo").args(["chown", "-R", "greeter:greeter", "/var/lib/greetd"]).status();
    let ok = Command::new("sudo").args(["systemctl", "enable", "greetd.service"]).status().map(|s| s.success()).unwrap_or(false);
    if ok {
        info("  Nilastia Greeter (greetd) installed and enabled!");
    }
    ok
}
