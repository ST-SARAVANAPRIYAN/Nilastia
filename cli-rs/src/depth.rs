use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

use flate2::read::GzDecoder;
use image::imageops::FilterType;
use image::{DynamicImage, GenericImageView, GrayImage, Luma, RgbaImage};
use ndarray::Array4;
use ort::session::Session;
use ort::value::{TensorElementType, TensorRef};
use serde::Serialize;
use tar::Archive;

use crate::paths;

const ORT_TARBALL_URL: &str =
    "https://github.com/microsoft/onnxruntime/releases/download/v1.22.0/onnxruntime-linux-x64-1.22.0.tgz";

#[derive(Clone, Copy)]
pub struct DepthModelSpec {
    pub id: &'static str,
    pub name: &'static str,
    pub description: &'static str,
    pub size_mb: f32,
    pub license: &'static str,
    pub url: &'static str,
    pub input_size: u32,
    pub mean: [f32; 3],
    pub std: [f32; 3],
    pub apply_sigmoid: bool,
}

pub const MODELS: &[DepthModelSpec] = &[
    DepthModelSpec {
        id: "rmbg-1.4-int8",
        name: "RMBG 1.4 (INT8)",
        description: "Compact general-purpose foreground cutout (objects, cars, people)",
        size_mb: 44.4,
        license: "BRIA-NC",
        url: "https://huggingface.co/briaai/RMBG-1.4/resolve/main/onnx/model_quantized.onnx",
        input_size: 1024,
        mean: [0.5, 0.5, 0.5],
        std: [1.0, 1.0, 1.0],
        apply_sigmoid: false,
    },
    DepthModelSpec {
        id: "birefnet-lite-fp16",
        name: "BiRefNet Lite (FP16)",
        description: "High-precision MIT-licensed segmentation for sharp subjects",
        size_mb: 98.5,
        license: "MIT",
        url: "https://huggingface.co/onnx-community/BiRefNet_lite-ONNX/resolve/main/onnx/model_fp16.onnx",
        input_size: 1024,
        mean: [0.485, 0.456, 0.406],
        std: [0.229, 0.224, 0.225],
        apply_sigmoid: true,
    },
    DepthModelSpec {
        id: "ben2-fp16",
        name: "BEN2 (FP16)",
        description: "Confidence-guided matting for wispy hair, fur, and portraits",
        size_mb: 235.0,
        license: "MIT",
        url: "https://huggingface.co/onnx-community/BEN2-ONNX/resolve/main/onnx/model_fp16.onnx",
        input_size: 1024,
        mean: [0.485, 0.456, 0.406],
        std: [0.229, 0.224, 0.225],
        apply_sigmoid: true,
    },
    DepthModelSpec {
        id: "silueta",
        name: "Silueta",
        description: "Fast, lightweight U2-Net derivative for low-RAM systems",
        size_mb: 44.2,
        license: "Apache-2.0",
        url: "https://github.com/danielgatis/rembg/releases/download/v0.0.0/silueta.onnx",
        input_size: 320,
        mean: [0.485, 0.456, 0.406],
        std: [0.229, 0.224, 0.225],
        apply_sigmoid: false,
    },
    DepthModelSpec {
        id: "u2netp",
        name: "U2-Net Lite",
        description: "Ultra-tiny fallback model for quick previews",
        size_mb: 4.7,
        license: "Apache-2.0",
        url: "https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx",
        input_size: 320,
        mean: [0.485, 0.456, 0.406],
        std: [0.229, 0.224, 0.225],
        apply_sigmoid: false,
    },
];

#[derive(Serialize)]
struct ModelStatusJson<'a> {
    id: &'a str,
    name: &'a str,
    description: &'a str,
    size_mb: f32,
    license: &'a str,
    downloaded: bool,
    disk_bytes: u64,
    path: String,
}

#[derive(Serialize)]
struct ModelsResponse<'a> {
    runtime_ready: bool,
    models_dir: String,
    models: Vec<ModelStatusJson<'a>>,
}

pub fn models_dir() -> PathBuf {
    paths::c_data_dir().join("models")
}

