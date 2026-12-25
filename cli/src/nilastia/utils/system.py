from __future__ import annotations

import os
import shutil
import subprocess
from dataclasses import dataclass, field
from pathlib import Path


@dataclass(frozen=True)
class PackageGroup:
    """A logical feature/dependency group mapped across supported distros."""

    id: str
    title: str
    description: str
    required: bool = False
    default_enabled: bool = True
    arch_official: tuple[str, ...] = ()
    arch_aur: tuple[str, ...] = ()
    fedora: tuple[str, ...] = ()
    binaries: tuple[str, ...] = ()


@dataclass
class SystemProfile:
    """Detected host OS, package manager, hardware/VM context, and active daemons."""

    distro_id: str
    distro_name: str
    family: str  # "arch", "fedora", "debian", "unknown"
    pkg_manager: str | None  # "pacman", "dnf", "apt", None
    aur_helper: str | None  # "paru", "yay", None
    is_vm: bool
    vm_type: str | None
    power_daemon: str | None  # "tuned-ppd", "power-profiles-daemon", "tlp", "auto-cpufreq", None
    display_manager: str | None  # "sddm", "gdm", "lightdm", "ly", "greetd", None
    has_systemd: bool
    missing_binaries: list[str] = field(default_factory=list)


# Core and optional iNiR-style dependency groups for Nilastia
PACKAGE_GROUPS: tuple[PackageGroup, ...] = (
    PackageGroup(
        id="core_build",
        title="Core Build & Qt6 Shader Toolchain",
        description="CMake, C++ toolchain, Qt6 Declarative & ShaderTools (qsb), Python imaging",
        required=True,
        default_enabled=True,
        arch_official=(
            "git",
            "cmake",
            "ninja",
            "base-devel",
            "qt6-base",
            "qt6-declarative",
            "qt6-shadertools",
            "qt6-multimedia",
            "qt6-imageformats",
            "libqalculate",
            "libpipewire",
            "lm_sensors",
            "python-pillow",
        ),
        arch_aur=("libcava", "python-materialyoucolor"),
        fedora=(
            "git",
            "cmake",
            "ninja-build",
            "gcc-c++",
            "qt6-qtbase-devel",
            "qt6-qtdeclarative-devel",
            "qt6-qtshadertools-devel",
            "qt6-qtmultimedia-devel",
            "qt6-qtimageformats",
            "libqalculate-devel",
            "pipewire-devel",
            "aubio-devel",
            "lm_sensors-devel",
            "python3-pillow",
        ),
        binaries=("git", "cmake", "python3"),
    ),
    PackageGroup(
        id="compositor_shell",
        title="Niri & Quickshell Runtime",
        description="Niri compositor, Quickshell (official repo), XWayland Satellite, portal, polkit",
        required=True,
        default_enabled=True,
        arch_official=(
            "niri",
            "quickshell",
            "foot",
            "jq",
            "xwayland-satellite",
            "xdg-desktop-portal-gtk",
            "polkit-gnome",
            "networkmanager",
            "brightnessctl",
            "ddcutil",
            "playerctl",
            "ttf-material-symbols-variable",
        ),
        fedora=(
            "niri",
            "foot",
            "jq",
            "xwayland-satellite",
            "xdg-desktop-portal-gtk",
            "polkit-gnome",
            "NetworkManager",
            "brightnessctl",
            "ddcutil",
            "playerctl",
            "ttf-material-symbols-variable",
        ),
        binaries=("niri", "quickshell"),
    ),
    PackageGroup(
        id="audio_media",
        title="Audio & Visualiser Stack",
        description="PipeWire, WirePlumber, aubio & cava audio engine",
        required=True,
        default_enabled=True,
        arch_official=(
            "pipewire",
            "pipewire-pulse",
            "pipewire-jack",
            "wireplumber",
            "cava",
            "aubio",
        ),
        fedora=(
            "pipewire",
            "pipewire-pulseaudio",
            "wireplumber",
            "cava",
        ),
        binaries=("pipewire", "cava"),
    ),
    PackageGroup(
        id="fonts_icons",
        title="Fonts & UI Icons",
        description="Nerd Fonts symbols, JetBrains Mono Nerd, Font Awesome",
        required=False,
        default_enabled=True,
        arch_official=(
            "ttf-jetbrains-mono-nerd",
            "ttf-nerd-fonts-symbols-common",
            "otf-font-awesome",
        ),
        fedora=(
            "fontawesome-fonts-all",
            "jetbrains-mono-fonts",
        ),
    ),
    PackageGroup(
        id="screen_capture",
        title="Screenshots & Clipboard",
        description="grim, slurp, swappy, wl-clipboard, cliphist (lightweight, no heavy codecs)",
        required=False,
        default_enabled=True,
        arch_official=(
            "grim",
            "slurp",
            "swappy",
            "wl-clipboard",
            "cliphist",
        ),
        fedora=(
            "grim",
            "slurp",
            "swappy",
            "wl-clipboard",
            "cliphist",
        ),
        binaries=("grim", "slurp"),
    ),
    PackageGroup(
        id="screen_recording",
        title="Screen Recording (Optional)",
        description="gpu-screen-recorder & ffmpeg (AUR build, opt-in)",
        required=False,
        default_enabled=False,
        arch_official=("ffmpeg",),
        arch_aur=("gpu-screen-recorder",),
        fedora=("ffmpeg",),
    ),
    PackageGroup(
        id="greeter",
        title="Nilastia Greeter (greetd + cage + foot)",
        description="Dark/sarcastic TUI login manager; auto-skipped if SDDM/GDM/etc. is enabled",
        required=False,
        default_enabled=True,
        arch_official=("greetd", "cage", "foot"),
        fedora=("greetd", "cage", "foot"),
    ),
    PackageGroup(
        id="power_daemon",
        title="Adaptive Power Profile Daemon",
        description="tuned-ppd (recommended on laptops — skipped in VMs or if another daemon is active)",
        required=False,
        default_enabled=False,
        arch_official=("tuned", "tuned-ppd"),
        fedora=("tuned", "tuned-ppd"),
    ),
    PackageGroup(
        id="wallpaper_video",
        title="Video Wallpaper Utilities",
        description="mpv & swww/swaybg for animated wallpapers",
        required=False,
        default_enabled=False,
        arch_official=("mpv", "swww"),
        fedora=("mpv",),
    ),
    PackageGroup(
        id="wifi_hotspot",
        title="Wi-Fi Hotspot Repeater (Laptops)",
        description="hostapd & linux-wifi-hotspot-bin (skip on desktops/VMs)",
        required=False,
        default_enabled=False,
        arch_official=("hostapd",),
        arch_aur=("linux-wifi-hotspot-bin",),
        fedora=("hostapd",),
    ),
    PackageGroup(
        id="bluetooth",
        title="Bluetooth Stack (BlueZ)",
        description="bluez & bluetoothctl for Bluetooth audio and device management",
        required=False,
        default_enabled=True,
        arch_official=("bluez", "bluez-utils"),
        fedora=("bluez", "bluez-tools"),
        binaries=("bluetoothctl",),
    ),
)


