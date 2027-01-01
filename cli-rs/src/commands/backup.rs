use std::fs;
use std::io::{self, Write};
use std::process::Command;
use std::time::UNIX_EPOCH;

use chrono::Local;

use crate::io::{error, info, log, warn};
use crate::paths::{c_cache_dir, config_dir};

pub fn confirm(prompt: &str, default_yes: bool) -> bool {
    let suffix = if default_yes { "[Y/n]" } else { "[y/N]" };
    print!("{prompt} {suffix} ");
    let _ = io::stdout().flush();
    let mut buf = String::new();
    if io::stdin().read_line(&mut buf).is_err() {
        return default_yes;
    }
    let ans = buf.trim().to_lowercase();
    if ans.is_empty() {
        return default_yes;
    }
    ans == "y" || ans == "yes"
}

pub fn run(action: &str, name: Option<String>) {
    let backup_root = c_cache_dir().join("backups");
    let _ = fs::create_dir_all(&backup_root);

    match action {
        "create" => create_backup(&backup_root, name),
        "list" => list_backups(&backup_root),
        "restore" => {
            let Some(n) = name else {
                error("Please specify a backup name to restore using --name <backup_name>");
                std::process::exit(1);
            };
            restore_backup(&backup_root, &n);
        }
        _ => error("Invalid backup action. Choose from: create, list, restore"),
    }
}

pub fn create_backup(backup_root: &std::path::Path, custom_name: Option<String>) {
    let ts = Local::now().format("%Y%m%d_%H%M%S").to_string();
    let name = custom_name.unwrap_or_else(|| format!("backup_{ts}"));
    let archive = backup_root.join(format!("{name}.tar.gz"));
    log(&format!("Creating snapshot archive: {}...", archive.file_name().unwrap().to_string_lossy()));

    let cdir = config_dir();
    let mut args = vec!["-czf".to_string(), archive.to_string_lossy().into_owned(), "-C".into(), cdir.to_string_lossy().into_owned()];
    let mut found = false;
    for sub in ["niri", "quickshell", "nilastia"] {
        if cdir.join(sub).exists() {
            args.push(sub.to_string());
            found = true;
        }
    }
    if !found {
        error("No configuration directories found to back up!");
        std::process::exit(1);
    }

    let ok = Command::new("tar").args(&args).status().map(|s| s.success()).unwrap_or(false);
    if ok {
        info(&format!("Successfully created backup: {}", archive.file_name().unwrap().to_string_lossy()));
    } else {
        let _ = fs::remove_file(&archive);
        error("Failed to create backup archive.");
        std::process::exit(1);
    }
}

fn list_backups(backup_root: &std::path::Path) {
    let mut files: Vec<_> = fs::read_dir(backup_root)
        .ok()
        .into_iter()
        .flatten()
        .flatten()
        .filter(|e| e.path().extension().and_then(|x| x.to_str()) == Some("gz"))
        .collect();
    files.sort_by_key(|e| {
        e.metadata()
            .and_then(|m| m.modified())
            .unwrap_or(UNIX_EPOCH)
    });
    files.reverse();

    if files.is_empty() {
        info("No backups found.");
        return;
    }

    info("Available configuration backups:");
    println!("  {:<30} | {:<20} | {:<10}", "Backup Name", "Created At", "Size");
    println!("  {}", "-".repeat(70));
    for e in files {
        let p = e.path();
        let meta = e.metadata().ok();
        let size_mb = meta.as_ref().map(|m| m.len() as f64 / (1024.0 * 1024.0)).unwrap_or(0.0);
        let stem = p.file_stem().and_then(|s| s.to_str()).unwrap_or("");
        let stem = stem.strip_suffix(".tar").unwrap_or(stem);
        println!("  {:<30} | {:<20} | {:.2} MB", stem, "archive", size_mb);
    }
}

fn restore_backup(backup_root: &std::path::Path, name: &str) {
    let mut archive = backup_root.join(format!("{name}.tar.gz"));
    if !archive.exists() {
        let alt = backup_root.join(name);
        if alt.exists() {
            archive = alt;
        } else {
            error(&format!("Backup '{name}' not found under {}", backup_root.display()));
            std::process::exit(1);
        }
    }

    warn("Restoring this backup will overwrite your current Niri, Quickshell, and Nilastia configs!");
    if !confirm("Are you sure you want to proceed with restore?", false) {
        info("Restore cancelled.");
        return;
    }

    let cdir = config_dir();
    let _ = fs::create_dir_all(&cdir);
    let ok = Command::new("tar")
        .args([
            "-xzf",
            &archive.to_string_lossy(),
            "-C",
            &cdir.to_string_lossy(),
        ])
        .status()
        .map(|s| s.success())
        .unwrap_or(false);

    if ok {
        info("Restore completed successfully!");
        if confirm("Restart Quickshell service now to apply restored configurations?", true) {
            let _ = Command::new("systemctl")
                .args(["--user", "restart", "niri-nilastia-shell.service"])
                .status();
        }
    } else {
        error("Failed to restore backup.");
    }
}
