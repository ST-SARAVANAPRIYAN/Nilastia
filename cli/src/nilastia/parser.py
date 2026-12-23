import argparse
import importlib
import sys
from typing import Any, Callable

from nilastia.utils.dots.packages import AUR_HELPERS
from nilastia.utils.paths import wallpapers_dir


def _lazy_cmd(subcommand: str, cls_name: str = "Command") -> Callable[[argparse.Namespace], Any]:
    """Defer importing subcommands (and optional deps like PIL/materialyoucolor) until invoked."""
    def _loader(args: argparse.Namespace) -> Any:
        mod = importlib.import_module(f"nilastia.subcommands.{subcommand}")
        return getattr(mod, cls_name)(args)
    return _loader


def parse_args() -> tuple[argparse.ArgumentParser, argparse.Namespace]:
    parser = argparse.ArgumentParser(prog="nilastia", description="Main control script for the Nilastia workspace")
    parser.add_argument("-v", "--version", action="store_true", help="print the current version")

    # Add subcommand parsers
    command_parser = parser.add_subparsers(
        title="subcommands", description="valid subcommands", metavar="COMMAND", help="the subcommand to run"
    )

    # Create parser for shell opts
    shell_parser = command_parser.add_parser("shell", help="start or message the shell")
    shell_parser.set_defaults(cls=_lazy_cmd("shell"))
    shell_parser.add_argument("message", nargs="*", help="a message to send to the shell")
    shell_parser.add_argument("-d", "--daemon", action="store_true", help="start the shell detached")
    shell_parser.add_argument("-s", "--show", action="store_true", help="print all shell IPC commands")
    shell_parser.add_argument("-l", "--log", action="store_true", help="print the shell log")
    shell_parser.add_argument("-k", "--kill", action="store_true", help="kill the shell")
    shell_parser.add_argument("--log-rules", metavar="RULES", help="log rules to apply")

    # Create parser for toggle opts
    toggle_parser = command_parser.add_parser("toggle", help="toggle a special workspace")
    toggle_parser.set_defaults(cls=_lazy_cmd("toggle"))
    toggle_parser.add_argument("workspace", help="the workspace to toggle")

    # Create parser for scheme opts
    scheme_parser = command_parser.add_parser("scheme", help="manage the colour scheme")
    scheme_command_parser = scheme_parser.add_subparsers(title="subcommands")

    list_parser = scheme_command_parser.add_parser("list", help="list available schemes")
    list_parser.set_defaults(cls=_lazy_cmd("scheme", "List"))
    list_parser.add_argument("-n", "--names", action="store_true", help="list scheme names")
    list_parser.add_argument("-f", "--flavours", action="store_true", help="list scheme flavours")
    list_parser.add_argument("-m", "--modes", action="store_true", help="list scheme modes")
    list_parser.add_argument("-v", "--variants", action="store_true", help="list scheme variants")

    get_parser = scheme_command_parser.add_parser("get", help="get scheme properties")
    get_parser.set_defaults(cls=_lazy_cmd("scheme", "Get"))
    get_parser.add_argument("-n", "--name", action="store_true", help="print the current scheme name")
    get_parser.add_argument("-f", "--flavour", action="store_true", help="print the current scheme flavour")
    get_parser.add_argument("-m", "--mode", action="store_true", help="print the current scheme mode")
    get_parser.add_argument("-v", "--variant", action="store_true", help="print the current scheme variant")

    scheme_names = None
    scheme_var_choices = None
    if len(sys.argv) > 1 and sys.argv[1] == "scheme":
        from nilastia.utils.scheme import get_scheme_names, scheme_variants
        scheme_names = get_scheme_names()
        scheme_var_choices = scheme_variants

    set_parser = scheme_command_parser.add_parser("set", help="set the current scheme")
    set_parser.set_defaults(cls=_lazy_cmd("scheme", "Set"))
    set_parser.add_argument("--notify", action="store_true", help="send a notification on error")
    set_parser.add_argument("-r", "--random", action="store_true", help="switch to a random scheme")
    set_parser.add_argument("-n", "--name", choices=scheme_names, help="the name of the scheme to switch to")
    set_parser.add_argument("-f", "--flavour", help="the flavour to switch to")
    set_parser.add_argument("-m", "--mode", choices=["dark", "light"], help="the mode to switch to")
    set_parser.add_argument("-v", "--variant", choices=scheme_var_choices, help="the variant to switch to")

    # Create parser for screenshot opts
    screenshot_parser = command_parser.add_parser("screenshot", help="take a screenshot")
    screenshot_parser.set_defaults(cls=_lazy_cmd("screenshot"))
    screenshot_parser.add_argument("-r", "--region", nargs="?", const="slurp", help="take a screenshot of a region")
    screenshot_parser.add_argument(
        "-f", "--freeze", action="store_true", help="freeze the screen while selecting a region"
    )

    # Create parser for record opts
    record_parser = command_parser.add_parser("record", help="start a screen recording")
    record_parser.set_defaults(cls=_lazy_cmd("record"))
    record_parser.add_argument("--start", action="store_true", help="start recording if not already running")
    record_parser.add_argument("--stop", action="store_true", help="stop recording if running")
    record_parser.add_argument("-r", "--region", nargs="?", const="slurp", help="record a region")
    record_parser.add_argument("-s", "--sound", action="store_true", help="record audio")
    record_parser.add_argument("-p", "--pause", action="store_true", help="pause/resume the recording")
    record_parser.add_argument("-c", "--clipboard", action="store_true", help="copy recording path to clipboard")
    record_parser.add_argument(
        "--gpu",
        choices=["auto", "nvidia", "intel"],
        default=None,
        help="GPU to use for encoding (default: auto-detect NVIDIA dGPU)",
    )
    record_parser.add_argument(
        "-k",
        "--codec",
        choices=["auto", "h264", "hevc", "av1"],
        default=None,
        help="video codec to use for encoding",
    )
    record_parser.add_argument(
        "-b",
        "--backend",
        choices=["auto", "wf-recorder", "gpu-screen-recorder"],
        default=None,
        help="screen recorder backend to use (default: auto)",
    )
    record_parser.add_argument(
        "-f",
        "--fps",
        type=int,
        default=None,
        help="target recording framerate (default: 60 for locked stability)",
    )
    record_parser.add_argument(
        "-q",
        "--quality",
        choices=["medium", "high", "very_high", "ultra"],
        default=None,
        help="video quality preset",
    )

    # Create parser for clipboard opts
    clipboard_parser = command_parser.add_parser("clipboard", help="open clipboard history")
    clipboard_parser.set_defaults(cls=_lazy_cmd("clipboard"))
    clipboard_parser.add_argument("-d", "--delete", action="store_true", help="delete from clipboard history")

    # Create parser for emoji-picker opts
    emoji_parser = command_parser.add_parser("emoji", help="emoji/glyph utilities")
    emoji_parser.set_defaults(cls=_lazy_cmd("emoji"))
    emoji_parser.add_argument("-p", "--picker", action="store_true", help="open the emoji/glyph picker")
    emoji_parser.add_argument("-f", "--fetch", action="store_true", help="fetch emoji/glyph data from remote")

    wallpaper_print_const = None
    if len(sys.argv) > 1 and sys.argv[1] == "wallpaper":
        from nilastia.utils.wallpaper import get_wallpaper
        wallpaper_print_const = get_wallpaper()

    # Create parser for wallpaper opts
    wallpaper_parser = command_parser.add_parser("wallpaper", help="manage the wallpaper")
    wallpaper_parser.set_defaults(cls=_lazy_cmd("wallpaper"))
    wallpaper_parser.add_argument(
        "-p", "--print", nargs="?", const=wallpaper_print_const, metavar="PATH", help="print the scheme for a wallpaper"
    )
    wallpaper_parser.add_argument(
        "-r", "--random", nargs="?", const=wallpapers_dir, metavar="DIR", help="switch to a random wallpaper"
    )
    wallpaper_parser.add_argument("-f", "--file", help="the path to the wallpaper to switch to")
    wallpaper_parser.add_argument("-n", "--no-filter", action="store_true", help="do not filter by size")
    wallpaper_parser.add_argument(
        "-t",
        "--threshold",
        default=0.8,
        help="the minimum percentage of the largest monitor size the image must be greater than to be selected",
    )
    wallpaper_parser.add_argument(
        "-N",
        "--no-smart",
        action="store_true",
        help="do not automatically change the scheme mode based on wallpaper colour",
    )

    # Create parser for resizer opts
    resizer_parser = command_parser.add_parser("resizer", help="window resizer daemon")
    resizer_parser.set_defaults(cls=_lazy_cmd("resizer"))
    resizer_parser.add_argument("-d", "--daemon", action="store_true", help="start the resizer daemon")
    resizer_parser.add_argument(
        "pattern",
        nargs="?",
        help="pattern to match against windows ('active' for current window only, 'pip' for quick pip mode)",
    )
    resizer_parser.add_argument(
        "match_type",
        nargs="?",
        metavar="match_type",
        choices=["titleContains", "titleExact", "titleRegex", "initialTitle"],
        help="type of pattern matching (titleContains,titleExact,titleRegex,initialTitle)",
    )
    resizer_parser.add_argument("width", nargs="?", help="width to resize to")
    resizer_parser.add_argument("height", nargs="?", help="height to resize to")
    resizer_parser.add_argument("actions", nargs="?", help="comma-separated actions to apply (float,center,pip)")

    # Create parser for install opts
    install_parser = command_parser.add_parser(
        "install",
        help="install Nilastia workspace (interactive TUI)",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    install_parser.set_defaults(cls=_lazy_cmd("install"))
    install_parser.add_argument("--aur-helper", choices=AUR_HELPERS, help="the AUR helper to use")
    install_parser.add_argument("--skip-packages", action="store_true", help="skip distro package installation")
    install_parser.add_argument("--no-tui", action="store_true", help="use plain terminal output instead of interactive TUI")
    install_parser.add_argument("--noconfirm", action="store_true", help="use defaults for all prompts without TUI")
    install_parser.add_argument("--minimal", action="store_true", help="install core desktop only (optional extras offered on first login)")
    install_parser.add_argument("--extras", action="store_true", help="install optional essentials only (used by first-run onboarding)")

    # Create parser for update opts
    update_parser = command_parser.add_parser("update", help="update and rebuild Nilastia workspace")
    update_parser.set_defaults(cls=_lazy_cmd("update"))
    update_parser.add_argument("--aur-helper", choices=AUR_HELPERS, help="the AUR helper to use")
    update_parser.add_argument("--no-tui", action="store_true", help="use plain terminal output instead of interactive TUI")
    update_parser.add_argument("--noconfirm", action="store_true", help="use defaults for all prompts without TUI")

    # Create parser for output opts
    output_parser = command_parser.add_parser("output", help="configure niri outputs")
    output_parser.set_defaults(cls=_lazy_cmd("output"))
    output_parser.add_argument("name", help="the name of the output/display to configure")
    output_parser.add_argument("-m", "--mode", help="the resolution mode, e.g. 1920x1080@60.001")
    output_parser.add_argument("-s", "--scale", type=float, help="the scaling factor, e.g. 1.0 or 2.0")
    output_parser.add_argument("--vrr", dest="vrr", action="store_const", const=True, help="enable variable refresh rate")
    output_parser.add_argument("--no-vrr", dest="vrr", action="store_const", const=False, help="disable variable refresh rate")
    output_parser.add_argument("--off", dest="status", action="store_const", const="off", help="disable the output")
    output_parser.add_argument("--on", dest="status", action="store_const", const="on", help="enable the output")

    # Create parser for backup opts
    backup_parser = command_parser.add_parser("backup", help="manage configuration backups")
    backup_parser.set_defaults(cls=_lazy_cmd("backup"))
    backup_parser.add_argument("action", choices=["create", "list", "restore"], help="backup action to perform")
    backup_parser.add_argument("-n", "--name", help="name of the backup archive to create or restore")

    # Create parser for doctor opts
    doctor_parser = command_parser.add_parser("doctor", help="run system health diagnostics")
    doctor_parser.set_defaults(cls=_lazy_cmd("doctor"))

    # Create parser for uninstall opts
    uninstall_parser = command_parser.add_parser("uninstall", help="uninstall the Nilastia dotfiles")
    uninstall_parser.set_defaults(cls=_lazy_cmd("uninstall"))

    # Create parser for tui opts
    tui_parser = command_parser.add_parser("tui", help="open interactive clickable terminal control dashboard")
    tui_parser.set_defaults(cls=_lazy_cmd("tui"))

    # Create parser for lock opts
    lock_parser = command_parser.add_parser("lock", help="lock the screen")
    lock_parser.set_defaults(cls=_lazy_cmd("lock"))

    # Create parser for config opts (nilastia-needle)
    config_parser = command_parser.add_parser("config", help="natural-language configuration powered by Needle 2")
    config_parser.set_defaults(cls=_lazy_cmd("config"))
    config_subparsers = config_parser.add_subparsers(title="subcommands", dest="config_subcommand")

    ask_parser = config_subparsers.add_parser("ask", help="modify configuration using natural language")
    ask_parser.set_defaults(cls=_lazy_cmd("config"))
    ask_parser.add_argument("query", nargs="+", help="natural language request")
    ask_parser.add_argument("--dry-run", action="store_true", help="simulate changes without modifying files")
    ask_parser.add_argument("--explain", action="store_true", help="display extracted intent, confidence, and details")
    ask_parser.add_argument(
        "--confidence", type=float, default=0.80, help="confidence threshold for applying changes (default: 0.80)"
    )
    ask_parser.add_argument("--model", type=str, default=None, help="path to custom Needle weights or .cact archive")
    ask_parser.add_argument("--no-fallback", action="store_true", help="disable deterministic rule-based fallback")

    return parser, parser.parse_args()