pub fn default_output_path() -> PathBuf {
    let dir = paths::c_state_dir().join("wallpaper");
    if let Ok(entries) = fs::read_dir(&dir) {
        for entry in entries.flatten() {
            let name = entry.file_name();
            let s = name.to_string_lossy();
            if s.starts_with("depth_foreground") && s.ends_with(".png") {
                let _ = fs::remove_file(entry.path());
            }
        }
    }
    let ts = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_millis())
        .unwrap_or(0);
    dir.join(format!("depth_foreground_{ts}.png"))
}

pub fn find_model(id: &str) -> Option<&'static DepthModelSpec> {
    MODELS.iter().find(|m| m.id == id)
}

pub fn model_path(id: &str) -> PathBuf {
    models_dir().join(format!("{id}.onnx"))
}

fn find_ort_dylib() -> Option<PathBuf> {
    let local = models_dir().join("libonnxruntime.so");
    if fs::metadata(&local).map(|m| m.len() > 1024).unwrap_or(false) {
        return Some(local);
    }
    for sys in [
        "/usr/lib/libonnxruntime.so",
        "/usr/local/lib/libonnxruntime.so",
        "/usr/lib64/libonnxruntime.so",
    ] {
        let p = Path::new(sys);
        if p.exists() {
            return Some(p.to_path_buf());
        }
    }
    None
}

fn download_to_file(url: &str, dest: &Path) -> Result<(), String> {
    if let Some(parent) = dest.parent() {
        fs::create_dir_all(parent).map_err(|e| format!("Failed to create dir: {e}"))?;
    }
    let tmp = dest.with_extension("tmp");
    let resp = ureq::get(url)
        .call()
        .map_err(|e| format!("Download failed ({url}): {e}"))?;
    let total_bytes: u64 = resp
        .header("Content-Length")
        .and_then(|v| v.parse::<u64>().ok())
        .unwrap_or(0);
    let mut reader = resp.into_reader();
    let mut out = File::create(&tmp).map_err(|e| format!("Failed to create file: {e}"))?;
    let mut buf = [0u8; 65536];
    let mut downloaded: u64 = 0;
    let mut last_pct: i32 = -1;
    loop {
        let n = reader
            .read(&mut buf)
            .map_err(|e| format!("Read error during download: {e}"))?;
        if n == 0 {
            break;
        }
        out.write_all(&buf[..n])
            .map_err(|e| format!("Write error during download: {e}"))?;
        downloaded += n as u64;
        if total_bytes > 0 {
            let pct = ((downloaded as f64 / total_bytes as f64) * 100.0).round() as i32;
            if pct != last_pct && (pct % 2 == 0 || pct == 100) {
                last_pct = pct;
                eprintln!(
                    "PROGRESS {} {:.1} {:.1}",
                    pct,
                    downloaded as f64 / 1_048_576.0,
                    total_bytes as f64 / 1_048_576.0
                );
            }
        }
    }
    out.flush().map_err(|e| format!("Flush error: {e}"))?;
    fs::rename(&tmp, dest).map_err(|e| format!("Rename error: {e}"))?;
    Ok(())
}

fn ensure_ort_dylib() -> Result<PathBuf, String> {
    if let Some(p) = find_ort_dylib() {
        return Ok(p);
    }
    let dir = models_dir();
    fs::create_dir_all(&dir).map_err(|e| format!("Failed to create models dir: {e}"))?;
    let tgz_path = dir.join("onnxruntime.tgz");
    eprintln!("STAGE Downloading ONNX Runtime (~15 MB)...");
    download_to_file(ORT_TARBALL_URL, &tgz_path)?;

    let tgz_file = File::open(&tgz_path).map_err(|e| format!("Failed to open tgz: {e}"))?;
    let gz = GzDecoder::new(tgz_file);
    let mut archive = Archive::new(gz);
    for entry_res in archive.entries().map_err(|e| format!("Archive error: {e}"))? {
        let mut entry = entry_res.map_err(|e| format!("Entry error: {e}"))?;
        if !entry.header().entry_type().is_file() {
            continue;
        }
        let name_opt = entry
            .path()
            .map_err(|e| format!("Path error: {e}"))?
            .file_name()
            .and_then(|n| n.to_str())
            .map(|s| s.to_string());
        if let Some(name) = name_opt {
            if name.starts_with("libonnxruntime.so") {
                let target = dir.join(&name);
                let mut out = File::create(&target)
                    .map_err(|e| format!("Failed to extract {name}: {e}"))?;
                std::io::copy(&mut entry, &mut out)
                    .map_err(|e| format!("Failed to write {name}: {e}"))?;
            }
        }
    }
    let _ = fs::remove_file(&tgz_path);

    let main_so = dir.join("libonnxruntime.so");
    if !fs::metadata(&main_so).map(|m| m.len() > 1024).unwrap_or(false) {
        let _ = fs::remove_file(&main_so);
        if let Ok(entries) = fs::read_dir(&dir) {
            for e in entries.flatten() {
                let fname = e.file_name();
                let s = fname.to_string_lossy();
                let is_real = fs::metadata(e.path()).map(|m| m.len() > 1024).unwrap_or(false);
                if s.starts_with("libonnxruntime.so.") && is_real {
                    let _ = std::os::unix::fs::symlink(e.path(), &main_so);
                    break;
                }
            }
        }
    }

    find_ort_dylib().ok_or_else(|| "Failed to locate libonnxruntime.so after extraction".to_string())
}

