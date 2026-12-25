from __future__ import annotations

import fcntl
import os
import pty
import re
import select
import shutil
import struct
import subprocess
import sys
import termios
import time
import tty
from dataclasses import dataclass, field
from typing import Callable

from nilastia.utils.system import SystemProfile


@dataclass
class ChecklistItem:
    id: str
    label: str
    description: str
    enabled: bool = True
    locked: bool = False


@dataclass
class ExecutionStep:
    id: str
    label: str
    fn: Callable[[Callable[[str], None]], None]
    status: str = "pending"  # pending, running, done, warn, failed, skipped
    detail: str = ""


class _Theme:
    """Adaptive ANSI palette (truecolor on modern terminals, clean 16-color on Linux TTY)."""

    def __init__(self) -> None:
        term = os.environ.get("TERM", "")
        colorterm = os.environ.get("COLORTERM", "")
        self.is_linux_tty = term == "linux"
        self.truecolor = colorterm in ("truecolor", "24bit") or (not self.is_linux_tty and "256color" in term)
        self.reset = "\033[0m"
        self.bold = "\033[1m"
        self.dim = "\033[2m"

        if self.is_linux_tty:
            self.tl, self.tr, self.bl, self.br = "+", "+", "+", "+"
            self.h, self.v = "-", "|"
            self.ptr, self.chk, self.dot = ">", "x", "*"
            self.bar_on, self.bar_off, self.ellip = "#", ".", "..."
        else:
            self.tl, self.tr, self.bl, self.br = "╭", "╮", "╰", "╯"
            self.h, self.v = "─", "│"
            self.ptr, self.chk, self.dot = "▸", "✓", "◆"
            self.bar_on, self.bar_off, self.ellip = "█", "░", "…"

        if self.truecolor:
            self.accent = "\033[38;2;203;166;247m"    # Soft mauve
            self.cyan = "\033[38;2;137;220;235m"      # Sky cyan
            self.green = "\033[38;2;166;227;161m"     # Emerald
            self.amber = "\033[38;2;249;226;175m"     # Warm amber
            self.red = "\033[38;2;243;139;168m"       # Rose red
            self.muted = "\033[38;2;147;153;178m"     # Subtext
            self.border = "\033[38;2;88;91;112m"      # Surface border
            self.sel_bg = "\033[48;2;49;50;68m"       # Selected row bg
            self.btn_bg = "\033[48;2;203;166;247;38;2;17;17;27m"
        else:
            self.accent = "\033[35m"
            self.cyan = "\033[36m"
            self.green = "\033[32m"
            self.amber = "\033[33m"
            self.red = "\033[31m"
            self.muted = "\033[90m"
            self.border = "\033[90m"
            self.sel_bg = "\033[7m"
            self.btn_bg = "\033[45;30m"


BANNER = [
    "  ███╗   ██╗██╗██╗      █████╗ ███████╗████████╗██╗ █████╗ ",
    "  ████╗  ██║██║██║     ██╔══██╗██╔════╝╚══██╔══╝██║██╔══██╗",
    "  ██╔██╗ ██║██║██║     ███████║███████╗   ██║   ██║███████║",
    "  ██║╚██╗██║██║██║     ██╔══██║╚════██║   ██║   ██║██╔══██║",
    "  ██║ ╚████║██║███████╗██║  ██║███████║   ██║   ██║██║  ██║",
    "  ╚═╝  ╚═══╝╚═╝╚══════╝╚═╝  ╚═╝╚══════╝   ╚═╝   ╚═╝╚═╝  ╚═╝",
]


BANNER_ASCII = [
    "   _   _ ___ _        _    ____ _____ ___    _    ",
    "  | \\ | |_ _| |      / \\  / ___|_   _|_ _|  / \\   ",
    "  |  \\| || || |     / _ \\ \\___ \\ | |  | |  / _ \\  ",
    "  | |\\  || || |___ / ___ \\ ___) || |  | | / ___ \\ ",
    "  |_| \\_|___|_____/_/   \\_\\____/ |_| |___/_/   \\_\\",
]


def _term_size() -> tuple[int, int]:
    sz = shutil.get_terminal_size((100, 32))
    return max(60, sz.columns), max(20, sz.lines)


def _strip_ansi_len(text: str) -> int:
    import re
    return len(re.sub(r"\033\[[0-9;]*m", "", text))


