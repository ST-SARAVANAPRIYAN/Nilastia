use std::fs;
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use image::imageops::FilterType;
use image::GenericImageView;
use material_colors::color::Argb;
use material_colors::hct::Hct;
use rand::seq::SliceRandom;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

use crate::material::get_colours_for_image;
use crate::paths::{
    compute_hash, get_config, home_dir, wallpaper_link_path, wallpaper_path_path,
    wallpaper_thumbnail_path, wallpapers_cache_dir, wallpapers_dir,
};
use crate::scheme::{get_scheme, Scheme};
use crate::theme::apply_colours;

#[derive(Serialize, Deserialize)]
struct SmartOpts {
    mode: String,
    variant: String,
}

fn is_valid_image(path: &Path) -> bool {
    if !path.is_file() {
        return false;
    }
    let Some(ext) = path.extension().and_then(|e| e.to_str()) else {
        return false;
    };
    matches!(
        ext.to_lowercase().as_str(),
        "jpg" | "jpeg" | "png" | "webp" | "tif" | "tiff" | "gif" | "mp4" | "webm" | "mkv" | "mov"
    )
}

pub fn get_wallpaper() -> Option<String> {
    fs::read_to_string(wallpaper_path_path()).ok()
}

fn get_output_sizes() -> Vec<(u32, u32)> {
    let Ok(out) = Command::new("niri")
        .args(["msg", "-j", "outputs"])
        .stderr(Stdio::null())
        .output()
    else {
        return Vec::new();
    };
    let Ok(Value::Object(map)) = serde_json::from_slice::<Value>(&out.stdout) else {
        return Vec::new();
    };
    let mut sizes = Vec::new();
    for info in map.values() {
        if let Some(logical) = info.get("logical") {
            let w = logical.get("width").and_then(|v| v.as_u64()).unwrap_or(0) as u32;
            let h = logical.get("height").and_then(|v| v.as_u64()).unwrap_or(0) as u32;
            if w > 0 && h > 0 {
                sizes.push((w, h));
            }
        }
    }
    sizes
}

fn check_wall(wall: &Path, filter_size: (u32, u32), threshold: f64) -> bool {
    if let Ok((w, h)) = image::image_dimensions(wall) {
        return (w as f64) >= (filter_size.0 as f64) * threshold
            && (h as f64) >= (filter_size.1 as f64) * threshold;
    }
    false
}

fn collect_wallpapers(dir: &Path, no_filter: bool, threshold: f64) -> Vec<PathBuf> {
    let mut walls = Vec::new();
    fn walk(d: &Path, out: &mut Vec<PathBuf>) {
        if let Ok(entries) = fs::read_dir(d) {
            for e in entries.flatten() {
                let p = e.path();
                if p.is_dir() {
                    walk(&p, out);
                } else if is_valid_image(&p) {
                    out.push(p);
                }
            }
        }
    }
    walk(dir, &mut walls);
    if no_filter {
        return walls;
    }
    let sizes = get_output_sizes();
    if sizes.is_empty() {
        return walls;
    }
    let min_w = sizes.iter().map(|s| s.0).min().unwrap_or(1920);
    let min_h = sizes.iter().map(|s| s.1).min().unwrap_or(1080);
    walls
        .into_iter()
        .filter(|w| check_wall(w, (min_w, min_h), threshold))
        .collect()
}

fn get_thumb(wall: &Path, cache: &Path) -> PathBuf {
    let thumb = cache.join("thumbnail.jpg");
    if !thumb.exists() {
        if let Ok(img) = image::open(wall) {
            let t = img.thumbnail(128, 128).to_rgb8();
            if let Some(p) = thumb.parent() {
                let _ = fs::create_dir_all(p);
            }
            let _ = t.save_with_format(&thumb, image::ImageFormat::Jpeg);
        }
    }
    thumb
}