pub fn cmd_models(json_out: bool) -> i32 {
    let dir = models_dir();
    let runtime_ready = find_ort_dylib().is_some();
    if json_out {
        let models = MODELS
            .iter()
            .map(|m| {
                let p = model_path(m.id);
                let meta = fs::metadata(&p).ok();
                ModelStatusJson {
                    id: m.id,
                    name: m.name,
                    description: m.description,
                    size_mb: m.size_mb,
                    license: m.license,
                    downloaded: meta.is_some(),
                    disk_bytes: meta.map(|md| md.len()).unwrap_or(0),
                    path: p.to_string_lossy().into_owned(),
                }
            })
            .collect();
        let resp = ModelsResponse {
            runtime_ready,
            models_dir: dir.to_string_lossy().into_owned(),
            models,
        };
        println!(
            "{}",
            serde_json::to_string_pretty(&resp).unwrap_or_else(|_| "{}".to_string())
        );
    } else {
        println!(
            "ONNX Runtime: {}",
            if runtime_ready { "installed" } else { "not downloaded (auto-fetched on first use)" }
        );
        println!("Models dir: {}", dir.display());
        for m in MODELS {
            let p = model_path(m.id);
            let status = if p.exists() { "installed" } else { "available" };
            println!(
                "  {:<20} {:>6.1} MB  [{}]  {} ({})",
                m.id, m.size_mb, status, m.name, m.license
            );
        }
    }
    0
}

pub fn cmd_download(id: &str) -> i32 {
    let Some(spec) = find_model(id) else {
        eprintln!("Unknown depth model '{id}'. Run `nilastia depth models` to list options.");
        return 1;
    };
    if let Err(e) = ensure_ort_dylib() {
        eprintln!("Error preparing ONNX Runtime: {e}");
        return 1;
    }
    let dest = model_path(spec.id);
    if dest.exists() {
        println!("Model '{}' is already downloaded at {}", spec.id, dest.display());
        return 0;
    }
    eprintln!("STAGE Downloading {} (~{:.1} MB)...", spec.name, spec.size_mb);
    if let Err(e) = download_to_file(spec.url, &dest) {
        eprintln!("Error downloading {}: {e}", spec.id);
        return 1;
    }
    println!("{}", dest.display());
    0
}

pub fn cmd_delete(id: &str) -> i32 {
    let Some(spec) = find_model(id) else {
        eprintln!("Unknown depth model '{id}'.");
        return 1;
    };
    let dest = model_path(spec.id);
    if dest.exists() {
        if let Err(e) = fs::remove_file(&dest) {
            eprintln!("Failed to delete {}: {e}", dest.display());
            return 1;
        }
    }
    println!("Removed {}", spec.id);
    0
}

fn sigmoid(x: f32) -> f32 {
    1.0 / (1.0 + (-x).exp())
}

