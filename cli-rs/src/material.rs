use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use material_colors::blend::cam16_ucs;
use material_colors::color::Argb;
use material_colors::dynamic_color::{DynamicScheme, MaterialDynamicColors};
use material_colors::hct::Hct;
use material_colors::quantize::{Quantizer, QuantizerCelebi};
use material_colors::scheme::variant::{
    SchemeContent, SchemeExpressive, SchemeFidelity, SchemeFruitSalad, SchemeMonochrome,
    SchemeNeutral, SchemeRainbow, SchemeTonalSpot, SchemeVibrant,
};
use material_colors::score::Score;

use crate::paths::{compute_hash, scheme_cache_dir, wallpaper_thumbnail_path};
use crate::scheme::Scheme;

fn argb_from_hex(hex: &str) -> Argb {
    let clean = hex.trim_start_matches('#');
    let v = u32::from_str_radix(clean, 16).unwrap_or(0);
    Argb::new(
        255,
        ((v >> 16) & 0xff) as u8,
        ((v >> 8) & 0xff) as u8,
        (v & 0xff) as u8,
    )
}

fn hex6(argb: Argb) -> String {
    format!("{:02x}{:02x}{:02x}", argb.red, argb.green, argb.blue)
}

fn hct_from_hex(hex: &str) -> Hct {
    Hct::new(argb_from_hex(hex))
}

fn sanitize_degrees(deg: f64) -> f64 {
    let mut d = deg % 360.0;
    if d < 0.0 {
        d += 360.0;
    }
    d
}

fn difference_degrees(a: f64, b: f64) -> f64 {
    180.0 - ((a - b).abs() - 180.0).abs()
}

fn rotation_direction(from: f64, to: f64) -> f64 {
    let inc = sanitize_degrees(to - from);
    if inc <= 180.0 { 1.0 } else { -1.0 }
}

fn lighten(c: Hct, amount: f64) -> Hct {
    let diff = (100.0 - c.get_tone()) * amount;
    Hct::from(c.get_hue(), (c.get_chroma() + diff / 5.0).max(0.0), (c.get_tone() + diff).clamp(0.0, 100.0))
}

fn darken(c: Hct, amount: f64) -> Hct {
    let diff = c.get_tone() * amount;
    Hct::from(c.get_hue(), (c.get_chroma() - diff / 5.0).max(0.0), (c.get_tone() - diff).clamp(0.0, 100.0))
}

fn grayscale(c: Hct, is_light: bool) -> Hct {
    let mut out = if is_light { darken(c, 0.35) } else { lighten(c, 0.65) };
    out.set_chroma(0.0);
    out
}

fn mix_hct(a: Hct, b: Hct, w: f64) -> Hct {
    let a_int: Argb = a.into();
    let b_int: Argb = b.into();
    Hct::new(cam16_ucs(a_int, b_int, w))
}

fn harmonize_hct(from: Hct, to: Hct, tone_boost: f64) -> Hct {
    let diff = difference_degrees(from.get_hue(), to.get_hue());
    let rot = (diff * 0.8).min(100.0);
    let hue = sanitize_degrees(from.get_hue() + rot * rotation_direction(from.get_hue(), to.get_hue()));
    Hct::from(
        hue,
        from.get_chroma(),
        (from.get_tone() * (1.0 + tone_boost)).clamp(0.0, 100.0),
    )
}

pub fn score_image(image_path: &Path) -> Result<Hct, String> {
    let img = image::open(image_path)
        .map_err(|e| format!("Failed to open image {}: {e}", image_path.display()))?;
    let resized = img.resize_exact(128, 128, image::imageops::FilterType::Triangle);
    let rgb = resized.to_rgb8();
    let pixels: Vec<Argb> = rgb
        .pixels()
        .map(|p| Argb::new(255, p[0], p[1], p[2]))
        .collect();
    let quant = QuantizerCelebi::quantize(&pixels, 128);
    let ranked = Score::score(&quant.color_to_count, None, None, None);
    let top = ranked.into_iter().next().unwrap_or(Argb::new(255, 0x76, 0x9c, 0xdf));
    Ok(Hct::new(top))
}