def _pad(text: str, width: int) -> str:
    vis = _strip_ansi_len(text)
    if vis >= width:
        return text
    return text + (" " * (width - vis))


def _truncate(text: str, max_len: int, ellip: str = "…") -> str:
    if len(text) <= max_len:
        return text
    cut = max(0, max_len - len(ellip))
    return text[:cut] + ellip


class InteractiveWizard:
    """Zero-dependency fullscreen ANSI TUI for Nilastia installation & updates."""

    def __init__(
        self,
        mode_title: str,
        profile: SystemProfile,
        items: list[ChecklistItem],
        info_lines: list[str] | None = None,
    ) -> None:
        self.mode_title = mode_title
        self.profile = profile
        self.items = items
        self.info_lines = info_lines or []
        self.t = _Theme()
        self.cursor = 0
        self.scroll = 0
        self.confirmed = False
        self.aborted = False
        self.row_map: list[tuple[int, int]] = []  # (row_1based, item_idx or -1 for Start, -2 for Quit)

    def run_selection(self) -> bool:
        """Show the interactive checklist. Returns True if user confirmed, False if cancelled."""
        if not sys.stdin.isatty() or not sys.stdout.isatty():
            return True

        fd = sys.stdin.fileno()
        old = termios.tcgetattr(fd)
        try:
            sys.stdout.write("\033[?1049h\033[?1000h\033[?1006h\033[?25l")
            sys.stdout.flush()
            tty.setcbreak(fd)
            self._selection_loop(fd)
        finally:
            sys.stdout.write("\033[?1000l\033[?1006l\033[?25h\033[?1049l")
            sys.stdout.flush()
            termios.tcsetattr(fd, termios.TCSADRAIN, old)

        return self.confirmed and not self.aborted

    def _selection_loop(self, fd: int) -> None:
        self._draw_selection()
        while True:
            r, _, _ = select.select([sys.stdin], [], [], 0.25)
            if not r:
                continue
            seq = os.read(fd, 1024).decode("utf-8", errors="ignore")
            if not seq:
                continue

            if seq in ("q", "Q", "\x1b", "\x03"):
                self.aborted = True
                return

            if seq in ("\r", "\n"):
                self.confirmed = True
                return

            if seq == " ":
                item = self.items[self.cursor]
                if not item.locked:
                    item.enabled = not item.enabled
                self._draw_selection()
                continue

            if seq in ("\x1b[A", "k", "K"):
                self.cursor = (self.cursor - 1) % len(self.items)
                self._draw_selection()
                continue

            if seq in ("\x1b[B", "j", "J"):
                self.cursor = (self.cursor + 1) % len(self.items)
                self._draw_selection()
                continue

            if seq in ("a", "A"):
                for it in self.items:
                    if not it.locked:
                        it.enabled = True
                self._draw_selection()
                continue

            # SGR Mouse click: \x1b[<btn;col;rowM
            if seq.startswith("\x1b[<") and seq.endswith("M"):
                try:
                    parts = seq[3:-1].split(";")
                    btn, _col, row = int(parts[0]), int(parts[1]), int(parts[2])
                    if btn == 0:
                        for mapped_row, idx in self.row_map:
                            if mapped_row == row:
                                if idx == -1:
                                    self.confirmed = True
                                    return
                                if idx == -2:
                                    self.aborted = True
                                    return
                                self.cursor = idx
                                if not self.items[idx].locked:
                                    self.items[idx].enabled = not self.items[idx].enabled
                                self._draw_selection()
                                break
                    elif btn == 64:
                        self.cursor = max(0, self.cursor - 1)
                        self._draw_selection()
                    elif btn == 65:
                        self.cursor = min(len(self.items) - 1, self.cursor + 1)
                        self._draw_selection()
                except Exception:
                    pass

    def _draw_selection(self) -> None:
        cols, rows = _term_size()
        w = min(cols - 2, 96)
        inner = w - 4
        t = self.t
        lines: list[str] = []
        self.row_map = []

        # Banner
        banner_lines = BANNER_ASCII if t.is_linux_tty else BANNER
        for b_line in banner_lines:
            lines.append(f"  {t.accent}{t.bold}{_truncate(b_line, cols - 4, t.ellip)}{t.reset}")
        lines.append(
            f"  {t.cyan}{t.bold}{t.dot} NILASTIA {self.mode_title.upper()}{t.reset}"
            f"  {t.muted}{t.v} Universal Niri + Quickshell Workspace{t.reset}"
        )
        lines.append("")

        # System profile box
        pkg_str = self.profile.pkg_manager or "none (binary-check mode)"
        if self.profile.aur_helper:
            pkg_str += f" + {self.profile.aur_helper}"
        env_str = f"VM ({self.profile.vm_type})" if self.profile.is_vm else "Bare Metal"
        pwr_str = self.profile.power_daemon or "none active"

        lines.append(f"  {t.border}{t.tl}{t.h * (w - 2)}{t.tr}{t.reset}")
        lines.append(
            f"  {t.border}{t.v}{t.reset} "
            + _pad(
                f"{t.bold}System:{t.reset} {t.cyan}{_truncate(self.profile.distro_name, 34, t.ellip)}{t.reset}  "
                f"{t.bold}PkgMgr:{t.reset} {t.green}{pkg_str}{t.reset}",
                inner + 1,
            )
            + f"{t.border}{t.v}{t.reset}"
        )
        lines.append(
            f"  {t.border}{t.v}{t.reset} "
            + _pad(
                f"{t.bold}Host:{t.reset} {env_str}   "
                f"{t.bold}Power:{t.reset} {pwr_str}   "
                f"{t.bold}Systemd:{t.reset} {'yes' if self.profile.has_systemd else 'no'}",
                inner + 1,
            )
            + f"{t.border}{t.v}{t.reset}"
        )
        for info_line in self.info_lines:
            lines.append(
                f"  {t.border}{t.v}{t.reset} "
                + _pad(f"{t.amber}{_truncate(info_line, inner, t.ellip)}{t.reset}", inner + 1)
                + f"{t.border}{t.v}{t.reset}"
            )
        lines.append(f"  {t.border}{t.bl}{t.h * (w - 2)}{t.br}{t.reset}")
        lines.append("")

        # Component checklist (scroll-windowed to fit terminal height)
        lines.append(
            f"  {t.bold}Select Components & Steps{t.reset} "
            f"{t.muted}(Up/Down · Space toggle · A all · Enter start · Q quit){t.reset}"
        )
        lines.append(f"  {t.border}{t.tl}{t.h * (w - 2)}{t.tr}{t.reset}")

        avail_item_rows = max(4, rows - len(lines) - 5)
        max_visible = max(2, avail_item_rows // 2)
        if self.cursor < self.scroll:
            self.scroll = self.cursor
        elif self.cursor >= self.scroll + max_visible:
            self.scroll = self.cursor - max_visible + 1

        visible_slice = list(enumerate(self.items))[self.scroll : self.scroll + max_visible]
        for idx, item in visible_slice:
            is_sel = idx == self.cursor
            pointer = f"{t.accent}{t.ptr}{t.reset}" if is_sel else " "
            if item.locked:
                box = f"{t.green}[{t.chk}]{t.reset}"
                tag = f"{t.muted}(required){t.reset}"
            elif item.enabled:
                box = f"{t.green}[{t.chk}]{t.reset}"
                tag = ""
            else:
                box = f"{t.muted}[ ]{t.reset}"
                tag = ""

            title_part = f"{pointer} {box} {t.bold}{item.label}{t.reset} {tag}"
            desc_part = f"      {t.muted}{_truncate(item.description, inner - 6, t.ellip)}{t.reset}"

            row_num = len(lines) + 1
            self.row_map.append((row_num, idx))
            bg = t.sel_bg if is_sel else ""
            lines.append(f"  {t.border}{t.v}{t.reset}{bg} {_pad(title_part, inner)} {t.reset}{t.border}{t.v}{t.reset}")
            self.row_map.append((row_num + 1, idx))
            lines.append(f"  {t.border}{t.v}{t.reset}{bg} {_pad(desc_part, inner)} {t.reset}{t.border}{t.v}{t.reset}")

        lines.append(f"  {t.border}{t.bl}{t.h * (w - 2)}{t.br}{t.reset}")
        if len(self.items) > max_visible:
            lines.append(
                f"  {t.muted}Showing {self.scroll + 1}-{min(len(self.items), self.scroll + max_visible)} of {len(self.items)} items{t.reset}"
            )
        else:
            lines.append("")

        btn_row = len(lines) + 1
        self.row_map.append((btn_row, -1))
        lines.append(
            f"  {t.btn_bg}{t.bold}  [ Enter ] Start {self.mode_title}  {t.reset}   "
            f"{t.muted}[ Q ] Cancel{t.reset}"
        )

        sys.stdout.write("\033[H\033[J" + "\r\n".join(lines))
        sys.stdout.flush()


def run_steps_with_tui(
    title: str,
    steps: list[ExecutionStep],
    use_tui: bool = True,
) -> list[str]:
    """Execute steps with a live framed progress TUI (or plain logs when headless).

    Returns a list of error strings (empty if all succeeded).
    """
    errors: list[str] = []
    interactive = use_tui and sys.stdin.isatty() and sys.stdout.isatty()
    t = _Theme()
    log_buffer: list[str] = []

    def draw_progress(active_idx: int) -> None:
        if not interactive:
            return
        cols, rows = _term_size()
        w = min(cols - 2, 96)
        inner = w - 4
        done_count = sum(1 for s in steps if s.status in ("done", "warn", "skipped", "failed"))
        pct = int((done_count / max(1, len(steps))) * 100)
        bar_w = max(20, min(40, inner - 20))
        filled = int((pct / 100) * bar_w)
        bar = f"{t.accent}{t.bar_on * filled}{t.border}{t.bar_off * (bar_w - filled)}{t.reset}"

        out: list[str] = [
            f"  {t.cyan}{t.bold}{t.dot} NILASTIA {title.upper()}{t.reset}   [{bar}] {t.bold}{pct:3d}%{t.reset}",
            "",
            f"  {t.border}{t.tl}{t.h * (w - 2)}{t.tr}{t.reset}",
        ]
        for idx, s in enumerate(steps):
            if s.status == "done":
                badge = f"{t.green}[ OK ]{t.reset}"
            elif s.status == "running":
                badge = f"{t.cyan}[RUN ]{t.reset}"
            elif s.status == "warn":
                badge = f"{t.amber}[WARN]{t.reset}"
            elif s.status == "failed":
                badge = f"{t.red}[FAIL]{t.reset}"
            elif s.status == "skipped":
                badge = f"{t.muted}[SKIP]{t.reset}"
            else:
                badge = f"{t.muted}[WAIT]{t.reset}"

            pointer = f"{t.accent}{t.ptr}{t.reset}" if idx == active_idx else " "
            detail = f" {t.muted}- {_truncate(s.detail, 32, t.ellip)}{t.reset}" if s.detail else ""
            row_txt = f"{pointer} {badge} {s.label}{detail}"
            out.append(f"  {t.border}{t.v}{t.reset} {_pad(row_txt, inner + 1)}{t.border}{t.v}{t.reset}")

        out.append(f"  {t.border}{t.bl}{t.h * (w - 2)}{t.br}{t.reset}")

        # Live log viewport
        avail_logs = max(4, rows - len(out) - 5)
        out.append(f"  {t.muted}Live Output:{t.reset}")
        out.append(f"  {t.border}{t.tl}{t.h * (w - 2)}{t.tr}{t.reset}")
        tail = log_buffer[-avail_logs:]
        for l_idx in range(avail_logs):
            txt = tail[l_idx] if l_idx < len(tail) else ""
            out.append(f"  {t.border}{t.v}{t.reset} {_pad(t.muted + _truncate(txt, inner, t.ellip) + t.reset, inner + 1)}{t.border}{t.v}{t.reset}")
        out.append(f"  {t.border}{t.bl}{t.h * (w - 2)}{t.br}{t.reset}")

        sys.stdout.write("\033[H\033[J" + "\r\n".join(out))
        sys.stdout.flush()

    if interactive:
        sys.stdout.write("\033[?1049h\033[?25l")
        sys.stdout.flush()

    try:
        for idx, step in enumerate(steps):
            step.status = "running"
            last_is_cr = False

            def log_cb(line: str) -> None:
                nonlocal last_is_cr
                is_cr = line.startswith("\r")
                clean = (line[1:] if is_cr else line).rstrip("\n")
                if not clean:
                    return
                if interactive:
                    if last_is_cr and log_buffer:
                        log_buffer[-1] = clean
                    else:
                        log_buffer.append(clean)
                    last_is_cr = is_cr
                    if len(log_buffer) > 200:
                        del log_buffer[:100]
                    draw_progress(idx)
                elif not is_cr:
                    print(f"  [{step.id}] {clean}")
                    print(f"  [{step.id}] {clean}")

            draw_progress(idx)
            try:
                step.fn(log_cb)
                if step.status == "running":
                    step.status = "done"
            except Exception as e:
                step.status = "failed"
                step.detail = str(e)
                errors.append(f"{step.label}: {e}")
                log_cb(f"ERROR: {e}")
            draw_progress(idx)
    finally:
        if interactive:
            sys.stdout.write("\033[?25h\033[?1049l")
            sys.stdout.flush()

    return errors


_ANSI_RE = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07]*\x07")


