from __future__ import annotations

import os
import re
import shutil
import subprocess
import tempfile
import threading
from argparse import Namespace
from datetime import datetime
from pathlib import Path
from typing import Callable

from nilastia.subcommands.doctor import Command as DoctorCommand
from nilastia.utils.dots.state import DotsState
from nilastia.utils.installer_tui import (
    ChecklistItem,
    ExecutionStep,
    InteractiveWizard,
    run_steps_with_tui,
    stream_command,
)
from nilastia.utils.io import info, log, warn
from nilastia.utils.system import (
    PACKAGE_GROUPS,
    PackageGroup,
    SystemProfile,
    check_missing_binaries,
    detect_system,
    packages_for_group,
    repo_root,
)


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        noconfirm = bool(getattr(self.args, "noconfirm", False))
        no_tui = bool(getattr(self.args, "no_tui", False))
        skip_pkgs = bool(getattr(self.args, "skip_packages", False))
        minimal = bool(getattr(self.args, "minimal", False))
        extras = bool(getattr(self.args, "extras", False))
        preferred_aur = getattr(self.args, "aur_helper", None)

        profile = detect_system(preferred_aur=preferred_aur)
        root = repo_root()

        items = self._build_checklist(profile, skip_pkgs=skip_pkgs, minimal=minimal, extras=extras)
        info_lines: list[str] = []
        if profile.power_daemon:
            info_lines.append(
                f"Active power daemon detected ({profile.power_daemon}) — power daemon install will be skipped."
            )
        if profile.display_manager and profile.display_manager != "greetd":
            info_lines.append(
                f"Existing display manager detected ({profile.display_manager}) — greetd setup defaulted off."
            )
        if profile.pkg_manager is None:
            info_lines.append(
                "Unsupported package manager: running in binary-check + local build mode."
            )

        use_tui = not noconfirm and not no_tui
        if use_tui:
            wizard = InteractiveWizard(
                mode_title="Installer",
                profile=profile,
                items=items,
                info_lines=info_lines,
            )
            if not wizard.run_selection():
                warn("Installation cancelled by user.")
                return

        selected_ids = {it.id for it in items if it.enabled}
        steps = self._build_steps(root, profile, selected_ids, noconfirm=noconfirm)

        # Acquire sudo credentials before entering the fullscreen TUI and keep them alive
        sudo_stop = threading.Event()
        sudo_thread: threading.Thread | None = None
        if profile.pkg_manager in ("pacman", "dnf") or "step:greeter" in selected_ids:
            if subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode != 0:
                subprocess.run(["sudo", "-v"], check=False)

            def _keep_sudo() -> None:
                while not sudo_stop.wait(45.0):
                    subprocess.run(["sudo", "-n", "true"], capture_output=True)

            sudo_thread = threading.Thread(target=_keep_sudo, daemon=True)
            sudo_thread.start()

        inhibit_proc: subprocess.Popen[bytes] | None = None
        if shutil.which("systemd-inhibit"):
            try:
                inhibit_proc = subprocess.Popen(
                    [
                        "systemd-inhibit",
                        "--what=idle:sleep:handle-lid-switch",
                        "--who=nilastia-installer",
                        "--why=Installing Nilastia",
                        "sleep",
                        "infinity",
                    ],
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
            except OSError:
                inhibit_proc = None

        try:
            errors = run_steps_with_tui(
                title="Installer",
                steps=steps,
                use_tui=not no_tui,
            )
        finally:
            if inhibit_proc is not None:
                inhibit_proc.terminate()
                try:
                    inhibit_proc.wait(timeout=1.0)
                except subprocess.TimeoutExpired:
                    inhibit_proc.kill()
            sudo_stop.set()
            if sudo_thread is not None:
                sudo_thread.join(timeout=1.0)

        self._save_state(root, profile, selected_ids)
        marker = Path.home() / ".local" / "state" / "nilastia" / "minimal_pending"
        if minimal and not errors:
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.write_text("1\n")
        elif not minimal and not errors and marker.exists():
            marker.unlink(missing_ok=True)
        self._print_summary(steps, errors)

    def _build_checklist(
        self,
        profile: SystemProfile,
        skip_pkgs: bool,
        minimal: bool = False,
        extras: bool = False,
    ) -> list[ChecklistItem]:
        items: list[ChecklistItem] = []

        if not skip_pkgs and profile.pkg_manager in ("pacman", "dnf"):
            for group in PACKAGE_GROUPS:
                if extras and group.required:
                    continue
                enabled = (
                    (
                        group.required
                        or group.id in ("greeter", "fonts_icons", "screen_capture", "bluetooth", "power_daemon")
                    )
                    if minimal
                    else group.default_enabled
                )
                if group.id == "power_daemon" and (profile.power_daemon or profile.is_vm):
                    enabled = False
                if group.id == "greeter" and profile.display_manager and profile.display_manager != "greetd":
                    enabled = False
                if group.id == "wifi_hotspot" and profile.is_vm:
                    enabled = False
                items.append(
                    ChecklistItem(
                        id=f"pkg:{group.id}",
                        label=group.title,
                        description=group.description,
                        enabled=enabled,
                        locked=group.required and not extras,
                    )
                )

        if extras:
            return items

        items.extend(
            [
                ChecklistItem(
                    id="step:build",
                    label="Build & Link Nilastia Shell + CLI",
                    description="Compile C++/QML plugins with CMake and link ~/.local/bin/nilastia",
                    enabled=True,
                    locked=True,
                ),
                ChecklistItem(
                    id="step:niri_config",
                    label="Deploy Niri Configs (with automatic backup)",
                    description="Back up existing ~/.config/niri and deploy Nilastia's Niri bindings",
                    enabled=True,
                    locked=False,
                ),
                ChecklistItem(
                    id="step:shell_rc",
                    label="Configure Shell PATH (Fish & Bash)",
                    description="Ensure ~/.local/bin is in PATH and clean legacy caelestia paths",
                    enabled=True,
                    locked=False,
                ),
                ChecklistItem(
                    id="step:systemd",
                    label="Register Systemd User Service & Session",
                    description="Install niri-nilastia-shell.service, GPU/scheduler priorities & portal",
                    enabled=profile.has_systemd,
                    locked=False,
                ),
                ChecklistItem(
                    id="step:greeter",
                    label="Configure Nilastia Greeter (greetd)",
                    description="Install nilastia-greeter & enable greetd.service for graphical login",
                    enabled=profile.has_systemd and (profile.display_manager in (None, "greetd")),
                    locked=False,
                ),
            ]
        )
        return items

    def _build_steps(
        self,
        root: Path,
        profile: SystemProfile,
        selected_ids: set[str],
        noconfirm: bool,
    ) -> list[ExecutionStep]:
        selected_groups = [
            g for g in PACKAGE_GROUPS if f"pkg:{g.id}" in selected_ids
        ]

        steps: list[ExecutionStep] = []

        if selected_groups and profile.pkg_manager in ("pacman", "dnf"):
            steps.append(
                ExecutionStep(
                    id="packages",
                    label="Install system & optional packages",
                    fn=lambda cb: self._step_install_packages(profile, selected_groups, noconfirm, cb),
                )
            )
        else:
            steps.append(
                ExecutionStep(
                    id="check_bins",
                    label="Verify required build & runtime binaries",
                    fn=lambda cb: self._step_check_binaries(cb),
                )
            )

        steps.append(
            ExecutionStep(
                id="build",
                label="Build C++/QML plugins & link Nilastia",
                fn=lambda cb: self._step_build_and_link(root, cb),
            )
        )

        if "step:niri_config" in selected_ids:
            steps.append(
                ExecutionStep(
                    id="niri",
                    label="Backup & deploy Niri configuration",
                    fn=lambda cb: self._step_deploy_niri(root, cb),
                )
            )

        if "step:shell_rc" in selected_ids:
            steps.append(
                ExecutionStep(
                    id="shell_rc",
                    label="Update Fish & Bash PATH configuration",
                    fn=lambda cb: self._step_shell_rc(cb),
                )
            )

        if "step:systemd" in selected_ids:
            steps.append(
                ExecutionStep(
                    id="systemd",
                    label="Configure systemd service & session priorities",
                    fn=lambda cb: self._step_systemd(root, profile, cb),
                )
            )

        if "step:greeter" in selected_ids:
            steps.append(
                ExecutionStep(
                    id="greeter",
                    label="Install & enable Nilastia Greeter (greetd)",
                    fn=lambda cb: self._step_greeter(root, profile, cb),
                )
            )

        return steps

    def _step_install_packages(
        self,
        profile: SystemProfile,
        groups: list[PackageGroup],
        noconfirm: bool,
        log_cb: Callable[[str], None],
    ) -> None:
        native: list[str] = []
        aur: list[str] = []
        for g in groups:
            if g.id == "power_daemon" and profile.power_daemon:
                log_cb(f"Skipping {g.title}: {profile.power_daemon} already active.")
                continue
            n, a = packages_for_group(g, profile)
            for p in n:
                if p not in native:
                    native.append(p)
            for p in a:
                if p not in aur:
                    aur.append(p)

        if profile.family == "arch":
            if native:
                # Batch-check unsatisfied dependencies (including -git / provides like quickshell-git)
                unsat_proc = subprocess.run(["pacman", "-T", *native], capture_output=True, text=True)
                unsatisfied = [line.strip() for line in unsat_proc.stdout.splitlines() if line.strip()]
                repo_pkgs: list[str] = []
                if unsatisfied:
                    slq_proc = subprocess.run(["pacman", "-Slq"], capture_output=True, text=True)
                    repo_set = set(slq_proc.stdout.splitlines())
                    for pkg in unsatisfied:
                        if pkg in repo_set or subprocess.run(["pacman", "-Si", pkg], capture_output=True).returncode == 0:
                            repo_pkgs.append(pkg)
                        elif pkg not in aur:
                            aur.append(pkg)
                if repo_pkgs:
                    self._install_pacman_packages(repo_pkgs, log_cb)
                else:
                    log_cb("All native Arch packages already satisfied.")

            if aur:
                if not profile.aur_helper:
                    log_cb("No AUR helper found; bootstrapping yay-bin for AUR dependencies...")
                    yay_tmp = Path("/tmp/nilastia-yay-bin")
                    if yay_tmp.exists():
                        shutil.rmtree(yay_tmp)
                    stream_command(
                        ["git", "clone", "--depth", "1", "https://aur.archlinux.org/yay-bin.git", str(yay_tmp)],
                        log_cb,
                    )
                    stream_command(["makepkg", "-si", "--noconfirm"], log_cb, cwd=str(yay_tmp))
                    shutil.rmtree(yay_tmp, ignore_errors=True)
                    profile.aur_helper = "yay"

                cmd = [profile.aur_helper, "-S", "--needed", "--noconfirm"]
                cmd.extend(aur)
                rc = stream_command(cmd, log_cb, check=False)
                if rc != 0:
                    log_cb(f"Warning: some AUR packages failed via {profile.aur_helper}: {' '.join(aur)}")

            self._ensure_quickshell_abi(log_cb)

        elif profile.family == "fedora" and native:
            cmd = ["sudo", "dnf", "install", "-y"] + native
            stream_command(cmd, log_cb)

        self._ensure_python_deps(log_cb)

    def _ensure_python_deps(self, log_cb: Callable[[str], None]) -> None:
        """Ensure materialyoucolor is importable by the CLI even if AUR failed or on Fedora."""
        chk = subprocess.run(["python3", "-c", "import materialyoucolor"], capture_output=True)
        if chk.returncode == 0:
            return
        log_cb("materialyoucolor Python package missing; installing via pip fallback...")
        rc = stream_command(
            ["python3", "-m", "pip", "install", "--user", "--break-system-packages", "materialyoucolor"],
            log_cb,
            check=False,
        )
        if rc != 0:
            stream_command(
                ["python3", "-m", "pip", "install", "--user", "materialyoucolor"],
                log_cb,
                check=False,
            )

    def _pacman_parallel_conf(self) -> Path | None:
        """Create a temporary pacman.conf with ParallelDownloads = 10."""
        src = Path("/etc/pacman.conf")
        if not src.is_file():
            return None
        text = src.read_text(errors="replace")
        if re.search(r"^\s*#?\s*ParallelDownloads\s*=", text, flags=re.MULTILINE):
            patched = re.sub(
                r"^\s*#?\s*ParallelDownloads\s*=.*$",
                "ParallelDownloads = 10",
                text,
                count=1,
                flags=re.MULTILINE,
            )
        else:
            patched = text.replace("[options]", "[options]\nParallelDownloads = 10", 1)
        fd, tmp_path = tempfile.mkstemp(prefix="nilastia-pacman-", suffix=".conf")
        with os.fdopen(fd, "w") as f:
            f.write(patched)
        return Path(tmp_path)

    def _install_pacman_packages(self, repo_pkgs: list[str], log_cb: Callable[[str], None]) -> None:
        """Install repo packages with parallel downloads and one automatic DB/keyring recovery retry."""
        tmp_conf = self._pacman_parallel_conf()
        conf_args = ["--config", str(tmp_conf)] if tmp_conf else []
        try:
            pac_flag = "-S" if os.environ.get("NILASTIA_DB_SYNCED") == "1" else "-Syu"
            cmd = ["sudo", "pacman", *conf_args, pac_flag, "--needed", "--noconfirm", *repo_pkgs]
            rc = stream_command(cmd, log_cb, check=False)
            if rc != 0:
                log_cb("pacman failed — refreshing package databases & keyring before retrying...")
                stream_command(
                    ["sudo", "pacman", *conf_args, "-Sy", "--needed", "--noconfirm", "archlinux-keyring"],
                    log_cb,
                    check=False,
                )
                retry_cmd = ["sudo", "pacman", *conf_args, "-Syu", "--needed", "--noconfirm", *repo_pkgs]
                stream_command(retry_cmd, log_cb, check=True)
        finally:
            if tmp_conf is not None:
                tmp_conf.unlink(missing_ok=True)

    def _ensure_quickshell_abi(self, log_cb: Callable[[str], None]) -> None:
        if not shutil.which("quickshell"):
            return
        qs_env = os.environ.copy()
        qs_env["QT_QPA_PLATFORM"] = "offscreen"
        try:
            qs_check = subprocess.run(["quickshell"], env=qs_env, capture_output=True, text=True, timeout=3)
            qs_out = (qs_check.stdout or "") + (qs_check.stderr or "")
            qs_crashed = qs_check.returncode < 0
        except subprocess.TimeoutExpired as exc:
            qs_out = (exc.stdout or "") + (exc.stderr or "") if isinstance(exc.stdout, str) else ""
            qs_crashed = False

        if qs_crashed or "must be rebuilt" in qs_out:
            log_cb("Detected Qt ABI mismatch in quickshell; switching to rebuilt quickshell-git from AUR...")
            aur = shutil.which("yay") or shutil.which("paru")
            if not aur and shutil.which("pacman"):
                log_cb("Bootstrapping yay-bin to rebuild quickshell-git...")
                yay_tmp = Path("/tmp/nilastia-yay-bin")
                if yay_tmp.exists():
                    shutil.rmtree(yay_tmp)
                stream_command(
                    ["git", "clone", "--depth", "1", "https://aur.archlinux.org/yay-bin.git", str(yay_tmp)],
                    log_cb,
                )
                stream_command(["makepkg", "-si", "--noconfirm"], log_cb, cwd=str(yay_tmp))
                shutil.rmtree(yay_tmp, ignore_errors=True)
                aur = shutil.which("yay")
            if aur:
                rc = stream_command(
                    [aur, "-S", "--rebuild", "--noconfirm", "--answerdiff", "None", "--answerclean", "None", "quickshell-git"],
                    log_cb,
                    check=False,
                )
                if rc != 0:
                    log_cb("yay rebuild failed; building quickshell-git directly via makepkg...")
                    qs_tmp = Path("/tmp/nilastia-quickshell-git")
                    if qs_tmp.exists():
                        shutil.rmtree(qs_tmp)
                    stream_command(
                        ["git", "clone", "--depth", "1", "https://aur.archlinux.org/quickshell-git.git", str(qs_tmp)],
                        log_cb,
                    )
                    rc = stream_command(["makepkg", "-si", "--noconfirm"], log_cb, cwd=str(qs_tmp), check=False)
                    shutil.rmtree(qs_tmp, ignore_errors=True)
                if rc != 0 and not shutil.which("quickshell"):
                    raise RuntimeError("quickshell-git build failed and quickshell is missing.")
            elif not shutil.which("quickshell"):
                raise RuntimeError("quickshell is missing and no AUR helper is available.")

        if not shutil.which("quickshell"):
            raise RuntimeError("quickshell binary is missing after package installation.")

    def _step_check_binaries(self, log_cb: Callable[[str], None]) -> None:
        core = [g for g in PACKAGE_GROUPS if g.required]
        missing = check_missing_binaries(core)
        if missing:
            log_cb(f"Missing binaries in PATH: {', '.join(missing)}")
            raise RuntimeError(f"Missing required binaries: {', '.join(missing)}")

        self._ensure_quickshell_abi(log_cb)
        log_cb("All required build & runtime binaries found in PATH.")

    def _step_build_and_link(self, root: Path, log_cb: Callable[[str], None]) -> None:
        build_dir = root / "build"
        install_prefix = build_dir / "install"
        jobs = str(os.cpu_count() or 4)
        try:
            git_rev = subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", "HEAD"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
        except Exception:
            git_rev = "local"

        stream_command(
            [
                "cmake",
                "-B",
                str(build_dir),
                f"-DCMAKE_INSTALL_PREFIX={install_prefix}",
                "-DVERSION=0.1.0",
                f"-DGIT_REVISION={git_rev}",
            ],
            log_cb,
            cwd=str(root),
        )
        stream_command(
            ["cmake", "--build", str(build_dir), f"-j{jobs}"],
            log_cb,
            cwd=str(root),
        )
        stream_command(
            ["cmake", "--install", str(build_dir)],
            log_cb,
            cwd=str(root),
        )

        local_bin = Path.home() / ".local" / "bin"
        local_bin.mkdir(parents=True, exist_ok=True)
        bin_link = local_bin / "nilastia"
        if bin_link.is_symlink() or bin_link.exists():
            bin_link.unlink()
        bin_link.symlink_to(root / "bin" / "nilastia")
        log_cb(f"Linked {bin_link} -> {root / 'bin' / 'nilastia'}")

        qs_dir = Path.home() / ".config" / "quickshell"
        qs_dir.mkdir(parents=True, exist_ok=True)
        qs_target = install_prefix / "etc" / "xdg" / "quickshell" / "nilastia"
        qs_link = qs_dir / "niri-nilastia-shell"
        if qs_link.is_symlink() or qs_link.exists():
            if qs_link.is_dir() and not qs_link.is_symlink():
                shutil.rmtree(qs_link)
            else:
                qs_link.unlink()
        qs_link.symlink_to(qs_target)
        log_cb(f"Linked {qs_link} -> {qs_target}")

        # Install bundled fonts (GoogleSansFlex, NotoSansCJKjp, etc.)
        assets_dir = root / "assets"
        if assets_dir.is_dir():
            fonts_dest = Path.home() / ".local" / "share" / "fonts" / "nilastia"
            fonts_dest.mkdir(parents=True, exist_ok=True)
            copied = 0
            for ext in ("*.ttf", "*.otf"):
                for font_file in assets_dir.rglob(ext):
                    shutil.copy2(font_file, fonts_dest / font_file.name)
                    copied += 1
            if copied:
                log_cb(f"Installed {copied} bundled font(s) -> {fonts_dest}")
                if shutil.which("fc-cache"):
                    subprocess.run(["fc-cache", "-f", str(fonts_dest)], capture_output=True)

        # Ensure ~/Pictures/Wallpapers exists and has a default wallpaper
        walls_dir = Path.home() / "Pictures" / "Wallpapers"
        walls_dir.mkdir(parents=True, exist_ok=True)
        default_wall = root / "assets" / "wallpaper.webp"
        if default_wall.is_file() and not any(walls_dir.iterdir()):
            shutil.copy2(default_wall, walls_dir / "default.webp")
            log_cb(f"Seeded default wallpaper -> {walls_dir / 'default.webp'}")

        # Install desktop launcher for Nilastia Settings (Nexus)
        nexus_desktop = root / "extras" / "nilastia-nexus.desktop"
        if nexus_desktop.is_file():
            apps_dir = Path.home() / ".local" / "share" / "applications"
            apps_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(nexus_desktop, apps_dir / "nilastia-nexus.desktop")
            log_cb(f"Installed {apps_dir / 'nilastia-nexus.desktop'}")

    def _step_deploy_niri(self, root: Path, log_cb: Callable[[str], None]) -> None:
        repo_niri = root / "niri"
        if not repo_niri.is_dir():
            log_cb("No niri/ directory in repo; skipping.")
            return

        dest_niri = Path.home() / ".config" / "niri"
        backup_dir: Path | None = None
        if dest_niri.exists() or dest_niri.is_symlink():
            stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
            backup_dir = Path.home() / ".config" / f"niri.bak.{stamp}"
            shutil.move(str(dest_niri), str(backup_dir))
            log_cb(f"Backed up existing ~/.config/niri -> {backup_dir}")

        shutil.copytree(repo_niri, dest_niri)
        if backup_dir is not None:
            for rel in ("config.d/75-plugin-binds.kdl", "config.d/90-user-extra.kdl"):
                prev = backup_dir / rel
                if prev.is_file() and prev.stat().st_size > 0:
                    shutil.copy2(prev, dest_niri / rel)
                    log_cb(f"Preserved {rel} from backup.")
        log_cb(f"Deployed Niri configuration -> {dest_niri}")

    def _step_shell_rc(self, log_cb: Callable[[str], None]) -> None:
        fish_config = Path.home() / ".config" / "fish" / "config.fish"
        if fish_config.exists():
            content = fish_config.read_text()
            updated = (
                content.replace("~/.local/state/caelestia/sequences.txt", "~/.local/state/nilastia/sequences.txt")
                .replace("$XDG_CONFIG_HOME/caelestia", "$XDG_CONFIG_HOME/nilastia")
                .replace("$HOME/.config/caelestia", "$HOME/.config/nilastia")
            )
            if "$HOME/.local/bin" not in updated:
                updated += '\n\n# Add local bin to PATH\nif not contains "$HOME/.local/bin" $PATH\n    set -p PATH "$HOME/.local/bin"\nend\n'
            if updated != content:
                fish_config.write_text(updated)
                log_cb("Updated ~/.config/fish/config.fish")

        bashrc = Path.home() / ".bashrc"
        if bashrc.exists():
            content = bashrc.read_text()
            if "$HOME/.local/bin" not in content:
                content += '\n\n# Add local bin to PATH\nif [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then\n    export PATH="$HOME/.local/bin:$PATH"\nfi\n'
                bashrc.write_text(content)
                log_cb("Added ~/.local/bin to PATH in ~/.bashrc")

    def _step_systemd(self, root: Path, profile: SystemProfile, log_cb: Callable[[str], None]) -> None:
        if not profile.has_systemd:
            log_cb("Systemd not active; skipping service registration.")
            return

        systemd_user_dir = Path.home() / ".config" / "systemd" / "user"
        systemd_user_dir.mkdir(parents=True, exist_ok=True)
        service_dest = systemd_user_dir / "niri-nilastia-shell.service"
        service_template = root / "extras" / "niri-nilastia-shell.service"

        if service_template.is_file():
            content = service_template.read_text().replace("@REPO_ROOT@", str(root))
            service_dest.write_text(content)
            log_cb(f"Installed {service_dest}")

        doc = DoctorCommand(Namespace())
        doc.fix_service_priorities()
        if not Path("/usr/share/wayland-sessions/niri.desktop").exists():
            doc.fix_session_registration()
        log_cb("Applied service priorities & session registration.")

        res = subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True, text=True)
        if res.returncode == 0:
            for unit in ("niri-nilastia-shell.service", "pipewire.service", "pipewire-pulse.service", "wireplumber.service"):
                subprocess.run(
                    ["systemctl", "--user", "enable", unit],
                    capture_output=True,
                    text=True,
                )
            log_cb("Enabled niri-nilastia-shell & PipeWire user services")
        else:
            log_cb("Note: systemd user bus not active in current shell; enable service after login.")

        if shutil.which("bluetoothctl"):
            bt_res = subprocess.run(["systemctl", "is-enabled", "--quiet", "bluetooth"], capture_output=True)
            if bt_res.returncode != 0:
                stream_command(["sudo", "systemctl", "enable", "--now", "bluetooth"], log_cb, check=False)

        if shutil.which("NetworkManager"):
            nm_res = subprocess.run(["systemctl", "is-enabled", "--quiet", "NetworkManager"], capture_output=True)
            if nm_res.returncode != 0:
                stream_command(["sudo", "systemctl", "enable", "NetworkManager"], log_cb, check=False)
            nw_res = subprocess.run(
                ["systemctl", "is-enabled", "--quiet", "systemd-networkd-wait-online"],
                capture_output=True,
            )
            if nw_res.returncode == 0:
                log_cb("Disabling systemd-networkd-wait-online to prevent boot hangs alongside NetworkManager...")
                stream_command(["sudo", "systemctl", "disable", "systemd-networkd-wait-online"], log_cb, check=False)

    def _step_greeter(self, root: Path, profile: SystemProfile, log_cb: Callable[[str], None]) -> None:
        if not profile.has_systemd:
            log_cb("Systemd not active; skipping greetd setup.")
            return
        if not shutil.which("greetd"):
            log_cb("greetd is not installed; skipping greeter setup.")
            return
        greeter_src = root / "extras" / "greeter"
        if not greeter_src.is_dir():
            log_cb("extras/greeter not found; skipping.")
            return

        stream_command(["sudo", "mkdir", "-p", "/etc/greetd", "/var/lib/greetd/.cache"], log_cb)
        stream_command(
            ["sudo", "install", "-m", "755", str(greeter_src / "nilastia-greeter"), "/usr/local/bin/nilastia-greeter"],
            log_cb,
        )
        for cfg_name in ("foot.ini", "nilastia-scheme.json", "config.toml"):
            src = greeter_src / cfg_name
            if src.is_file():
                stream_command(
                    ["sudo", "install", "-m", "644", str(src), f"/etc/greetd/{cfg_name}"],
                    log_cb,
                )
        stream_command(["sudo", "chown", "-R", "greeter:greeter", "/var/lib/greetd"], log_cb, check=False)
        stream_command(["sudo", "systemctl", "enable", "greetd.service"], log_cb)
        log_cb("Enabled greetd.service with Nilastia Greeter.")

    def _save_state(self, root: Path, profile: SystemProfile, selected_ids: set[str]) -> None:
        try:
            rev = subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", "HEAD"],
                text=True,
            ).strip()
        except Exception:
            rev = "local"

        state = DotsState.load()
        state.applied_rev = rev
        state.aur_helper = profile.aur_helper or "none"
        state.enabled_components = sorted(selected_ids)
        state.save()

    def _print_summary(self, steps: list[ExecutionStep], errors: list[str]) -> None:
        print()
        if errors:
            warn("Nilastia installation finished with errors:")
            for err in errors:
                warn(f"  - {err}")
        else:
            info("All done! Nilastia has been installed successfully.")
        info("Next steps:")
        info("  - Reboot (or run 'niri-session' from TTY) to boot into Niri + Nilastia Shell.")
        info("  - Edit compositor bindings in: ~/.config/niri/config.kdl")
        info("  - Run 'nilastia doctor' to verify system health & GPU/scheduler priorities.")
        info("  - Run 'nilastia update' (or './setup update') anytime to pull & rebuild.")
