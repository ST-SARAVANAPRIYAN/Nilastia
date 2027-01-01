use std::fs::{self, File};
use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use chrono::Local;
use nix::sys::signal::{kill, Signal};
use nix::unistd::Pid;
use regex::Regex;
use serde_json::Value;

use crate::hypr;
use crate::io::{close_notification, notify, notify_args, which};
use crate::paths::{get_config, recording_notif_path, recording_path, recordings_dir};

const RECORDERS: &[&str] = &["wf-recorder", "gpu-screen-recorder"];

#[derive(Default)]
pub struct RecordArgs {
    pub start: bool,
    pub stop: bool,
    pub region: Option<String>,
    pub sound: bool,
    pub pause: bool,
    pub clipboard: bool,
    pub gpu: Option<String>,
    pub codec: Option<String>,
    pub backend: Option<String>,
    pub fps: Option<u32>,
    pub quality: Option<String>,
}

fn is_nvidia_available() -> bool {
    Path::new("/dev/nvidia0").exists()
        && (which("nvidia-smi").is_some()
            || Path::new("/usr/share/glvnd/egl_vendor.d/10_nvidia.json").exists())
}

fn get_running_recorder() -> Option<(&'static str, i32)> {
    for &rec in RECORDERS {
        if let Ok(out) = Command::new("pidof").arg(rec).output() {
            if out.status.success() {
                if let Some(pid_str) = String::from_utf8_lossy(&out.stdout).split_whitespace().next() {
                    if let Ok(pid) = pid_str.parse::<i32>() {
                        return Some((rec, pid));
                    }
                }
            }
        }
    }
    None
}

pub fn run(args: RecordArgs) {
    if args.stop {
        if get_running_recorder().is_some() {
            stop(&args);
        } else {
            let _ = Command::new("pkill")
                .args(["-INT", "-f", "^(wf-recorder|gpu-screen-recorder)"])
                .stdout(Stdio::null())
                .status();
        }
        return;
    }
    if args.start {
        if get_running_recorder().is_none() {
            start(&args);
        }
        return;
    }
    if args.pause {
        if let Some((rec_name, pid)) = get_running_recorder() {
            if rec_name == "wf-recorder" {
                if let Ok(out) = Command::new("ps")
                    .args(["-o", "state=", "-p", &pid.to_string()])
                    .output()
                {
                    let state = String::from_utf8_lossy(&out.stdout);
                    let sig = if state.trim().starts_with('T') {
                        Signal::SIGCONT
                    } else {
                        Signal::SIGSTOP
                    };
                    let _ = kill(Pid::from_raw(pid), sig);
                }
            } else {
                let _ = Command::new("pkill")
                    .args(["-USR2", "-f", rec_name])
                    .stdout(Stdio::null())
                    .status();
            }
        }
        return;
    }

    if get_running_recorder().is_some() {
        stop(&args);
    } else {
        start(&args);
    }
}

struct MonitorInfo {
    name: String,
    focused: bool,
    refresh_rate: f64,
}

fn get_monitors() -> Vec<MonitorInfo> {
    if std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_some() {
        if let Ok(Value::Array(arr)) = hypr::message_json("monitors") {
            let out: Vec<MonitorInfo> = arr
                .iter()
                .map(|m| MonitorInfo {
                    name: m.get("name").and_then(|v| v.as_str()).unwrap_or("eDP-1").to_string(),
                    focused: m.get("focused").and_then(|v| v.as_bool()).unwrap_or(false),
                    refresh_rate: m.get("refreshRate").and_then(|v| v.as_f64()).unwrap_or(60.0),
                })
                .collect();
            if !out.is_empty() {
                return out;
            }
        }
    }

    if let (Ok(outs), Ok(foc)) = (
        Command::new("niri").args(["msg", "-j", "outputs"]).output(),
        Command::new("niri").args(["msg", "-j", "focused-output"]).output(),
    ) {
        if let (Ok(Value::Object(map)), Ok(foc_val)) = (
            serde_json::from_slice::<Value>(&outs.stdout),
            serde_json::from_slice::<Value>(&foc.stdout),
        ) {
            let foc_name = foc_val.get("name").and_then(|v| v.as_str()).unwrap_or("");
            let mut list = Vec::new();
            for (k, v) in map {
                let idx = v.get("current_mode").and_then(|i| i.as_u64()).unwrap_or(0) as usize;
                let rr = v
                    .get("modes")
                    .and_then(|m| m.get(idx))
                    .and_then(|m| m.get("refresh_rate"))
                    .and_then(|r| r.as_f64())
                    .unwrap_or(60000.0)
                    / 1000.0;
                let mname = v.get("name").and_then(|n| n.as_str()).unwrap_or(&k).to_string();
                let focused = mname == foc_name;
                list.push(MonitorInfo {
                    name: mname,
                    focused,
                    refresh_rate: rr,
                });
            }
            if !list.is_empty() {
                return list;
            }
        }
    }

    vec![MonitorInfo {
        name: "eDP-1".into(),
        focused: true,
        refresh_rate: 60.0,
    }]
}

