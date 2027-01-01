use std::collections::HashMap;
use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};

use crate::io::which;

#[derive(Clone)]
pub struct PackageGroup {
    pub id: &'static str,
    pub title: &'static str,
    pub description: &'static str,
    pub required: bool,
    pub default_enabled: bool,
    pub arch_official: &'static [&'static str],
    pub arch_aur: &'static [&'static str],
    pub fedora: &'static [&'static str],
}

pub const PACKAGE_GROUPS: &[PackageGroup] = &[
    PackageGroup {
        id: "core_build",
        title: "Core Build & Qt6 Shader Toolchain",
        description: "CMake, C++ toolchain, Qt6 Declarative & ShaderTools (qsb)",
        required: true,
        default_enabled: true,
        arch_official: &[
            "git", "cmake", "ninja", "base-devel", "qt6-base", "qt6-declarative",
            "qt6-shadertools", "qt6-multimedia", "qt6-imageformats",
            "libqalculate", "libpipewire", "lm_sensors",
        ],
        arch_aur: &["libcava"],
        fedora: &[
            "git", "cmake", "ninja-build", "gcc-c++", "qt6-qtbase-devel",
            "qt6-qtdeclarative-devel", "qt6-qtshadertools-devel", "qt6-qtmultimedia-devel",
            "qt6-qtimageformats", "libqalculate-devel", "pipewire-devel",
            "aubio-devel", "lm_sensors-devel",
        ],
    },
    PackageGroup {
        id: "compositor_shell",
        title: "Niri & Quickshell Runtime",
        description: "Niri compositor, Quickshell, XWayland Satellite, portal, polkit",
        required: true,
        default_enabled: true,
        arch_official: &[
            "niri", "quickshell", "foot", "jq", "xwayland-satellite",
            "xdg-desktop-portal-gtk", "polkit-gnome", "networkmanager",
            "brightnessctl", "ddcutil", "playerctl", "ttf-material-symbols-variable",
        ],
        arch_aur: &[],
        fedora: &[
            "niri", "foot", "jq", "xwayland-satellite",
            "xdg-desktop-portal-gtk", "polkit-gnome", "NetworkManager",
            "brightnessctl", "ddcutil", "playerctl", "ttf-material-symbols-variable",
        ],
    },
    PackageGroup {
        id: "audio_media",
        title: "Audio & Visualiser Stack",
        description: "PipeWire, WirePlumber, aubio & cava audio engine",
        required: true,
        default_enabled: true,
        arch_official: &["pipewire", "pipewire-pulse", "pipewire-jack", "wireplumber", "cava", "aubio"],
        arch_aur: &[],
        fedora: &["pipewire", "pipewire-pulseaudio", "wireplumber", "cava"],
    },
    PackageGroup {
        id: "fonts_icons",
        title: "Fonts & UI Icons",
        description: "Nerd Fonts symbols, JetBrains Mono Nerd, Font Awesome",
        required: false,
        default_enabled: true,
        arch_official: &["ttf-jetbrains-mono-nerd", "ttf-nerd-fonts-symbols-common", "otf-font-awesome"],
        arch_aur: &[],
        fedora: &["fontawesome-fonts-all", "jetbrains-mono-fonts"],
    },
    PackageGroup {
        id: "screen_capture",
        title: "Screenshots & Clipboard",
        description: "grim, slurp, swappy, wl-clipboard, cliphist",
        required: false,
        default_enabled: true,
        arch_official: &["grim", "slurp", "swappy", "wl-clipboard", "cliphist"],
        arch_aur: &[],
        fedora: &["grim", "slurp", "swappy", "wl-clipboard", "cliphist"],
    },
    PackageGroup {
        id: "screen_recording",
        title: "Screen Recording (Optional)",
        description: "gpu-screen-recorder & ffmpeg (AUR build, opt-in)",
        required: false,
        default_enabled: false,
        arch_official: &["ffmpeg"],
        arch_aur: &["gpu-screen-recorder"],
        fedora: &["ffmpeg"],
    },
    PackageGroup {
        id: "greeter",
        title: "Nilastia Greeter (greetd + cage + foot)",
        description: "TUI login manager; auto-skipped if SDDM/GDM/etc. is enabled",
        required: false,
        default_enabled: true,
        arch_official: &["greetd", "cage", "foot"],
        arch_aur: &[],
        fedora: &["greetd", "cage", "foot"],
    },
    PackageGroup {
        id: "power_daemon",
        title: "Adaptive Power Profile Daemon",
        description: "tuned-ppd (recommended on laptops — skipped in VMs)",
        required: false,
        default_enabled: true,
        arch_official: &["tuned", "tuned-ppd"],
        arch_aur: &[],
        fedora: &["tuned", "tuned-ppd"],
    },
    PackageGroup {
        id: "wallpaper_video",
        title: "Video Wallpaper Utilities",
        description: "mpv & swww for animated wallpapers",
        required: false,
        default_enabled: false,
        arch_official: &["mpv", "swww"],
        arch_aur: &[],
        fedora: &["mpv"],
    },
    PackageGroup {
        id: "wifi_hotspot",
        title: "Wi-Fi Hotspot Repeater (Laptops)",
        description: "hostapd & linux-wifi-hotspot-bin",
        required: false,
        default_enabled: false,
        arch_official: &["hostapd"],
        arch_aur: &["linux-wifi-hotspot-bin"],
        fedora: &["hostapd"],
    },
    PackageGroup {
        id: "bluetooth",
        title: "Bluetooth Stack (BlueZ)",
        description: "bluez & bluetoothctl for Bluetooth audio and device management",
        required: false,
        default_enabled: true,
        arch_official: &["bluez", "bluez-utils"],
        arch_aur: &[],
        fedora: &["bluez", "bluez-tools"],
    },
];