fn resolve_image_input(input_path: &Path) -> Result<(PathBuf, Option<PathBuf>), String> {
    let ext = input_path
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| s.to_lowercase())
        .unwrap_or_default();

    if matches!(ext.as_str(), "mp4" | "webm" | "mkv" | "mov") {
        eprintln!("STAGE Extracting frame from video wallpaper...");
        let tmp_frame = paths::c_state_dir()
            .join("wallpaper")
            .join("depth_video_frame.png");
        if let Some(p) = tmp_frame.parent() {
            let _ = fs::create_dir_all(p);
        }
        let in_str = input_path.to_string_lossy();
        let out_str = tmp_frame.to_string_lossy();
        let ok = std::process::Command::new("ffmpeg")
            .args([
                "-y",
                "-loglevel",
                "error",
                "-ss",
                "00:00:01",
                "-i",
                &in_str,
                "-frames:v",
                "1",
                &out_str,
            ])
            .status()
            .map(|s| s.success())
            .unwrap_or(false)
            && tmp_frame.exists();
        if !ok {
            let fallback_ok = std::process::Command::new("ffmpeg")
                .args(["-y", "-loglevel", "error", "-i", &in_str, "-frames:v", "1", &out_str])
                .status()
                .map(|s| s.success())
                .unwrap_or(false)
                && tmp_frame.exists();
            if !fallback_ok {
                return Err(format!(
                    "Failed to extract video frame with ffmpeg from {}",
                    input_path.display()
                ));
            }
        }
        return Ok((tmp_frame.clone(), Some(tmp_frame)));
    }
    Ok((input_path.to_path_buf(), None))
}