def repo_root() -> Path:
    """Resolve the Nilastia repository root from this module path."""
    # cli/src/nilastia/utils/system.py -> repo root is 5 levels up
    return Path(__file__).resolve().parents[4]


def _read_os_release() -> dict[str, str]:
    data: dict[str, str] = {}
    os_release = Path("/etc/os-release")
    if not os_release.is_file():
        return data
    for line in os_release.read_text(errors="ignore").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        data[key.strip()] = val.strip().strip('"').strip("'")
    return data


def _detect_aur_helper() -> str | None:
    for helper in ("paru", "yay"):
        if shutil.which(helper):
            return helper
    return None


def _detect_vm() -> tuple[bool, str | None]:
    if shutil.which("systemd-detect-virt"):
        try:
            res = subprocess.run(
                ["systemd-detect-virt"],
                capture_output=True,
                text=True,
                timeout=3,
            )
            virt = res.stdout.strip()
            if res.returncode == 0 and virt and virt != "none":
                return True, virt
        except Exception:
            pass
    return False, None


def _detect_power_daemon() -> str | None:
    if not shutil.which("systemctl"):
        return None
    for unit in ("tuned-ppd", "power-profiles-daemon", "tlp", "auto-cpufreq"):
        try:
            res = subprocess.run(
                ["systemctl", "is-active", "--quiet", unit],
                timeout=3,
            )
            if res.returncode == 0:
                return unit
        except Exception:
            pass
    return None