fn calc_variant(thumb_path: &Path) -> (&'static str, &'static str) {
    let Ok(img) = image::open(thumb_path) else {
        return ("tonalspot", "dark");
    };
    let rgb = img.to_rgb8();
    let n = (rgb.width() * rgb.height()) as f64;
    if n == 0.0 {
        return ("tonalspot", "dark");
    }
    let mut rg_vals = Vec::with_capacity(n as usize);
    let mut yb_vals = Vec::with_capacity(n as usize);
    for p in rgb.pixels() {
        let r = p[0] as f64;
        let g = p[1] as f64;
        let b = p[2] as f64;
        rg_vals.push((r - g).abs());
        yb_vals.push((0.5 * (r + g) - b).abs());
    }
    let mean = |v: &[f64]| v.iter().sum::<f64>() / v.len() as f64;
    let stddev = |v: &[f64], m: f64| {
        (v.iter().map(|x| (x - m) * (x - m)).sum::<f64>() / v.len() as f64).sqrt()
    };
    let m_rg = mean(&rg_vals);
    let m_yb = mean(&yb_vals);
    let s_rg = stddev(&rg_vals, m_rg);
    let s_yb = stddev(&yb_vals, m_yb);
    let colourfulness = (s_rg * s_rg + s_yb * s_yb).sqrt() + 0.3 * (m_rg * m_rg + m_yb * m_yb).sqrt();

    let variant = if colourfulness < 10.0 {
        "neutral"
    } else if colourfulness < 20.0 {
        "content"
    } else {
        "tonalspot"
    };

    let tiny = img.resize_exact(1, 1, FilterType::Lanczos3);
    let px = tiny.get_pixel(0, 0);
    let hct = Hct::new(Argb::new(255, px[0], px[1], px[2]));
    let mode = if hct.get_tone() > 60.0 { "light" } else { "dark" };
    (variant, mode)
}

fn get_smart_opts(wall: &Path, cache: &Path) -> SmartOpts {
    let opts_cache = cache.join("smart.json");
    if let Ok(s) = fs::read_to_string(&opts_cache) {
        if let Ok(o) = serde_json::from_str::<SmartOpts>(&s) {
            return o;
        }
    }
    let thumb = get_thumb(wall, cache);
    let (variant, mode) = calc_variant(&thumb);
    let opts = SmartOpts {
        mode: mode.into(),
        variant: variant.into(),
    };
    let _ = fs::create_dir_all(cache);
    if let Ok(json) = serde_json::to_string(&opts) {
        let _ = fs::write(&opts_cache, json);
    }
    opts
}

fn convert_gif(wall: &Path) -> PathBuf {
    let hash = compute_hash(wall).unwrap_or_else(|_| "gif".into());
    let output_path = wallpapers_cache_dir().join(hash).join("first_frame.png");
    if !output_path.exists() {
        if let Ok(img) = image::open(wall) {
            if let Some(p) = output_path.parent() {
                let _ = fs::create_dir_all(p);
            }
            let _ = img.to_rgb8().save_with_format(&output_path, image::ImageFormat::Png);
        }
    }
    output_path
}

fn convert_video(wall: &Path) -> PathBuf {
    let hash = compute_hash(wall).unwrap_or_else(|_| "video".into());
    let output_path = wallpapers_cache_dir().join(hash).join("first_frame.png");
    if !output_path.exists() {
        if let Some(p) = output_path.parent() {
            let _ = fs::create_dir_all(p);
        }
        let wall_str = wall.to_string_lossy();
        let out_str = output_path.to_string_lossy();
        // Try 1s into the video first to avoid black fade-in frames, then fall back to frame 0
        let ok = Command::new("ffmpeg")
            .args(["-y", "-loglevel", "error", "-ss", "00:00:01", "-i", &wall_str, "-frames:v", "1", &out_str])
            .status()
            .map(|s| s.success())
            .unwrap_or(false)
            && output_path.exists();
        if !ok {
            let _ = Command::new("ffmpeg")
                .args(["-y", "-loglevel", "error", "-i", &wall_str, "-frames:v", "1", &out_str])
                .status();
        }
    }
    output_path
}

