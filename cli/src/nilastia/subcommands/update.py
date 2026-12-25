from __future__ import annotations

import os
import shutil
import subprocess
from argparse import Namespace
from pathlib import Path
from typing import Callable

from nilastia.subcommands.backup import Command as BackupCommand
from nilastia.utils.dots.state import DotsState
from nilastia.utils.installer_tui import (
    ChecklistItem,
    ExecutionStep,
    InteractiveWizard,
    run_steps_with_tui,
    stream_command,
)
from nilastia.utils.io import info, warn
from nilastia.utils.system import SystemProfile, detect_system, repo_root


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        noconfirm = bool(getattr(self.args, "noconfirm", False))
        no_tui = bool(getattr(self.args, "no_tui", False))
        preferred_aur = getattr(self.args, "aur_helper", None)

        profile = detect_system(preferred_aur=preferred_aur)
        root = repo_root()

        git_info, is_dirty = self._inspect_git(root)
        info_lines = [git_info]
        if is_dirty:
            info_lines.append("Local uncommitted changes detected: git pull will be skipped to protect your edits.")

        items = [
            ChecklistItem(
                id="upd:backup",
                label="Back up current configurations",
                description="Create a safety archive via 'nilastia backup create' before updating",
                enabled=True,
                locked=False,
            ),
            ChecklistItem(
                id="upd:sys_pkgs",
                label="Update system packages",
                description="Upgrade OS packages (pacman/AUR or dnf) before rebuilding Qt6 plugins",
                enabled=False,
                locked=False,
            ),
            ChecklistItem(
                id="upd:git_pull",
                label="Pull latest Nilastia commits",
                description="Fast-forward repository from origin (auto-skipped if dirty)",
                enabled=not is_dirty,
                locked=False,
            ),
            ChecklistItem(
                id="upd:rebuild",
                label="Rebuild & Relink C++/QML Plugins",
                description="Recompile with CMake & update ~/.config/quickshell/niri-nilastia-shell",
                enabled=True,
                locked=True,
            ),
            ChecklistItem(
                id="upd:restart_shell",
                label="Restart niri-nilastia-shell.service",
                description="Reload the running Quickshell user service to apply updates",
                enabled=profile.has_systemd,
                locked=False,
            ),
        ]

        if profile.has_systemd:
            greetd_enabled = subprocess.run(["systemctl", "is-enabled", "--quiet", "greetd.service"], capture_output=True).returncode == 0
            greeter_bin = Path("/usr/local/bin/nilastia-greeter").is_file()
            if not (greetd_enabled and greeter_bin):
                items.append(
                    ChecklistItem(
                        id="upd:greeter",
                        label="Install & enable Nilastia Greeter (greetd)",
                        description="Set up Nilastia's login greeter (disables conflicting DM if active)",
                        enabled=profile.display_manager is None,
                        locked=False,
                    )
                )

        if not noconfirm and not no_tui:
            wizard = InteractiveWizard(
                mode_title="Updater",
                profile=profile,
                items=items,
                info_lines=info_lines,
            )
            if not wizard.run_selection():
                warn("Update cancelled by user.")
                return

        selected = {it.id for it in items if it.enabled}
        steps: list[ExecutionStep] = []

        if "upd:backup" in selected:
            steps.append(
                ExecutionStep(
                    id="backup",
                    label="Create configuration backup",
                    fn=lambda cb: self._step_backup(cb),
                )
            )
        if "upd:sys_pkgs" in selected and profile.pkg_manager in ("pacman", "dnf"):
            steps.append(
                ExecutionStep(
                    id="sys_pkgs",
                    label="Upgrade system packages",
                    fn=lambda cb: self._step_sys_update(profile, noconfirm, cb),
                )
            )
        if "upd:git_pull" in selected and not is_dirty:
            steps.append(
                ExecutionStep(
                    id="git_pull",
                    label="Pull latest Nilastia repository changes",
                    fn=lambda cb: self._step_git_pull(root, cb),
                )
            )

        steps.append(
            ExecutionStep(
                id="rebuild",
                label="Rebuild & install QML/C++ modules",
                fn=lambda cb: self._step_rebuild(root, cb),
            )
        )

        if "upd:restart_shell" in selected and profile.has_systemd:
            steps.append(
                ExecutionStep(
                    id="restart",
                    label="Restart niri-nilastia-shell.service",
                    fn=lambda cb: self._step_restart_shell(cb),
                )
            )

        if "upd:greeter" in selected and profile.has_systemd:
            steps.append(
                ExecutionStep(
                    id="greeter",
                    label="Install & enable Nilastia Greeter (greetd)",
                    fn=lambda cb: self._step_greeter(root, profile, cb),
                )
            )

        if ("upd:sys_pkgs" in selected and profile.pkg_manager in ("pacman", "dnf")) or ("upd:greeter" in selected and profile.has_systemd):
            if subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode != 0:
                subprocess.run(["sudo", "-v"], check=False)

        errors = run_steps_with_tui(
            title="Updater",
            steps=steps,
            use_tui=not no_tui,
        )

        self._save_state(root)
        print()
        if errors:
            warn("Nilastia update finished with errors:")
            for err in errors:
                warn(f"  - {err}")
        else:
            info("Nilastia updated and rebuilt successfully.")

    def _inspect_git(self, root: Path) -> tuple[str, bool]:
        if not (root / ".git").is_dir():
            return "Not a git checkout (local build only).", False
        try:
            branch = subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", "--abbrev-ref", "HEAD"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
            rev = subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", "--short", "HEAD"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
            dirty_out = subprocess.check_output(
                ["git", "-C", str(root), "status", "--porcelain", "--untracked-files=no"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
            return f"Repo: branch '{branch}' @ {rev}", bool(dirty_out)
        except Exception:
            return "Git status unavailable.", False

    def _step_git_pull(self, root: Path, log_cb: Callable[[str], None]) -> None:
        rc = stream_command(["git", "-C", str(root), "pull", "--ff-only"], log_cb, check=False)
        if rc != 0:
            log_cb("Fast-forward pull failed (shallow/diverged); fetching origin and rebasing...")
            stream_command(["git", "-C", str(root), "fetch", "origin"], log_cb)
            stream_command(["git", "-C", str(root), "pull", "--rebase", "--autostash"], log_cb)

    def _step_backup(self, log_cb: Callable[[str], None]) -> None:
        log_cb("Running nilastia backup create...")
        BackupCommand(Namespace(action="create", name=None)).run()
        log_cb("Backup completed.")

    def _step_sys_update(
        self,
        profile: SystemProfile,
        noconfirm: bool,
        log_cb: Callable[[str], None],
    ) -> None:
        if profile.family == "arch":
            if profile.aur_helper:
                cmd = [profile.aur_helper, "-Syu", "--noconfirm"]
            else:
                cmd = ["sudo", "pacman", "-Syu", "--noconfirm"]
            stream_command(cmd, log_cb)
        elif profile.family == "fedora":
            cmd = ["sudo", "dnf", "upgrade", "-y"]
            stream_command(cmd, log_cb)

    def _step_rebuild(self, root: Path, log_cb: Callable[[str], None]) -> None:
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
        stream_command(["cmake", "--build", str(build_dir), f"-j{jobs}"], log_cb, cwd=str(root))
        stream_command(["cmake", "--install", str(build_dir)], log_cb, cwd=str(root))

        nexus_desktop = root / "extras" / "nilastia-nexus.desktop"
        if nexus_desktop.is_file():
            apps_dir = Path.home() / ".local" / "share" / "applications"
            apps_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(nexus_desktop, apps_dir / "nilastia-nexus.desktop")
            log_cb(f"Updated {apps_dir / 'nilastia-nexus.desktop'}")

    def _step_restart_shell(self, log_cb: Callable[[str], None]) -> None:
        res = subprocess.run(
            ["systemctl", "--user", "is-active", "--quiet", "niri-nilastia-shell.service"],
            capture_output=True,
        )
        if res.returncode == 0:
            stream_command(["systemctl", "--user", "restart", "niri-nilastia-shell.service"], log_cb)
        else:
            log_cb("niri-nilastia-shell.service is not currently running; skipping restart.")

    def _step_greeter(self, root: Path, profile: SystemProfile, log_cb: Callable[[str], None]) -> None:
        greeter_src = root / "extras" / "greeter"
        if not greeter_src.is_dir():
            log_cb("extras/greeter not found; skipping.")
            return
        missing_pkgs = [b for b in ("greetd", "cage", "foot") if shutil.which(b) is None]
        if missing_pkgs:
            if profile.pkg_manager == "pacman":
                stream_command(["sudo", "pacman", "-S", "--needed", "--noconfirm", "greetd", "cage", "foot"], log_cb)
            elif profile.pkg_manager == "dnf":
                stream_command(["sudo", "dnf", "install", "-y", "greetd", "cage", "foot"], log_cb)
            else:
                raise RuntimeError("Install greetd, cage, and foot manually first.")
        if profile.display_manager and profile.display_manager != "greetd":
            stream_command(["sudo", "systemctl", "disable", f"{profile.display_manager}.service"], log_cb, check=False)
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

    def _save_state(self, root: Path) -> None:
        try:
            rev = subprocess.check_output(
                ["git", "-C", str(root), "rev-parse", "HEAD"],
                text=True,
            ).strip()
        except Exception:
            rev = "local"
        state = DotsState.load()
        state.applied_rev = rev
        state.save()
