import json
import os
import random
import subprocess
import sys
from argparse import Namespace
from pathlib import Path
from typing import cast

from PIL import Image

try:
    from materialyoucolor.hct import Hct
    from materialyoucolor.utils.color_utils import argb_from_rgb
    from nilastia.utils.material import get_colours_for_image
    _HAS_MATERIAL = True
except ImportError:
    Hct = None  # type: ignore[assignment]
    argb_from_rgb = None  # type: ignore[assignment]
    get_colours_for_image = None  # type: ignore[assignment]
    _HAS_MATERIAL = False

from nilastia.utils.colourfulness import get_variant
from nilastia.utils.paths import (
    compute_hash,
    get_config,
    wallpaper_link_path,
    wallpaper_path_path,
    wallpaper_thumbnail_path,
    wallpapers_cache_dir,
)
from nilastia.utils.scheme import Scheme, get_scheme
from nilastia.utils.theme import apply_colours


def is_valid_image(path: Path) -> bool:
    return path.is_file() and path.suffix.lower() in [
        ".jpg", ".jpeg", ".png", ".webp", ".tif", ".tiff", ".gif",
        ".mp4", ".webm", ".mkv", ".mov"
    ]


def check_wall(wall: Path, filter_size: tuple[int, int], threshold: float) -> bool:
    with Image.open(wall) as img:
        width, height = img.size
        return width >= filter_size[0] * threshold and height >= filter_size[1] * threshold


def get_wallpaper() -> str | None:
    try:
        return wallpaper_path_path.read_text()
    except IOError:
        return None


def _get_output_sizes() -> list[tuple[int, int]]:
    """Query connected output dimensions from Niri."""
    try:
        out = subprocess.check_output(["niri", "msg", "-j", "outputs"], text=True, stderr=subprocess.DEVNULL)
        data = json.loads(out)
        sizes: list[tuple[int, int]] = []
        for info in data.values():
            logical = info.get("logical") or {}
            w, h = logical.get("width"), logical.get("height")
            if isinstance(w, int) and isinstance(h, int) and w > 0 and h > 0:
                sizes.append((w, h))
        return sizes
    except Exception:
        return []


def get_wallpapers(args: Namespace) -> list[Path]:
    directory = Path(args.random)
    if not directory.is_dir():
        return []

    walls = [f for f in directory.rglob("*") if is_valid_image(f)]

    if args.no_filter:
        return walls

    sizes = _get_output_sizes()
    if not sizes:
        return walls
    filter_size = min(w for w, _ in sizes), min(h for _, h in sizes)

    return [f for f in walls if check_wall(f, filter_size, args.threshold)]


def get_thumb(wall: Path, cache: Path) -> Path:
    thumb = cache / "thumbnail.jpg"

    if not thumb.exists():
        with Image.open(wall) as img:
            img = img.convert("RGB")
            img.thumbnail((128, 128), Image.Resampling.NEAREST)
            thumb.parent.mkdir(parents=True, exist_ok=True)
            img.save(thumb, "JPEG")

    return thumb


def get_smart_opts(wall: Path, cache: Path) -> dict:
    opts_cache = cache / "smart.json"

    try:
        return json.loads(opts_cache.read_text())
    except (IOError, json.JSONDecodeError):
        pass

    opts = {}

    with Image.open(get_thumb(wall, cache)) as img:
        opts["variant"] = get_variant(img)
        img.thumbnail((1, 1), Image.Resampling.LANCZOS)

        # Cast the pixel to a tuple of 3 integers to safely unpack it
        pixel = cast(tuple[int, int, int], img.getpixel((0, 0)))
        hct = Hct.from_int(argb_from_rgb(*pixel))

        opts["mode"] = "light" if hct.tone > 60 else "dark"

    opts_cache.parent.mkdir(parents=True, exist_ok=True)
    with opts_cache.open("w") as f:
        json.dump(opts, f)

    return opts