fn run_extraction(input_path: &Path, spec: &DepthModelSpec, output_path: &Path) -> Result<(), String> {
    let dylib = ensure_ort_dylib()?;
    let mpath = model_path(spec.id);
    if !mpath.exists() {
        eprintln!("STAGE Downloading {} (~{:.1} MB)...", spec.name, spec.size_mb);
        download_to_file(spec.url, &mpath)?;
    }

    let (resolved_input, temp_cleanup) = resolve_image_input(input_path)?;
    eprintln!("STAGE Running {} inference...", spec.name);

    let env = ort::init_from(&dylib)
        .map_err(|e| format!("Failed to load ONNX Runtime {}: {e}", dylib.display()))?
        .build()
        .map_err(|e| format!("Failed to build ORT environment: {e}"))?;

    let threads = std::thread::available_parallelism()
        .map(|n| n.get().min(8))
        .unwrap_or(4);

    let mut session = Session::builder(&env)
        .map_err(|e| format!("ORT session builder error: {e}"))?
        .with_intra_threads(threads)
        .map_err(|e| format!("ORT thread config error: {e}"))?
        .commit_from_file(&mpath)
        .map_err(|e| format!("Failed to load model {}: {e}", mpath.display()))?;

    let orig_img = image::open(&resolved_input)
        .map_err(|e| format!("Failed to open image {}: {e}", resolved_input.display()))?;
    if let Some(tmp) = temp_cleanup {
        let _ = fs::remove_file(tmp);
    }
    let (orig_w, orig_h) = orig_img.dimensions();

    let s = spec.input_size;
    let resized = orig_img.resize_exact(s, s, FilterType::Triangle).to_rgb8();

    let mut input_arr = Array4::<f32>::zeros((1, 3, s as usize, s as usize));
    for (x, y, px) in resized.enumerate_pixels() {
        for c in 0..3 {
            let v = (px[c] as f32) / 255.0;
            input_arr[[0, c, y as usize, x as usize]] = (v - spec.mean[c]) / spec.std[c];
        }
    }

    let input_is_f16 = session
        .inputs()
        .first()
        .and_then(|i| match i.dtype() {
            ort::value::ValueType::Tensor { ty, .. } => Some(*ty == TensorElementType::Float16),
            _ => None,
        })
        .unwrap_or(false);

    let mask_vec: Vec<f32> = if input_is_f16 {
        let f16_arr = input_arr.mapv(half::f16::from_f32);
        let tensor = TensorRef::from_array_view(&f16_arr)
            .map_err(|e| format!("Tensor view error: {e}"))?;
        let outputs = session
            .run(ort::inputs![tensor])
            .map_err(|e| format!("Inference failed: {e}"))?;
        let out_val = &outputs[0];
        let out_is_f16 = matches!(
            out_val.dtype(),
            ort::value::ValueType::Tensor { ty: TensorElementType::Float16, .. }
        );
        if out_is_f16 {
            let view = out_val
                .try_extract_array::<half::f16>()
                .map_err(|e| format!("Output extract error: {e}"))?;
            view.iter().map(|v| v.to_f32()).collect()
        } else {
            let view = out_val
                .try_extract_array::<f32>()
                .map_err(|e| format!("Output extract error: {e}"))?;
            view.iter().copied().collect()
        }
    } else {
        let tensor = TensorRef::from_array_view(&input_arr)
            .map_err(|e| format!("Tensor view error: {e}"))?;
        let outputs = session
            .run(ort::inputs![tensor])
            .map_err(|e| format!("Inference failed: {e}"))?;
        let out_val = &outputs[0];
        let out_is_f16 = matches!(
            out_val.dtype(),
            ort::value::ValueType::Tensor { ty: TensorElementType::Float16, .. }
        );
        if out_is_f16 {
            let view = out_val
                .try_extract_array::<half::f16>()
                .map_err(|e| format!("Output extract error: {e}"))?;
            view.iter().map(|v| v.to_f32()).collect()
        } else {
            let view = out_val
                .try_extract_array::<f32>()
                .map_err(|e| format!("Output extract error: {e}"))?;
            view.iter().copied().collect()
        }
    };

    let expected = (s * s) as usize;
    if mask_vec.len() < expected {
        return Err(format!(
            "Unexpected output size {} (expected >= {expected})",
            mask_vec.len()
        ));
    }
    let slice = &mask_vec[..expected];

    let mut min_v = f32::INFINITY;
    let mut max_v = f32::NEG_INFINITY;
    let mut probs = Vec::with_capacity(expected);
    for &raw in slice {
        let v = if spec.apply_sigmoid { sigmoid(raw) } else { raw };
        if v < min_v {
            min_v = v;
        }
        if v > max_v {
            max_v = v;
        }
        probs.push(v);
    }

    let range = (max_v - min_v).max(1e-6);
    let mut small_mask = GrayImage::new(s, s);
    for (idx, &v) in probs.iter().enumerate() {
        let norm = ((v - min_v) / range).clamp(0.0, 1.0);
        let alpha = (norm * 255.0).round() as u8;
        let x = (idx as u32) % s;
        let y = (idx as u32) / s;
        small_mask.put_pixel(x, y, Luma([alpha]));
    }

    let full_mask = DynamicImage::ImageLuma8(small_mask)
        .resize_exact(orig_w, orig_h, FilterType::Triangle)
        .to_luma8();

    let orig_rgba = orig_img.to_rgba8();
    let mut out_rgba = RgbaImage::new(orig_w, orig_h);
    for (x, y, px) in orig_rgba.enumerate_pixels() {
        let a = full_mask.get_pixel(x, y)[0];
        let mut p = *px;
        p[3] = ((p[3] as u16 * a as u16) / 255) as u8;
        out_rgba.put_pixel(x, y, p);
    }

    if let Some(parent) = output_path.parent() {
        fs::create_dir_all(parent).map_err(|e| format!("Failed to create output dir: {e}"))?;
    }
    out_rgba
        .save(output_path)
        .map_err(|e| format!("Failed to save foreground PNG: {e}"))?;

    Ok(())
}

pub fn cmd_extract(input: Option<String>, model_id: &str, output: Option<String>) -> i32 {
    let Some(spec) = find_model(model_id) else {
        eprintln!("Unknown depth model '{model_id}'.");
        return 1;
    };

    let input_path = match input {
        Some(p) => PathBuf::from(p),
        None => {
            let current = paths::c_state_dir().join("wallpaper").join("current");
            match fs::canonicalize(&current) {
                Ok(p) => p,
                Err(_) => {
                    eprintln!("No input image provided and no current wallpaper found.");
                    return 1;
                }
            }
        }
    };

    let out_path = output
        .map(PathBuf::from)
        .unwrap_or_else(default_output_path);

    match run_extraction(&input_path, spec, &out_path) {
        Ok(()) => {
            println!("{}", out_path.display());
            0
        }
        Err(e) => {
            eprintln!("Depth extraction failed: {e}");
            1
        }
    }
}