fn start(args: &RecordArgs) {
    let monitors = get_monitors();
    let focused_monitor = monitors.iter().find(|m| m.focused).or_else(|| monitors.first());

    let cfg = get_config();
    let record_cfg = cfg.get("record");

    let gpu_choice = args
        .gpu
        .as_deref()
        .or_else(|| record_cfg.and_then(|r| r.get("gpu")).and_then(|v| v.as_str()))
        .unwrap_or("auto");

    let backend_choice = args
        .backend
        .as_deref()
        .or_else(|| record_cfg.and_then(|r| r.get("backend")).and_then(|v| v.as_str()))
        .unwrap_or("auto");

    let has_nvidia = is_nvidia_available();
    let has_wf = which("wf-recorder").is_some();
    let has_gsr = which("gpu-screen-recorder").is_some();

    let backend = if backend_choice == "auto" {
        if gpu_choice == "nvidia" && has_wf {
            "wf-recorder"
        } else if has_gsr {
            "gpu-screen-recorder"
        } else if has_wf {
            "wf-recorder"
        } else {
            "gpu-screen-recorder"
        }
    } else {
        backend_choice
    };

    let use_nvidia =
        gpu_choice == "nvidia" || (gpu_choice == "auto" && backend == "wf-recorder" && has_nvidia);

    let target_fps: u32 = args
        .fps
        .or_else(|| {
            record_cfg
                .and_then(|r| r.get("fps"))
                .and_then(|v| v.as_u64())
                .map(|x| x as u32)
        })
        .unwrap_or_else(|| {
            focused_monitor
                .map(|m| m.refresh_rate.round() as u32)
                .unwrap_or(144)
        });

    let mut wf_geometry: Option<String> = None;
    let mut gsr_region: Option<String> = None;

    if let Some(ref reg) = args.region {
        let raw_region = if reg == "slurp" {
            match Command::new("slurp").args(["-f", "%wx%h+%x+%y"]).output() {
                Ok(o) if o.status.success() => String::from_utf8_lossy(&o.stdout).trim().to_string(),
                _ => return,
            }
        } else {
            reg.trim().to_string()
        };

        let re = Regex::new(r"(\d+)x(\d+)\+(-?\d+)\+(-?\d+)").unwrap();
        if let Some(c) = re.captures(&raw_region) {
            let (w, h, x, y) = (&c[1], &c[2], &c[3], &c[4]);
            wf_geometry = Some(format!("{x},{y} {w}x{h}"));
            gsr_region = Some(raw_region);
        } else {
            eprintln!("Invalid region: {raw_region}");
            return;
        }
    }

    let mut quality = args
        .quality
        .as_deref()
        .or_else(|| record_cfg.and_then(|r| r.get("quality")).and_then(|v| v.as_str()))
        .unwrap_or("high");
    if !matches!(quality, "medium" | "high" | "very_high" | "ultra") {
        quality = "high";
    }

    let codec = args
        .codec
        .as_deref()
        .or_else(|| record_cfg.and_then(|r| r.get("codec")).and_then(|v| v.as_str()));

    let rec_path = recording_path();
    let rec_str = rec_path.to_string_lossy().into_owned();

    let mut cmd_args: Vec<String> = Vec::new();
    let program = if backend == "wf-recorder" {
        cmd_args.push("-y".into());
        if let Some(g) = wf_geometry {
            cmd_args.extend(["-g".into(), g]);
        } else if let Some(m) = focused_monitor {
            cmd_args.extend(["-o".into(), m.name.clone()]);
        }
        cmd_args.extend(["-r".into(), target_fps.to_string()]);
        if args.sound {
            cmd_args.push("-a".into());
        }
        cmd_args.extend([
            "-x".into(),
            "yuv420p".into(),
            "-p".into(),
            "color_primaries=bt709".into(),
            "-p".into(),
            "color_trc=bt709".into(),
            "-p".into(),
            "colorspace=bt709".into(),
        ]);
        if use_nvidia {
            let nv_codec = match codec {
                Some("hevc") => "hevc_nvenc",
                Some("av1") => "av1_nvenc",
                _ => "h264_nvenc",
            };
            cmd_args.extend(["-c".into(), nv_codec.into()]);
            let (cq, b, mr, bs, pr) = match quality {
                "ultra" => ("14", "50M", "80M", "100M", "p6"),
                "very_high" => ("18", "35M", "50M", "60M", "p5"),
                "medium" => ("26", "12M", "20M", "25M", "p4"),
                _ => ("22", "20M", "35M", "40M", "p5"),
            };
            for kv in [
                format!("preset={pr}"),
                "tune=hq".into(),
                "rc=vbr".into(),
                format!("cq={cq}"),
                format!("b={b}"),
                format!("maxrate={mr}"),
                format!("bufsize={bs}"),
            ] {
                cmd_args.extend(["-p".into(), kv]);
            }
        } else {
            let va_codec = match codec {
                Some("hevc") => "hevc_vaapi",
                _ => "h264_vaapi",
            };
            cmd_args.extend([
                "-c".into(),
                va_codec.into(),
                "-d".into(),
                "/dev/dri/renderD128".into(),
            ]);
            let (qp, b) = match quality {
                "ultra" => ("14", "50M"),
                "very_high" => ("18", "35M"),
                "medium" => ("26", "12M"),
                _ => ("22", "20M"),
            };
            cmd_args.extend(["-p".into(), format!("qp={qp}"), "-p".into(), format!("b={b}")]);
        }
        if let Some(extra) = record_cfg
            .and_then(|r| r.get("extraArgs"))
            .and_then(|e| e.as_array())
        {
            for item in extra {
                if let Some(s) = item.as_str() {
                    cmd_args.push(s.to_string());
                }
            }
        }
        cmd_args.extend(["-f".into(), rec_str]);
        "wf-recorder"
    } else {
        cmd_args.push("-w".into());
        if let Some(r) = gsr_region {
            cmd_args.extend([r, "-f".into(), target_fps.to_string()]);
        } else {
            let mname = focused_monitor.map(|m| m.name.as_str()).unwrap_or("eDP-1");
            cmd_args.extend([mname.into(), "-f".into(), target_fps.to_string()]);
        }
        cmd_args.extend(["-c".into(), "mp4".into()]);
        if args.sound {
            cmd_args.extend(["-a".into(), "default_output".into()]);
        }
        if let Some(c) = codec {
            if c != "auto" {
                cmd_args.extend(["-k".into(), c.into()]);
            }
        }
        cmd_args.extend([
            "-q".into(),
            quality.into(),
            "-tune".into(),
            "quality".into(),
            "-fallback-cpu-encoding".into(),
            "yes".into(),
        ]);
        if let Some(extra) = record_cfg
            .and_then(|r| r.get("extraArgs"))
            .and_then(|e| e.as_array())
        {
            for item in extra {
                if let Some(s) = item.as_str() {
                    cmd_args.push(s.to_string());
                }
            }
        }
        cmd_args.extend(["-o".into(), rec_str]);
        "gpu-screen-recorder"
    };

    if let Some(p) = rec_path.parent() {
        let _ = fs::create_dir_all(p);
    }
    let log_path = rec_path.parent().unwrap().join("recorder.log");
    let log_file_out = File::create(&log_path).ok();
    let log_file_err = log_file_out.as_ref().and_then(|f| f.try_clone().ok());

    let mut command = Command::new(program);
    command.args(&cmd_args).stdin(Stdio::null());
    if let Some(f) = log_file_out {
        command.stdout(f);
    }
    if let Some(f) = log_file_err {
        command.stderr(f);
    }
    if use_nvidia {
        for var in [
            "__EGL_VENDOR_LIBRARY_FILENAMES",
            "VK_DRIVER_FILES",
            "LIBVA_DRIVER_NAME",
            "VDPAU_DRIVER",
            "NVIDIA_VISIBLE_DEVICES",
            "CUDA_VISIBLE_DEVICES",
            "CUDA_DISABLE_PERF_BOOST",
            "WLR_RENDER_DRM_DEVICE",
            "INIR_GPU_POLICY",
        ] {
            command.env_remove(var);
        }
        command.env("__NV_PRIME_RENDER_OFFLOAD", "1");
        command.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia");
        command.env("__VK_LAYER_NV_optimus", "NVIDIA_only");
    } else {
        command.env_remove("__NV_PRIME_RENDER_OFFLOAD");
        command.env_remove("__GLX_VENDOR_LIBRARY_NAME");
        command.env_remove("__VK_LAYER_NV_optimus");
    }

    if let Ok(mut child) = command.spawn() {
        let gpu_label = if use_nvidia { "NVIDIA NVENC" } else { "Intel VA-API" };
        let body = format!("Recording in {quality} quality ({gpu_label} via {backend})...");
        let notif = notify_args(&["-p", "Recording started", &body]);
        let _ = fs::write(recording_notif_path(), &notif);

        thread::sleep(Duration::from_millis(150));
        if let Ok(Some(status)) = child.try_wait() {
            close_notification(&notif);
            notify(
                "Recording failed",
                &format!(
                    "An error occurred attempting to start recorder ({program}, exit {:?})",
                    status.code()
                ),
                None,
            );
        }
    }
}