def get_colours_for_wall(wall: Path | str, no_smart: bool) -> None:
    wall = Path(wall)
    scheme = get_scheme()
    cache = wallpapers_cache_dir / compute_hash(wall)

    if wall.suffix.lower() == ".gif":
        wall = convert_gif(wall)

    name = "dynamic"

    if not no_smart:
        smart_opts = get_smart_opts(wall, cache)
        scheme = Scheme(
            {
                "name": name,
                "flavour": scheme.flavour,
                "mode": smart_opts["mode"],
                "variant": smart_opts["variant"],
                "colours": scheme.colours,
            }
        )

    return {
        "name": name,
        "flavour": scheme.flavour,
        "mode": scheme.mode,
        "variant": scheme.variant,
        "colours": get_colours_for_image(get_thumb(wall, cache), scheme),
    }


def convert_gif(wall: Path) -> Path:
    cache = wallpapers_cache_dir / compute_hash(wall)
    output_path = cache / "first_frame.png"

    if not output_path.exists():
        output_path.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(wall) as img:
            try:
                img.seek(0)
            except EOFError:
                pass

            img = img.convert("RGB")
            img.save(output_path, "PNG")

    return output_path


def set_wallpaper(wall: Path, no_smart: bool) -> None:
    # Make path absolute
    wall = Path(wall).resolve()

    if not is_valid_image(wall):
        raise ValueError(f'"{wall}" is not a valid image')

    # Use gif's 1st frame, or fallback for videos
    wall_cache = wall
    if wall.suffix.lower() == ".gif":
        wall_cache = convert_gif(wall)

    static_suffixes = [".jpg", ".jpeg", ".png", ".webp", ".tif", ".tiff"]
    if wall_cache.suffix.lower() not in static_suffixes:
        fallback_assets = [
            Path(os.path.expanduser("~/.config/quickshell/niri-nilastia-shell/assets/wallpaper.webp")),
            Path("/usr/share/backgrounds/default.png"),
            Path("/usr/share/wallpapers/default.png")
        ]
        for fa in fallback_assets:
            if fa.is_file():
                wall_cache = fa
                break

    # Update files
    wallpaper_path_path.parent.mkdir(parents=True, exist_ok=True)
    wallpaper_path_path.write_text(str(wall))
    wallpaper_link_path.parent.mkdir(parents=True, exist_ok=True)
    wallpaper_link_path.unlink(missing_ok=True)
    wallpaper_link_path.symlink_to(wall)

    cache = wallpapers_cache_dir / compute_hash(wall_cache)

    # Generate thumbnail or get from cache
    thumb = get_thumb(wall_cache, cache)
    wallpaper_thumbnail_path.parent.mkdir(parents=True, exist_ok=True)
    wallpaper_thumbnail_path.unlink(missing_ok=True)
    wallpaper_thumbnail_path.symlink_to(thumb)

    scheme = get_scheme()

    if _HAS_MATERIAL:
        # Change mode and variant based on wallpaper colour
        if scheme.name == "dynamic" and not no_smart:
            smart_opts = get_smart_opts(wall_cache, cache)
            scheme.mode = smart_opts["mode"]
            scheme.variant = smart_opts["variant"]

        # Update colours
        scheme.update_colours()
        apply_colours(scheme.colours, scheme.mode)
    else:
        print("Warning: materialyoucolor is not installed; wallpaper updated without dynamic Material colour extraction.", file=sys.stderr)

    # Run custom post-hook if configured
    cfg = get_config().get("wallpaper", {})
    if post_hook := cfg.get("postHook"):
        subprocess.run(
            post_hook,
            shell=True,
            env={
                **os.environ,
                "WALLPAPER_PATH": str(wall),
                "SCHEME_NAME": scheme.name,
                "SCHEME_FLAVOUR": scheme.flavour,
                "SCHEME_MODE": scheme.mode,
                "SCHEME_VARIANT": scheme.variant,
                "SCHEME_COLOURS": json.dumps(scheme.colours),
                "THUMBNAIL_PATH": str(thumb),
            },
            stderr=subprocess.DEVNULL,
        )


def set_random(args: Namespace) -> None:
    wallpapers = get_wallpapers(args)

    if not wallpapers:
        raise ValueError("No valid wallpapers found")

    try:
        last_wall = wallpaper_path_path.read_text()
        wallpapers.remove(Path(last_wall))

        if not wallpapers:
            raise ValueError("Only valid wallpaper is current")
    except (FileNotFoundError, ValueError):
        pass

    set_wallpaper(random.choice(wallpapers), args.no_smart)