def stream_command(
    cmd: list[str],
    log_cb: Callable[[str], None],
    cwd: str | None = None,
    check: bool = True,
) -> int:
    """Run a command inside a PTY (with pipe fallback) and stream lines + live \\r progress."""
    log_cb(f"$ {' '.join(cmd)}")
    try:
        master_fd, slave_fd = pty.openpty()
    except OSError:
        return _stream_command_pipe(cmd, log_cb, cwd=cwd, check=check)

    cols, rows = _term_size()
    pty_cols = max(40, min(cols - 6, 92))
    try:
        fcntl.ioctl(slave_fd, termios.TIOCSWINSZ, struct.pack("HHHH", max(10, rows), pty_cols, 0, 0))
    except OSError:
        pass

    try:
        proc = subprocess.Popen(
            cmd,
            cwd=cwd,
            stdin=subprocess.DEVNULL,
            stdout=slave_fd,
            stderr=slave_fd,
            close_fds=True,
        )
    finally:
        os.close(slave_fd)

    start_ts = time.monotonic()
    last_output_ts = start_ts
    last_cr_ts = 0.0
    buf = ""

    def _flush_segments(final: bool = False) -> None:
        nonlocal buf, last_cr_ts
        while buf:
            nl_idx = buf.find("\n")
            cr_idx = buf.find("\r")
            if nl_idx == -1 and cr_idx == -1:
                break
            if cr_idx != -1 and (nl_idx == -1 or cr_idx < nl_idx):
                if cr_idx + 1 < len(buf) and buf[cr_idx + 1] == "\n":
                    line = _ANSI_RE.sub("", buf[:cr_idx]).strip()
                    buf = buf[cr_idx + 2 :]
                    if line:
                        log_cb(line)
                elif cr_idx + 1 == len(buf) and not final:
                    # Wait for the next byte in case this is a \r\n sequence
                    break
                else:
                    line = _ANSI_RE.sub("", buf[:cr_idx]).strip()
                    buf = buf[cr_idx + 1 :]
                    now = time.monotonic()
                    if line and (now - last_cr_ts >= 0.15):
                        last_cr_ts = now
                        log_cb("\r" + line)
            else:
                line = _ANSI_RE.sub("", buf[:nl_idx]).strip()
                buf = buf[nl_idx + 1 :]
                if line:
                    log_cb(line)
        if final and buf:
            line = _ANSI_RE.sub("", buf).strip()
            buf = ""
            if line:
                log_cb(line)

    try:
        while True:
            rlist, _, _ = select.select([master_fd], [], [], 1.0)
            if master_fd in rlist:
                try:
                    chunk = os.read(master_fd, 4096)
                except OSError:
                    break
                if not chunk:
                    break
                last_output_ts = time.monotonic()
                buf += chunk.decode("utf-8", errors="replace")
                _flush_segments(final=False)
            else:
                now = time.monotonic()
                if proc.poll() is not None:
                    break
                if now - last_output_ts >= 2.0 and now - last_cr_ts >= 1.0:
                    last_cr_ts = now
                    log_cb(f"\rWorking... ({int(now - start_ts)}s elapsed)")
        _flush_segments(final=True)
    finally:
        os.close(master_fd)

    rc = proc.wait()
    if check and rc != 0:
        raise RuntimeError(f"Command exited with status {rc}: {' '.join(cmd)}")
    return rc


def _stream_command_pipe(
    cmd: list[str],
    log_cb: Callable[[str], None],
    cwd: str | None = None,
    check: bool = True,
) -> int:
    """Fallback pipe-based command streaming when PTY allocation is unavailable."""
    proc = subprocess.Popen(
        cmd,
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
    )
    assert proc.stdout is not None
    for line in proc.stdout:
        log_cb(line.rstrip())
    rc = proc.wait()
    if check and rc != 0:
        raise RuntimeError(f"Command exited with status {rc}: {' '.join(cmd)}")
    return rc