def _detect_display_manager() -> str | None:
    if not shutil.which("systemctl"):
        return None
    for dm in ("sddm", "gdm", "lightdm", "ly", "greetd"):
        try:
            res = subprocess.run(
                ["systemctl", "is-enabled", "--quiet", dm],
                timeout=3,
            )
            if res.returncode == 0:
                return dm
        except Exception:
            pass
    return None


def detect_system(preferred_aur: str | None = None) -> SystemProfile:
    """Inspect OS family, package manager, VM status, and active power daemon."""
    osr = _read_os_release()
    distro_id = osr.get("ID", "linux").lower()
    id_like = osr.get("ID_LIKE", "").lower()
    distro_name = osr.get("PRETTY_NAME", osr.get("NAME", "Linux"))

    if distro_id in ("arch", "cachyos", "endeavouros", "manjaro", "garuda") or "arch" in id_like:
        family = "arch"
    elif distro_id in ("fedora", "nobara", "rhel", "centos") or "fedora" in id_like:
        family = "fedora"
    elif distro_id in ("debian", "ubuntu", "pop", "linuxmint") or "debian" in id_like:
        family = "debian"
    else:
        family = "unknown"

    pkg_manager: str | None = None
    if shutil.which("pacman"):
        pkg_manager = "pacman"
        if family == "unknown":
            family = "arch"
    elif shutil.which("dnf"):
        pkg_manager = "dnf"
        if family == "unknown":
            family = "fedora"
    elif shutil.which("apt-get"):
        pkg_manager = "apt"
        if family == "unknown":
            family = "debian"

    aur_helper = preferred_aur if (preferred_aur and shutil.which(preferred_aur)) else _detect_aur_helper()
    is_vm, vm_type = _detect_vm()
    power_daemon = _detect_power_daemon()
    display_manager = _detect_display_manager()
    has_systemd = Path("/run/systemd/system").is_dir()

    required_bins = ("git", "cmake", "python3", "niri", "quickshell", "pipewire")
    missing_bins = [b for b in required_bins if not shutil.which(b)]

    return SystemProfile(
        distro_id=distro_id,
        distro_name=distro_name,
        family=family,
        pkg_manager=pkg_manager,
        aur_helper=aur_helper,
        is_vm=is_vm,
        vm_type=vm_type,
        power_daemon=power_daemon,
        display_manager=display_manager,
        has_systemd=has_systemd,
        missing_binaries=missing_bins,
    )


def packages_for_group(group: PackageGroup, profile: SystemProfile) -> tuple[list[str], list[str]]:
    """Return (native_packages, aur_packages) for a PackageGroup on the given SystemProfile."""
    if profile.family == "arch":
        return list(group.arch_official), list(group.arch_aur)
    if profile.family == "fedora":
        return list(group.fedora), []
    return [], []


def check_missing_binaries(groups: list[PackageGroup]) -> list[str]:
    """Return any required runtime/build binaries missing from PATH."""
    missing: list[str] = []
    for g in groups:
        for b in g.binaries:
            if not shutil.which(b) and b not in missing:
                missing.append(b)
    return missing