fn stop(args: &RecordArgs) {
    if let Some((rec_name, pid)) = get_running_recorder() {
        if kill(Pid::from_raw(pid), Signal::SIGINT).is_err() {
            let _ = Command::new("pkill")
                .args(["-INT", "-f", rec_name])
                .stdout(Stdio::null())
                .status();
        }
    }
    let _ = Command::new("pkill")
        .args(["-INT", "-f", "^(wf-recorder|gpu-screen-recorder)"])
        .stdout(Stdio::null())
        .status();

    let deadline = Instant::now() + Duration::from_secs(4);
    while get_running_recorder().is_some() && Instant::now() < deadline {
        thread::sleep(Duration::from_millis(50));
    }
    if get_running_recorder().is_some() {
        let _ = Command::new("pkill")
            .args(["-9", "-f", "^(wf-recorder|gpu-screen-recorder)"])
            .stdout(Stdio::null())
            .status();
    }

    let rec_dir = recordings_dir();
    let _ = fs::create_dir_all(&rec_dir);
    let ts = Local::now().format("%Y%m%d_%H-%M-%S").to_string();
    let new_path = rec_dir.join(format!("recording_{ts}.mp4"));
    let src = recording_path();
    if src.exists() {
        let _ = fs::rename(&src, &new_path).or_else(|_| {
            fs::copy(&src, &new_path)?;
            fs::remove_file(&src)
        });
    }

    if let Ok(nid) = fs::read_to_string(recording_notif_path()) {
        close_notification(nid.trim());
    }

    if args.clipboard {
        if let Ok(abs) = fs::canonicalize(&new_path) {
            let uri = format!("file://{}\n", abs.display());
            if let Ok(mut cp) = Command::new("wl-copy")
                .args(["--type", "text/uri-list"])
                .stdin(Stdio::piped())
                .spawn()
            {
                if let Some(mut stdin) = cp.stdin.take() {
                    let _ = stdin.write_all(uri.as_bytes());
                }
                let _ = cp.wait();
            }
        }
    }

    // Detached shell notification handler so stop() returns immediately
    let p_str = new_path.to_string_lossy().replace('\'', "'\"'\"'");
    let p_dir = new_path
        .parent()
        .unwrap_or_else(|| Path::new("/"))
        .to_string_lossy()
        .replace('\'', "'\"'\"'");
    let script = format!(
        "ACT=$(notify-send -a nilastia --action=watch=Watch --action=open=Open --action=delete=Delete 'Recording stopped' 'Recording saved in {p_str}' 2>/dev/null); \
         case \"$ACT\" in \
           watch) xdg-open '{p_str}' >/dev/null 2>&1 & ;; \
           open) dbus-send --session --dest=org.freedesktop.FileManager1 --type=method_call /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems 'array:string:file://{p_str}' 'string:' || xdg-open '{p_dir}' >/dev/null 2>&1 & ;; \
           delete) rm -f '{p_str}' ;; \
         esac"
    );
    let _ = Command::new("sh")
        .args(["-c", &script])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
}