pub fn get_score_for_image(image_path: &Path, cache_base: &Path) -> Result<Hct, String> {
    let cache = cache_base.join("score.json");
    if let Ok(s) = fs::read_to_string(&cache) {
        if let Ok(raw) = s.trim().parse::<u32>() {
            let argb = Argb::new(
                ((raw >> 24) & 0xff) as u8,
                ((raw >> 16) & 0xff) as u8,
                ((raw >> 8) & 0xff) as u8,
                (raw & 0xff) as u8,
            );
            return Ok(Hct::new(argb));
        }
    }
    let hct = score_image(image_path)?;
    let argb: Argb = hct.into();
    let raw: u32 = ((argb.alpha as u32) << 24)
        | ((argb.red as u32) << 16)
        | ((argb.green as u32) << 8)
        | (argb.blue as u32);
    let _ = fs::create_dir_all(cache_base);
    let _ = fs::write(&cache, raw.to_string());
    Ok(hct)
}

fn build_dynamic_scheme(variant: &str, primary: Hct, is_dark: bool) -> DynamicScheme {
    match variant {
        "content" => SchemeContent::new(primary, is_dark, Some(0.0)).scheme,
        "expressive" => SchemeExpressive::new(primary, is_dark, Some(0.0)).scheme,
        "fidelity" => SchemeFidelity::new(primary, is_dark, Some(0.0)).scheme,
        "fruitsalad" => SchemeFruitSalad::new(primary, is_dark, Some(0.0)).scheme,
        "monochrome" => SchemeMonochrome::new(primary, is_dark, Some(0.0)).scheme,
        "neutral" => SchemeNeutral::new(primary, is_dark, Some(0.0)).scheme,
        "rainbow" => SchemeRainbow::new(primary, is_dark, Some(0.0)).scheme,
        "tonalspot" => SchemeTonalSpot::new(primary, is_dark, Some(0.0)).scheme,
        _ => SchemeVibrant::new(primary, is_dark, Some(0.0)).scheme,
    }
}