pub struct SystemProfile {
    pub distro_id: String,
    pub distro_name: String,
    pub family: String,
    pub pkg_manager: Option<String>,
    pub aur_helper: Option<String>,
    pub is_vm: bool,
    pub vm_type: Option<String>,
    pub display_manager: Option<String>,
    pub has_systemd: bool,
}

fn read_os_release() -> HashMap<String, String> {
    let mut map = HashMap::new();
    if let Ok(text) = fs::read_to_string("/etc/os-release") {
        for line in text.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            if let Some((k, v)) = trimmed.split_once('=') {
                map.insert(
                    k.trim().to_string(),
                    v.trim().trim_matches('"').trim_matches('\'').to_string(),
                );
            }
        }
    }
    map
}

pub fn detect_system() -> SystemProfile {
    let osr = read_os_release();
    let distro_id = osr.get("ID").cloned().unwrap_or_else(|| "unknown".into()).to_lowercase();
    let distro_name = osr.get("PRETTY_NAME").cloned().unwrap_or_else(|| distro_id.clone());
    let id_like = osr.get("ID_LIKE").cloned().unwrap_or_default().to_lowercase();

    let (family, pkg_manager) = if distro_id == "arch" || id_like.contains("arch") || which("pacman").is_some() {
        ("arch".to_string(), Some("pacman".to_string()))
    } else if distro_id == "fedora" || id_like.contains("fedora") || which("dnf").is_some() {
        ("fedora".to_string(), Some("dnf".to_string()))
    } else {
        ("unknown".to_string(), None)
    };

    let aur_helper = ["paru", "yay"]
        .iter()
        .find(|b| which(b).is_some())
        .map(|s| s.to_string());

    let (is_vm, vm_type) = Command::new("systemd-detect-virt")
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .filter(|s| !s.is_empty() && s != "none")
        .map(|v| (true, Some(v)))
        .unwrap_or((false, None));

    let has_systemd = Path::new("/run/systemd/system").is_dir();
    let mut display_manager = None;
    if has_systemd {
        for dm in ["greetd", "sddm", "gdm", "lightdm", "ly"] {
            let ok = Command::new("systemctl")
                .args(["is-enabled", "--quiet", &format!("{dm}.service")])
                .stderr(Stdio::null())
                .status()
                .map(|s| s.success())
                .unwrap_or(false);
            if ok {
                display_manager = Some(dm.to_string());
                break;
            }
        }
    }

    SystemProfile {
        distro_id,
        distro_name,
        family,
        pkg_manager,
        aur_helper,
        is_vm,
        vm_type,
        display_manager,
        has_systemd,
    }
}