fn set_wallpaper(wall_in: &Path, no_smart: bool) -> Result<(), String> {
    let wall = fs::canonicalize(wall_in).map_err(|_| format!("\"{}\" is not a valid image", wall_in.display()))?;
    if !is_valid_image(&wall) {
        return Err(format!("\"{}\" is not a valid image", wall.display()));
    }

    let mut wall_cache = wall.clone();
    let ext = wall.extension().and_then(|e| e.to_str()).map(|s| s.to_lowercase()).unwrap_or_default();
    if ext == "gif" {
        wall_cache = convert_gif(&wall);
    } else if matches!(ext.as_str(), "mp4" | "webm" | "mkv" | "mov") {
        wall_cache = convert_video(&wall);
    }

    let is_static = wall_cache
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| matches!(s.to_lowercase().as_str(), "jpg" | "jpeg" | "png" | "webp" | "tif" | "tiff"))
        .unwrap_or(false);
    if !is_static {
        for fa in [
            home_dir().join(".config/quickshell/niri-nilastia-shell/assets/wallpaper.webp"),
            PathBuf::from("/usr/share/backgrounds/default.png"),
            PathBuf::from("/usr/share/wallpapers/default.png"),
        ] {
            if fa.is_file() {
                wall_cache = fa;
                break;
            }
        }
    }

    let wpath = wallpaper_path_path();
    if let Some(p) = wpath.parent() {
        let _ = fs::create_dir_all(p);
    }
    let _ = fs::write(&wpath, wall.to_string_lossy().as_bytes());

    let wlink = wallpaper_link_path();
    if let Some(p) = wlink.parent() {
        let _ = fs::create_dir_all(p);
    }
    let _ = fs::remove_file(&wlink);
    let _ = symlink(&wall, &wlink);

    let hash = compute_hash(&wall_cache).unwrap_or_else(|_| "wall".into());
    let cache = wallpapers_cache_dir().join(hash);
    let thumb = get_thumb(&wall_cache, &cache);

    let wthumb = wallpaper_thumbnail_path();
    if let Some(p) = wthumb.parent() {
        let _ = fs::create_dir_all(p);
    }
    let _ = fs::remove_file(&wthumb);
    let _ = symlink(&thumb, &wthumb);

    let mut scheme = get_scheme();
    if scheme.name == "dynamic" && !no_smart {
        let opts = get_smart_opts(&wall_cache, &cache);
        let _ = scheme.set_mode(&opts.mode);
        let _ = scheme.set_variant(&opts.variant);
    }
    let _ = scheme.update_colours();
    apply_colours(&scheme.colours, &scheme.mode);

    let cfg = get_config();
    if let Some(hook) = cfg
        .get("wallpaper")
        .and_then(|w| w.get("postHook"))
        .and_then(|h| h.as_str())
    {
        let colours_json = serde_json::to_string(&scheme.colours).unwrap_or_default();
        let _ = Command::new("sh")
            .args(["-c", hook])
            .env("WALLPAPER_PATH", wall.to_string_lossy().as_ref())
            .env("SCHEME_NAME", &scheme.name)
            .env("SCHEME_FLAVOUR", &scheme.flavour)
            .env("SCHEME_MODE", &scheme.mode)
            .env("SCHEME_VARIANT", &scheme.variant)
            .env("SCHEME_COLOURS", colours_json)
            .env("THUMBNAIL_PATH", thumb.to_string_lossy().as_ref())
            .stderr(Stdio::null())
            .status();
    }

    Ok(())
}

pub fn run(
    print_arg: Option<String>,
    random_arg: Option<String>,
    file_arg: Option<String>,
    no_filter: bool,
    threshold: f64,
    no_smart: bool,
) {
    if let Some(p) = print_arg {
        let target = if p == "__CURRENT__" {
            match get_wallpaper() {
                Some(cur) => PathBuf::from(cur),
                None => {
                    eprintln!("No wallpaper set");
                    std::process::exit(1);
                }
            }
        } else {
            PathBuf::from(p)
        };
        let hash = compute_hash(&target).unwrap_or_default();
        let cache = wallpapers_cache_dir().join(hash);
        let mut wall_img = target.clone();
        if target.extension().and_then(|e| e.to_str()).map(|s| s.eq_ignore_ascii_case("gif")).unwrap_or(false) {
            wall_img = convert_gif(&target);
        }
        let mut sch = get_scheme();
        if !no_smart {
            let opts = get_smart_opts(&wall_img, &cache);
            sch = Scheme {
                name: "dynamic".into(),
                flavour: sch.flavour,
                mode: opts.mode,
                variant: opts.variant,
                colours: sch.colours,
                notify: false,
            };
        }
        let thumb = get_thumb(&wall_img, &cache);
        let cols = get_colours_for_image(Some(&thumb), &sch).unwrap_or_default();
        let out = json!({
            "name": "dynamic",
            "flavour": sch.flavour,
            "mode": sch.mode,
            "variant": sch.variant,
            "colours": cols,
        });
        println!("{out}");
    } else if let Some(f) = file_arg {
        if let Err(e) = set_wallpaper(Path::new(&f), no_smart) {
            eprintln!("{e}");
            std::process::exit(1);
        }
    } else if let Some(r) = random_arg {
        let dir = if r == "__DEFAULT__" {
            wallpapers_dir()
        } else {
            PathBuf::from(r)
        };
        let mut walls = collect_wallpapers(&dir, no_filter, threshold);
        if walls.is_empty() {
            eprintln!("No valid wallpapers found");
            std::process::exit(1);
        }
        if let Some(last) = get_wallpaper() {
            let last_p = PathBuf::from(last.trim());
            if walls.len() > 1 {
                walls.retain(|w| w != &last_p);
            }
        }
        let mut rng = rand::thread_rng();
        if let Some(chosen) = walls.choose(&mut rng) {
            if let Err(e) = set_wallpaper(chosen, no_smart) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
    } else {
        println!("{}", get_wallpaper().unwrap_or_else(|| "No wallpaper set".into()));
    }
}
