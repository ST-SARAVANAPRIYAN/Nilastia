use std::env;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

use serde_json::Value;
use sha2::{Digest, Sha256};

pub fn home_dir() -> PathBuf {
    env::var_os("HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("/tmp"))
}

pub fn config_dir() -> PathBuf {
    env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join(".config"))
}

pub fn data_dir() -> PathBuf {
    env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join(".local/share"))
}

pub fn state_dir() -> PathBuf {
    env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join(".local/state"))
}

pub fn cache_dir() -> PathBuf {
    env::var_os("XDG_CACHE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join(".cache"))
}

pub fn pictures_dir() -> PathBuf {
    env::var_os("XDG_PICTURES_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join("Pictures"))
}

pub fn videos_dir() -> PathBuf {
    env::var_os("XDG_VIDEOS_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join("Videos"))
}

pub fn c_config_dir() -> PathBuf {
    config_dir().join("nilastia")
}

pub fn c_data_dir() -> PathBuf {
    data_dir().join("nilastia")
}

pub fn c_state_dir() -> PathBuf {
    state_dir().join("nilastia")
}

pub fn c_cache_dir() -> PathBuf {
    cache_dir().join("nilastia")
}

pub fn user_config_path() -> PathBuf {
    c_config_dir().join("cli.json")
}

pub fn find_repo_root() -> Option<PathBuf> {
    if let Some(p) = env::var_os("NILASTIA_DIR").map(PathBuf::from) {
        if p.join("cli/src/nilastia/data").is_dir() || p.join(".git").is_dir() {
            return Some(p);
        }
    }
    if let Ok(exe) = env::current_exe().and_then(fs::canonicalize) {
        let mut cur = exe.parent();
        while let Some(dir) = cur {
            if dir.join("cli/src/nilastia/data").is_dir() || dir.join("shell.qml").is_file() {
                return Some(dir.to_path_buf());
            }
            cur = dir.parent();
        }
    }
    let default_repo = data_dir().join("nilastia-repo");
    if default_repo.join(".git").is_dir() || default_repo.join("shell.qml").is_file() {
        return Some(default_repo);
    }
    None
}

pub fn cli_data_dir() -> PathBuf {
    if let Some(root) = find_repo_root() {
        let d = root.join("cli/src/nilastia/data");
        if d.is_dir() {
            return d;
        }
    }
    let installed = c_data_dir().join("data");
    if installed.is_dir() {
        return installed;
    }
    PathBuf::from("/usr/local/share/nilastia/data")
}

pub fn templates_dir() -> PathBuf {
    cli_data_dir().join("templates")
}

pub fn user_templates_dir() -> PathBuf {
    c_config_dir().join("templates")
}

pub fn theme_dir() -> PathBuf {
    c_state_dir().join("theme")
}

pub fn config_backup_dir() -> PathBuf {
    let cfg = config_dir();
    cfg.parent()
        .unwrap_or_else(|| Path::new("/"))
        .join(format!("{}.bak", cfg.file_name().unwrap_or_default().to_string_lossy()))
}

pub fn dots_dir() -> PathBuf {
    c_state_dir().join("dots")
}

pub fn dots_state_path() -> PathBuf {
    c_state_dir().join("dots-state.json")
}

pub fn scheme_path() -> PathBuf {
    c_state_dir().join("scheme.json")
}

pub fn scheme_data_dir() -> PathBuf {
    cli_data_dir().join("schemes")
}

pub fn user_scheme_dir() -> PathBuf {
    c_config_dir().join("schemes")
}

pub fn scheme_cache_dir() -> PathBuf {
    c_cache_dir().join("schemes")
}

pub fn wallpapers_dir() -> PathBuf {
    env::var_os("CAELESTIA_WALLPAPERS_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| pictures_dir().join("Wallpapers"))
}

pub fn wallpaper_path_path() -> PathBuf {
    c_state_dir().join("wallpaper/path.txt")
}

pub fn wallpaper_link_path() -> PathBuf {
    c_state_dir().join("wallpaper/current")
}

pub fn wallpaper_thumbnail_path() -> PathBuf {
    c_state_dir().join("wallpaper/thumbnail.jpg")
}

pub fn wallpapers_cache_dir() -> PathBuf {
    c_cache_dir().join("wallpapers")
}

pub fn screenshots_dir() -> PathBuf {
    env::var_os("CAELESTIA_SCREENSHOTS_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| pictures_dir().join("Screenshots"))
}

pub fn screenshots_cache_dir() -> PathBuf {
    c_cache_dir().join("screenshots")
}

pub fn recordings_dir() -> PathBuf {
    env::var_os("CAELESTIA_RECORDINGS_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| videos_dir().join("Recordings"))
}

pub fn recording_path() -> PathBuf {
    c_state_dir().join("record/recording.mp4")
}

pub fn recording_notif_path() -> PathBuf {
    c_state_dir().join("record/notifid.txt")
}

pub fn compute_hash(path: &Path) -> std::io::Result<String> {
    let bytes = fs::read(path)?;
    let mut hasher = Sha256::new();
    hasher.update(&bytes);
    Ok(hex::encode(hasher.finalize()))
}

pub fn atomic_write(path: &Path, content: &str) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    let tmp = path.with_extension(format!("tmp.{}", std::process::id()));
    {
        let mut f = fs::File::create(&tmp)?;
        f.write_all(content.as_bytes())?;
        f.sync_all()?;
    }
    fs::rename(&tmp, path)?;
    Ok(())
}

pub fn atomic_dump(path: &Path, content: &Value) -> std::io::Result<()> {
    let s = serde_json::to_string(content).unwrap_or_else(|_| "{}".to_string());
    atomic_write(path, &s)
}

pub fn get_config() -> Value {
    match fs::read_to_string(user_config_path()) {
        Ok(s) => serde_json::from_str(&s).unwrap_or_else(|_| {
            crate::io::warn("failed to parse config, invalid JSON");
            Value::Object(Default::default())
        }),
        Err(_) => Value::Object(Default::default()),
    }
}