pub fn gen_scheme(scheme: &Scheme, primary: Hct) -> BTreeMap<String, String> {
    let is_light = scheme.mode == "light";
    let ds = build_dynamic_scheme(&scheme.variant, primary, !is_light);

    let mut hcts: BTreeMap<String, Hct> = BTreeMap::new();
    let entries: Vec<(&str, material_colors::dynamic_color::DynamicColor)> = vec![
        ("primary_paletteKeyColor", MaterialDynamicColors::primary_palette_key_color()),
        ("secondary_paletteKeyColor", MaterialDynamicColors::secondary_palette_key_color()),
        ("tertiary_paletteKeyColor", MaterialDynamicColors::tertiary_palette_key_color()),
        ("neutral_paletteKeyColor", MaterialDynamicColors::neutral_palette_key_color()),
        ("neutral_variant_paletteKeyColor", MaterialDynamicColors::neutral_variant_palette_key_color()),
        ("background", MaterialDynamicColors::background()),
        ("onBackground", MaterialDynamicColors::on_background()),
        ("surface", MaterialDynamicColors::surface()),
        ("surfaceDim", MaterialDynamicColors::surface_dim()),
        ("surfaceBright", MaterialDynamicColors::surface_bright()),
        ("surfaceContainerLowest", MaterialDynamicColors::surface_container_lowest()),
        ("surfaceContainerLow", MaterialDynamicColors::surface_container_low()),
        ("surfaceContainer", MaterialDynamicColors::surface_container()),
        ("surfaceContainerHigh", MaterialDynamicColors::surface_container_high()),
        ("surfaceContainerHighest", MaterialDynamicColors::surface_container_highest()),
        ("onSurface", MaterialDynamicColors::on_surface()),
        ("surfaceVariant", MaterialDynamicColors::surface_variant()),
        ("onSurfaceVariant", MaterialDynamicColors::on_surface_variant()),
        ("inverseSurface", MaterialDynamicColors::inverse_surface()),
        ("inverseOnSurface", MaterialDynamicColors::inverse_on_surface()),
        ("outline", MaterialDynamicColors::outline()),
        ("outlineVariant", MaterialDynamicColors::outline_variant()),
        ("shadow", MaterialDynamicColors::shadow()),
        ("scrim", MaterialDynamicColors::scrim()),
        ("surfaceTint", MaterialDynamicColors::surface_tint()),
        ("primary", MaterialDynamicColors::primary()),
        ("onPrimary", MaterialDynamicColors::on_primary()),
        ("primaryContainer", MaterialDynamicColors::primary_container()),
        ("onPrimaryContainer", MaterialDynamicColors::on_primary_container()),
        ("inversePrimary", MaterialDynamicColors::inverse_primary()),
        ("secondary", MaterialDynamicColors::secondary()),
        ("onSecondary", MaterialDynamicColors::on_secondary()),
        ("secondaryContainer", MaterialDynamicColors::secondary_container()),
        ("onSecondaryContainer", MaterialDynamicColors::on_secondary_container()),
        ("tertiary", MaterialDynamicColors::tertiary()),
        ("onTertiary", MaterialDynamicColors::on_tertiary()),
        ("tertiaryContainer", MaterialDynamicColors::tertiary_container()),
        ("onTertiaryContainer", MaterialDynamicColors::on_tertiary_container()),
        ("error", MaterialDynamicColors::error()),
        ("onError", MaterialDynamicColors::on_error()),
        ("errorContainer", MaterialDynamicColors::error_container()),
        ("onErrorContainer", MaterialDynamicColors::on_error_container()),
        ("primaryFixed", MaterialDynamicColors::primary_fixed()),
        ("primaryFixedDim", MaterialDynamicColors::primary_fixed_dim()),
        ("onPrimaryFixed", MaterialDynamicColors::on_primary_fixed()),
        ("onPrimaryFixedVariant", MaterialDynamicColors::on_primary_fixed_variant()),
        ("secondaryFixed", MaterialDynamicColors::secondary_fixed()),
        ("secondaryFixedDim", MaterialDynamicColors::secondary_fixed_dim()),
        ("onSecondaryFixed", MaterialDynamicColors::on_secondary_fixed()),
        ("onSecondaryFixedVariant", MaterialDynamicColors::on_secondary_fixed_variant()),
        ("tertiaryFixed", MaterialDynamicColors::tertiary_fixed()),
        ("tertiaryFixedDim", MaterialDynamicColors::tertiary_fixed_dim()),
        ("onTertiaryFixed", MaterialDynamicColors::on_tertiary_fixed()),
        ("onTertiaryFixedVariant", MaterialDynamicColors::on_tertiary_fixed_variant()),
    ];

    for (name, mut dc) in entries {
        hcts.insert(name.to_string(), dc.get_hct(&ds));
    }

    let key_primary = hcts["primary_paletteKeyColor"];
    let light_gruvbox = [
        "FDF9F3", "FF6188", "A9DC76", "FC9867", "FFD866", "F47FD4", "78DCE8", "333034",
        "121212", "FF6188", "A9DC76", "FC9867", "FFD866", "F47FD4", "78DCE8", "333034",
    ];
    let dark_gruvbox = [
        "282828", "CC241D", "98971A", "D79921", "458588", "B16286", "689D6A", "A89984",
        "928374", "FB4934", "B8BB26", "FABD2F", "83A598", "D3869B", "8EC07C", "EBDBB2",
    ];
    let gruv = if is_light { light_gruvbox } else { dark_gruvbox };
    for (i, hex) in gruv.iter().enumerate() {
        let hct = hct_from_hex(hex);
        let val = if scheme.variant == "monochrome" {
            grayscale(hct, is_light)
        } else {
            let boost = (if i < 8 { 0.35 } else { 0.2 }) * (if is_light { -1.0 } else { 1.0 });
            harmonize_hct(hct, key_primary, boost)
        };
        hcts.insert(format!("term{i}"), val);
    }

    let light_cat = [
        "dc8a78", "dd7878", "ea76cb", "8839ef", "d20f39", "e64553", "fe640b",
        "df8e1d", "40a02b", "179299", "04a5e5", "209fb5", "1e66f5", "7287fd",
    ];
    let dark_cat = [
        "f5e0dc", "f2cdcd", "f5c2e7", "cba6f7", "f38ba8", "eba0ac", "fab387",
        "f9e2af", "a6e3a1", "94e2d5", "89dceb", "74c7ec", "89b4fa", "b4befe",
    ];
    let cat_names = [
        "rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach",
        "yellow", "green", "teal", "sky", "sapphire", "blue", "lavender",
    ];
    let cat = if is_light { light_cat } else { dark_cat };
    for (i, hex) in cat.iter().enumerate() {
        let hct = hct_from_hex(hex);
        let val = if scheme.variant == "monochrome" {
            grayscale(hct, is_light)
        } else {
            harmonize_hct(hct, key_primary, if is_light { -0.2 } else { 0.05 })
        };
        hcts.insert(cat_names[i].to_string(), val);
    }

    let k_primary = hcts["primary"];
    let k_sel = hcts["onPrimaryFixedVariant"];
    for (kname, hex) in [
        ("klink", "2980b9"),
        ("kvisited", "9b59b6"),
        ("knegative", "da4453"),
        ("kneutral", "f67400"),
        ("kpositive", "27ae60"),
    ] {
        let base = hct_from_hex(hex);
        let mut kc = harmonize_hct(base, k_primary, 0.1);
        let mut ks = harmonize_hct(base, k_sel, 0.1);
        if scheme.variant == "monochrome" {
            kc = grayscale(kc, is_light);
            ks = grayscale(ks, is_light);
        }
        hcts.insert(kname.to_string(), kc);
        hcts.insert(format!("{kname}Selection"), ks);
    }

    if scheme.variant == "neutral" {
        for v in hcts.values_mut() {
            let c = (v.get_chroma() - 15.0).max(0.0);
            v.set_chroma(c);
        }
    }

    if scheme.flavour == "hard" {
        let surface_keys: Vec<String> = hcts
            .keys()
            .filter(|k| *k == "background" || k.starts_with("surface"))
            .cloned()
            .collect();
        for k in surface_keys {
            if let Some(c) = hcts.get(&k).copied() {
                hcts.insert(k, if is_light { lighten(c, 0.4) } else { darken(c, 0.8) });
            }
        }
        if let Some(t0) = hcts.get("term0").copied() {
            hcts.insert("term0".into(), if is_light { lighten(t0, 0.4) } else { darken(t0, 0.9) });
        }
    }

    let surface = hcts["surface"];
    let outline = hcts["outline"];
    hcts.insert("text".into(), hcts["onBackground"]);
    hcts.insert("subtext1".into(), hcts["onSurfaceVariant"]);
    hcts.insert("subtext0".into(), outline);
    hcts.insert("overlay2".into(), mix_hct(surface, outline, 0.86));
    hcts.insert("overlay1".into(), mix_hct(surface, outline, 0.71));
    hcts.insert("overlay0".into(), mix_hct(surface, outline, 0.57));
    hcts.insert("surface2".into(), mix_hct(surface, outline, 0.43));
    hcts.insert("surface1".into(), mix_hct(surface, outline, 0.29));
    hcts.insert("surface0".into(), mix_hct(surface, outline, 0.14));
    hcts.insert("base".into(), surface);
    hcts.insert("mantle".into(), darken(surface, 0.03));
    hcts.insert("crust".into(), darken(surface, 0.05));

    if scheme.flavour == "hard" {
        for k in ["base", "mantle", "crust"] {
            if let Some(c) = hcts.get(k).copied() {
                hcts.insert(k.into(), if is_light { lighten(c, 0.4) } else { darken(c, 0.9) });
            }
        }
        for i in 0..3 {
            for prefix in ["overlay", "surface"] {
                let k = format!("{prefix}{i}");
                if let Some(c) = hcts.get(&k).copied() {
                    hcts.insert(k, if is_light { lighten(c, 0.4) } else { darken(c, 0.8) });
                }
            }
        }
    }

    let mut out: BTreeMap<String, String> = hcts
        .into_iter()
        .map(|(k, v)| (k, hex6(v.into())))
        .collect();

    if is_light {
        out.insert("success".into(), "4F6354".into());
        out.insert("onSuccess".into(), "FFFFFF".into());
        out.insert("successContainer".into(), "D1E8D5".into());
        out.insert("onSuccessContainer".into(), "0C1F13".into());
    } else {
        out.insert("success".into(), "B5CCBA".into());
        out.insert("onSuccess".into(), "213528".into());
        out.insert("successContainer".into(), "374B3E".into());
        out.insert("onSuccessContainer".into(), "D1E9D6".into());
    }

    out
}

pub fn get_colours_for_image(
    image: Option<&Path>,
    scheme: &Scheme,
) -> Result<BTreeMap<String, String>, String> {
    let default_thumb = wallpaper_thumbnail_path();
    let img_path = image.unwrap_or(&default_thumb);
    if !img_path.exists() {
        return Err(format!("Image not found: {}", img_path.display()));
    }
    let hash = compute_hash(img_path).map_err(|e| e.to_string())?;
    let cache_base = scheme_cache_dir().join(hash);
    let cache_file = cache_base
        .join(&scheme.variant)
        .join(&scheme.flavour)
        .join(format!("{}.json", scheme.mode));

    if let Ok(s) = fs::read_to_string(&cache_file) {
        if let Ok(map) = serde_json::from_str::<BTreeMap<String, String>>(&s) {
            return Ok(map);
        }
    }

    let primary = get_score_for_image(img_path, &cache_base)?;
    let colours = gen_scheme(scheme, primary);
    if let Some(p) = cache_file.parent() {
        let _ = fs::create_dir_all(p);
    }
    if let Ok(json) = serde_json::to_string(&colours) {
        let _ = fs::write(&cache_file, json);
    }
    Ok(colours)
}
