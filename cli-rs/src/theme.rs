use std::collections::BTreeMap;
use std::env;
use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::os::unix::fs::OpenOptionsExt;
use std::path::Path;
use std::process::{Command, Stdio};

use regex::Regex;
use serde::Serialize;
use serde_json::{json, Value};

use crate::hypr::is_lua_config;
use crate::io::which;
use crate::paths::{
    atomic_write, c_state_dir, config_dir, data_dir, get_config, home_dir, templates_dir,
    theme_dir, user_config_path, user_templates_dir,
};
use crate::scheme::get_scheme;

#[derive(Serialize)]
struct IntegrationEntry {
    key: String,
    label: String,
    description: String,
    category: String,
    installed: bool,
    enabled: bool,
    status: String,
}

struct DynColour {
    hex: String,
    hexalpha: String,
    rgb: String,
    rgbalpha: String,
}

impl DynColour {
    fn from_hex(hex_in: &str) -> Self {
        let mut h = hex_in.trim_start_matches('#').to_string();
        while h.len() < 8 {
            h.push('f');
        }
        let r = u8::from_str_radix(&h[0..2], 16).unwrap_or(0);
        let g = u8::from_str_radix(&h[2..4], 16).unwrap_or(0);
        let b = u8::from_str_radix(&h[4..6], 16).unwrap_or(0);
        let a = u8::from_str_radix(&h[6..8], 16).unwrap_or(255);
        Self {
            hex: h[0..6].to_string(),
            hexalpha: h[0..8].to_string(),
            rgb: format!("rgb({r},{g},{b})"),
            rgbalpha: format!("rgba({r},{g},{b},{a})"),
        }
    }

    fn field(&self, name: &str) -> Option<&str> {
        match name {
            "hex" => Some(&self.hex),
            "hexalpha" => Some(&self.hexalpha),
            "rgb" => Some(&self.rgb),
            "rgbalpha" => Some(&self.rgbalpha),
            _ => None,
        }
    }
}

fn gen_replace(colours: &BTreeMap<String, String>, template_path: &Path, with_hash: bool) -> Option<String> {
    let mut out = fs::read_to_string(template_path).ok()?;
    for (name, c) in colours {
        let needle = format!("{{{{ ${name} }}}}");
        let rep = if with_hash {
            format!("#{c}")
        } else {
            c.clone()
        };
        out = out.replace(&needle, &rep);
    }
    Some(out)
}

fn gen_replace_dynamic(colours: &BTreeMap<String, String>, template_path: &Path, mode: &str) -> Option<String> {
    let content = fs::read_to_string(template_path).ok()?;
    let dyn_map: BTreeMap<String, DynColour> = colours
        .iter()
        .map(|(k, v)| (k.clone(), DynColour::from_hex(v)))
        .collect();
    let dot_re = Regex::new(r"\{\{((?:(?!\{\{|\}\}).)*)\}\}").unwrap();
    let filled = dot_re.replace_all(&content, |caps: &regex::Captures| {
        let raw = caps[1].trim();
        let parts: Vec<&str> = raw.split('.').collect();
        if parts.len() == 2 {
            if let Some(dc) = dyn_map.get(parts[0]) {
                if let Some(val) = dc.field(parts[1]) {
                    return val.to_string();
                }
            }
        }
        caps[0].to_string()
    });
    let mode_re = Regex::new(r"\{\{\s*mode\s*\}\}").unwrap();
    Some(mode_re.replace_all(&filled, mode).into_owned())
}

fn get_col<'a>(colours: &'a BTreeMap<String, String>, k: &str, d: &'a str) -> &'a str {
    colours.get(k).map(String::as_str).unwrap_or(d)
}

fn hex_to_ansi(c: &str, codes: &[u32]) -> String {
    if c.len() < 6 {
        return String::new();
    }
    let joined: Vec<String> = codes.iter().map(|n| n.to_string()).collect();
    format!(
        "\x1b]{};rgb:{}/{}/{}\x1b\\",
        joined.join(";"),
        &c[0..2],
        &c[2..4],
        &c[4..6]
    )
}

fn gen_sequences(colours: &BTreeMap<String, String>) -> String {
    let get = |k: &str| colours.get(k).map(String::as_str).unwrap_or("000000");
    let mut seq = String::new();
    seq.push_str(&hex_to_ansi(get("onSurface"), &[10]));
    seq.push_str(&hex_to_ansi(get("surface"), &[11]));
    seq.push_str(&hex_to_ansi(get("secondary"), &[12]));
    seq.push_str(&hex_to_ansi(get("secondary"), &[17]));
    for i in 0..16 {
        let key = format!("term{i}");
        seq.push_str(&hex_to_ansi(get(&key), &[4, i as u32]));
    }
    seq.push_str(&hex_to_ansi(get("primary"), &[4, 16]));
    seq.push_str(&hex_to_ansi(get("secondary"), &[4, 17]));
    seq.push_str(&hex_to_ansi(get("tertiary"), &[4, 18]));
    seq
}

fn apply_terms(sequences: &str) {
    let _ = atomic_write(&c_state_dir().join("sequences.txt"), sequences);
    if let Ok(entries) = fs::read_dir("/dev/pts") {
        for e in entries.flatten() {
            if let Some(name) = e.file_name().to_str() {
                if name.chars().all(|c| c.is_ascii_digit()) {
                    if let Ok(mut f) = OpenOptions::new()
                        .write(true)
                        .custom_flags(nix::fcntl::OFlag::O_NONBLOCK.bits() | nix::fcntl::OFlag::O_NOCTTY.bits())
                        .open(e.path())
                    {
                        let _ = f.write_all(sequences.as_bytes());
                    }
                }
            }
        }
    }
}

fn clear_terms_sequences() {
    // Prevent shell rc files (fish/bash) from replaying a stale palette after OSC is disabled
    let _ = fs::remove_file(c_state_dir().join("sequences.txt"));
}

fn apply_hypr(colours: &BTreeMap<String, String>) {
    if is_lua_config() {
        let mut s = String::from("return {\n");
        for (k, v) in colours {
            s.push_str(&format!("  {k} = \"{v}\",\n"));
        }
        s.push('}');
        let _ = atomic_write(&config_dir().join("hypr/scheme/current.lua"), &s);
    } else {
        let mut s = String::new();
        for (k, v) in colours {
            s.push_str(&format!("${k} = {v}\n"));
        }
        let _ = atomic_write(&config_dir().join("hypr/scheme/current.conf"), &s);
    }
}

fn apply_discord(colours: &BTreeMap<String, String>) {
    let tmp = env::temp_dir().join(format!("nilastia-sass-{}", std::process::id()));
    let _ = fs::create_dir_all(&tmp);
    let mut scss = String::new();
    for (k, v) in colours {
        scss.push_str(&format!("${k}: #{v};\n"));
    }
    let _ = fs::write(tmp.join("_colours.scss"), scss);
    if let Ok(out) = Command::new("sass")
        .arg("-I")
        .arg(&tmp)
        .arg(templates_dir().join("discord.scss"))
        .output()
    {
        if out.status.success() {
            let css = String::from_utf8_lossy(&out.stdout);
            for client in ["Equicord", "Vencord", "BetterDiscord", "equibop", "vesktop", "legcord"] {
                let _ = atomic_write(&config_dir().join(client).join("themes/caelestia.theme.css"), &css);
            }
        }
    }
    let _ = fs::remove_dir_all(&tmp);
}

fn apply_kitty(colours: &BTreeMap<String, String>) {
    let content = format!(
        "# Nilastia Kitty Theme\nbackground #{}\nforeground #{}\ncursor #{}\nselection_background #{}\nselection_foreground #{}\n\ncolor0 #{}\ncolor1 #{}\ncolor2 #{}\ncolor3 #{}\ncolor4 #{}\ncolor5 #{}\ncolor6 #{}\ncolor7 #{}\n\ncolor8 #{}\ncolor9 #{}\ncolor10 #{}\ncolor11 #{}\ncolor12 #{}\ncolor13 #{}\ncolor14 #{}\ncolor15 #{}\n",
        get_col(colours, "surface", "000000"),
        get_col(colours, "onSurface", "ffffff"),
        get_col(colours, "secondary", "ffffff"),
        get_col(colours, "secondary", "ffffff"),
        get_col(colours, "surface", "000000"),
        get_col(colours, "term0", "000000"),
        get_col(colours, "term1", "ff0000"),
        get_col(colours, "term2", "00ff00"),
        get_col(colours, "term3", "ffff00"),
        get_col(colours, "term4", "0000ff"),
        get_col(colours, "term5", "ff00ff"),
        get_col(colours, "term6", "00ffff"),
        get_col(colours, "term7", "ffffff"),
        get_col(colours, "term8", "555555"),
        get_col(colours, "term9", "ff5555"),
        get_col(colours, "term10", "55ff55"),
        get_col(colours, "term11", "ffff55"),
        get_col(colours, "term12", "5555ff"),
        get_col(colours, "term13", "ff55ff"),
        get_col(colours, "term14", "55ffff"),
        get_col(colours, "term15", "ffffff"),
    );
    let _ = atomic_write(&config_dir().join("kitty/theme.conf"), &content);
    let main_conf = config_dir().join("kitty/kitty.conf");
    if main_conf.exists() {
        if let Ok(cur) = fs::read_to_string(&main_conf) {
            if !Regex::new(r"(?m)^\s*include\s+theme\.conf").unwrap().is_match(&cur) {
                if let Ok(mut f) = OpenOptions::new().append(true).open(&main_conf) {
                    let _ = writeln!(f, "\ninclude theme.conf");
                }
            }
        }
    } else {
        let _ = atomic_write(&main_conf, "include theme.conf\n");
    }
    let _ = Command::new("killall").args(["-USR1", "kitty"]).stderr(Stdio::null()).status();
}

fn apply_alacritty(colours: &BTreeMap<String, String>) {
    let tpl = templates_dir().join("alacritty.toml");
    let content = gen_replace(colours, &tpl, true).unwrap_or_else(|| {
        format!(
            "[colors.primary]\nbackground = '#{}'\nforeground = '#{}'\n\n[colors.cursor]\ntext = '#{}'\ncursor = '#{}'\n\n[colors.normal]\nblack = '#{}'\nred = '#{}'\ngreen = '#{}'\nyellow = '#{}'\nblue = '#{}'\nmagenta = '#{}'\ncyan = '#{}'\nwhite = '#{}'\n\n[colors.bright]\nblack = '#{}'\nred = '#{}'\ngreen = '#{}'\nyellow = '#{}'\nblue = '#{}'\nmagenta = '#{}'\ncyan = '#{}'\nwhite = '#{}'\n",
            get_col(colours, "surface", "000000"),
            get_col(colours, "onSurface", "ffffff"),
            get_col(colours, "surface", "000000"),
            get_col(colours, "secondary", "ffffff"),
            get_col(colours, "term0", "000000"),
            get_col(colours, "term1", "ff0000"),
            get_col(colours, "term2", "00ff00"),
            get_col(colours, "term3", "ffff00"),
            get_col(colours, "term4", "0000ff"),
            get_col(colours, "term5", "ff00ff"),
            get_col(colours, "term6", "00ffff"),
            get_col(colours, "term7", "ffffff"),
            get_col(colours, "term8", "555555"),
            get_col(colours, "term9", "ff5555"),
            get_col(colours, "term10", "55ff55"),
            get_col(colours, "term11", "ffff55"),
            get_col(colours, "term12", "5555ff"),
            get_col(colours, "term13", "ff55ff"),
            get_col(colours, "term14", "55ffff"),
            get_col(colours, "term15", "ffffff"),
        )
    });
    let _ = atomic_write(&config_dir().join("alacritty/nilastia.toml"), &content);
}

fn apply_foot(colours: &BTreeMap<String, String>) {
    let content = format!(
        "[colors]\nbackground={}\nforeground={}\nregular0={}\nregular1={}\nregular2={}\nregular3={}\nregular4={}\nregular5={}\nregular6={}\nregular7={}\nbright0={}\nbright1={}\nbright2={}\nbright3={}\nbright4={}\nbright5={}\nbright6={}\nbright7={}\n",
        get_col(colours, "surface", "000000"),
        get_col(colours, "onSurface", "ffffff"),
        get_col(colours, "term0", "000000"),
        get_col(colours, "term1", "ff0000"),
        get_col(colours, "term2", "00ff00"),
        get_col(colours, "term3", "ffff00"),
        get_col(colours, "term4", "0000ff"),
        get_col(colours, "term5", "ff00ff"),
        get_col(colours, "term6", "00ffff"),
        get_col(colours, "term7", "ffffff"),
        get_col(colours, "term8", "555555"),
        get_col(colours, "term9", "ff5555"),
        get_col(colours, "term10", "55ff55"),
        get_col(colours, "term11", "ffff55"),
        get_col(colours, "term12", "5555ff"),
        get_col(colours, "term13", "ff55ff"),
        get_col(colours, "term14", "55ffff"),
        get_col(colours, "term15", "ffffff"),
    );
    let _ = atomic_write(&config_dir().join("foot/nilastia.ini"), &content);
}

fn apply_ghostty(colours: &BTreeMap<String, String>) {
    let mut s = format!(
        "background = #{}\nforeground = #{}\ncursor-color = #{}\nselection-background = #{}\nselection-foreground = #{}\n",
        get_col(colours, "surface", "000000"),
        get_col(colours, "onSurface", "ffffff"),
        get_col(colours, "secondary", "ffffff"),
        get_col(colours, "secondary", "ffffff"),
        get_col(colours, "surface", "000000"),
    );
    for i in 0..16 {
        let key = format!("term{i}");
        s.push_str(&format!("palette = {i}=#{}\n", get_col(colours, &key, "ffffff")));
    }
    let _ = atomic_write(&config_dir().join("ghostty/themes/nilastia"), &s);
}

fn apply_wezterm(colours: &BTreeMap<String, String>) {
    let content = format!(
        "[colors]\nbackground = \"#{}\"\nforeground = \"#{}\"\ncursor_bg = \"#{}\"\ncursor_fg = \"#{}\"\nansi = [\"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\"]\nbrights = [\"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\", \"#{}\"]\n",
        get_col(colours, "surface", "000000"),
        get_col(colours, "onSurface", "ffffff"),
        get_col(colours, "secondary", "ffffff"),
        get_col(colours, "surface", "000000"),
        get_col(colours, "term0", "000000"),
        get_col(colours, "term1", "ff0000"),
        get_col(colours, "term2", "00ff00"),
        get_col(colours, "term3", "ffff00"),
        get_col(colours, "term4", "0000ff"),
        get_col(colours, "term5", "ff00ff"),
        get_col(colours, "term6", "00ffff"),
        get_col(colours, "term7", "ffffff"),
        get_col(colours, "term8", "555555"),
        get_col(colours, "term9", "ff5555"),
        get_col(colours, "term10", "55ff55"),
        get_col(colours, "term11", "ffff55"),
        get_col(colours, "term12", "5555ff"),
        get_col(colours, "term13", "ff55ff"),
        get_col(colours, "term14", "55ffff"),
        get_col(colours, "term15", "ffffff"),
    );
    let _ = atomic_write(&config_dir().join("wezterm/colors/nilastia.toml"), &content);
}

fn apply_vscode_like(colours: &BTreeMap<String, String>, app: &str) {
    let settings_path = config_dir().join(app).join("User/settings.json");
    let Some(parent) = settings_path.parent() else { return };
    if !parent.is_dir() {
        return;
    }
    let mut data: Value = fs::read_to_string(&settings_path)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_else(|| json!({}));

    let get = |k: &str, d: &str| format!("#{}", colours.get(k).map(String::as_str).unwrap_or(d));
    let fg = get("onSurface", "e5e1e7");
    let primary = get("primary", "c2c1ff");
    let border = get("outlineVariant", "47464f");
    let sidebar = get("surfaceContainerLow", "1c1b1f");
    let editor = get("surface", "131317");

    if let Some(obj) = data.as_object_mut() {
        let custom = obj
            .entry("workbench.colorCustomizations")
            .or_insert_with(|| json!({}));
        if let Some(c) = custom.as_object_mut() {
            c.insert("editor.background".into(), json!(editor));
            c.insert("editor.foreground".into(), json!(fg));
            c.insert("activityBar.background".into(), json!(sidebar));
            c.insert("activityBar.foreground".into(), json!(primary));
            c.insert("activityBar.inactiveForeground".into(), json!(format!("{fg}80")));
            c.insert("sideBar.background".into(), json!(sidebar));
            c.insert("sideBar.foreground".into(), json!(fg));
            c.insert("sideBar.border".into(), json!(border));
            c.insert("editorGroupHeader.tabsBackground".into(), json!(sidebar));
            c.insert("tab.activeBackground".into(), json!(editor));
            c.insert("tab.activeForeground".into(), json!(primary));
            c.insert("tab.inactiveBackground".into(), json!(sidebar));
            c.insert("tab.inactiveForeground".into(), json!(format!("{fg}80")));
            c.insert("statusBar.background".into(), json!(sidebar));
            c.insert("statusBar.foreground".into(), json!(fg));
            c.insert("titleBar.activeBackground".into(), json!(sidebar));
            c.insert("titleBar.activeForeground".into(), json!(fg));
        }
    }
    if let Ok(out) = serde_json::to_string_pretty(&data) {
        let _ = fs::write(&settings_path, out);
    }
}

fn apply_chromium(colours: &BTreeMap<String, String>) {
    let home = home_dir();
    for dir in [
        home.join(".config/BraveSoftware/Brave-Browser"),
        home.join(".config/google-chrome"),
        home.join(".config/chromium"),
    ] {
        if let Ok(entries) = fs::read_dir(&dir) {
            for e in entries.flatten() {
                let pref = e.path().join("Preferences");
                if e.path().is_dir() && pref.exists() {
                    if let Ok(mut data) = fs::read_to_string(&pref)
                        .ok()
                        .and_then(|s| serde_json::from_str::<Value>(&s).ok())
                        .ok_or(())
                    {
                        if let Some(obj) = data.as_object_mut() {
                            let ext = obj.entry("extensions").or_insert_with(|| json!({}));
                            if let Some(ext_obj) = ext.as_object_mut() {
                                let th = ext_obj.entry("theme").or_insert_with(|| json!({}));
                                if let Some(th_obj) = th.as_object_mut() {
                                    th_obj.insert("use_system".into(), json!(true));
                                }
                            }
                        }
                        if let Ok(s) = serde_json::to_string(&data) {
                            let _ = atomic_write(&pref, &s);
                        }
                    }
                }
            }
        }
    }

    let surface = colours.get("surface").map(String::as_str).unwrap_or("131317");
    let policy_json = json!({
        "BrowserThemeColor": format!("#{surface}"),
        "BrowserColorScheme": "device"
    })
    .to_string();

    for (cmd, pdir) in [
        ("chromium", "/etc/chromium/policies/managed"),
        ("brave", "/etc/brave/policies/managed"),
        ("google-chrome-stable", "/etc/opt/chrome/policies/managed"),
    ] {
        if which(cmd).is_none() {
            continue;
        }
        let p = Path::new(pdir);
        if !p.is_dir() {
            let _ = Command::new("sudo")
                .args(["-n", "mkdir", "-p", pdir])
                .stderr(Stdio::null())
                .status();
        }
        if p.is_dir() {
            let dest = format!("{pdir}/caelestia.json");
            if let Ok(mut child) = Command::new("sudo")
                .args(["-n", "tee", &dest])
                .stdin(Stdio::piped())
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .spawn()
            {
                if let Some(mut stdin) = child.stdin.take() {
                    let _ = stdin.write_all(policy_json.as_bytes());
                }
                if child.wait().map(|s| s.success()).unwrap_or(false) {
                    let _ = Command::new(cmd)
                        .args(["--refresh-platform-policy", "--no-startup-window"])
                        .stdout(Stdio::null())
                        .stderr(Stdio::null())
                        .status();
                }
            }
        }
    }
}

fn is_installed(key: &str) -> bool {
    let cdir = config_dir();
    match key {
        "enableTerm" | "enableGtk" | "enableQt" => true,
        "enableAlacritty" => which("alacritty").is_some() || cdir.join("alacritty").is_dir(),
        "enableKitty" => which("kitty").is_some() || cdir.join("kitty").is_dir(),
        "enableFoot" => which("foot").is_some() || cdir.join("foot").is_dir(),
        "enableGhostty" => which("ghostty").is_some() || cdir.join("ghostty").is_dir(),
        "enableWezTerm" => which("wezterm").is_some() || cdir.join("wezterm").is_dir(),
        "enableNeovim" => which("nvim").is_some() || cdir.join("nvim").is_dir(),
        "enableVSCode" => cdir.join("Code").is_dir() || cdir.join("VSCodium").is_dir(),
        "enableCursor" => cdir.join("Cursor").is_dir(),
        "enableAntigravity" => cdir.join("Antigravity").is_dir() || cdir.join("Antigravity IDE").is_dir(),
        "enableZed" => which("zed").is_some() || which("zeditor").is_some() || cdir.join("zed").is_dir(),
        "enableChromium" => which("chromium").is_some() || which("brave").is_some() || which("google-chrome-stable").is_some(),
        "enableFirefox" => home_dir().join(".mozilla/firefox").is_dir(),
        "enableZen" => home_dir().join(".zen").is_dir(),
        "enableDiscord" => ["Equicord", "Vencord", "BetterDiscord", "equibop", "vesktop", "legcord"].iter().any(|c| cdir.join(c).is_dir()),
        "enableSpicetify" => which("spicetify").is_some() || cdir.join("spicetify").is_dir(),
        "enableCava" => which("cava").is_some() || cdir.join("cava").is_dir(),
        "enableBtop" => which("btop").is_some() || cdir.join("btop").is_dir(),
        "enableHtop" => which("htop").is_some() || cdir.join("htop").is_dir(),
        "enableNvtop" => which("nvtop").is_some() || cdir.join("nvtop").is_dir(),
        "enableFuzzel" => which("fuzzel").is_some() || cdir.join("fuzzel").is_dir(),
        "enableHypr" => env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_some() || cdir.join("hypr").is_dir(),
        _ => false,
    }
}

struct AppDef {
    key: &'static str,
    label: &'static str,
    description: &'static str,
    category: &'static str,
}

const APP_DEFS: &[AppDef] = &[
    AppDef { key: "enableTerm", label: "Active Shells (OSC)", description: "Theme running terminals via dynamic OSC escape sequences", category: "Terminals" },
    AppDef { key: "enableKitty", label: "Kitty", description: "Apply colors to Kitty theme.conf and reload live", category: "Terminals" },
    AppDef { key: "enableAlacritty", label: "Alacritty", description: "Write palette to Alacritty nilastia.toml", category: "Terminals" },
    AppDef { key: "enableFoot", label: "Foot", description: "Write palette to Foot nilastia.ini", category: "Terminals" },
    AppDef { key: "enableGhostty", label: "Ghostty", description: "Write palette to Ghostty nilastia theme", category: "Terminals" },
    AppDef { key: "enableWezTerm", label: "WezTerm", description: "Write palette to WezTerm colors/nilastia.toml", category: "Terminals" },
    AppDef { key: "enableVSCode", label: "VS Code / VSCodium", description: "Customize workbench & status bar colors", category: "IDEs & Editors" },
    AppDef { key: "enableCursor", label: "Cursor Editor", description: "Customize Cursor workbench & window colors", category: "IDEs & Editors" },
    AppDef { key: "enableAntigravity", label: "Antigravity IDE", description: "Theme Antigravity IDE workspace and windows", category: "IDEs & Editors" },
    AppDef { key: "enableNeovim", label: "Neovim (Lua)", description: "Write palette colors to nilastia_theme.lua", category: "IDEs & Editors" },
    AppDef { key: "enableZed", label: "Zed Editor", description: "Generate Zed theme JSON dynamically", category: "IDEs & Editors" },
    AppDef { key: "enableChromium", label: "Chromium (Brave, Chrome)", description: "Sync Chromium browser frame and theme policy", category: "Web Browsers" },
    AppDef { key: "enableFirefox", label: "Firefox", description: "Apply theme styles to Firefox profiles", category: "Web Browsers" },
    AppDef { key: "enableZen", label: "Zen Browser", description: "Apply theme styles to Zen Browser profiles", category: "Web Browsers" },
    AppDef { key: "enableGtk", label: "GTK Applications", description: "Align GTK 3/4 CSS and desktop color scheme", category: "System & Others" },
    AppDef { key: "enableQt", label: "Qt Applications", description: "Align QtEngine palette and icon theme", category: "System & Others" },
    AppDef { key: "enableDiscord", label: "Discord Clients", description: "Theme Vesktop / Equicord / Vencord / Legcord", category: "System & Others" },
    AppDef { key: "enableSpicetify", label: "Spotify (Spicetify)", description: "Apply color styles to Spicetify Spotify client", category: "System & Others" },
    AppDef { key: "enableFuzzel", label: "Fuzzel", description: "Apply palette to Fuzzel launcher/dmenu", category: "System & Others" },
    AppDef { key: "enableBtop", label: "btop", description: "Apply btop system monitor theme", category: "System & Others" },
    AppDef { key: "enableCava", label: "Cava", description: "Apply Cava audio visualizer gradient", category: "System & Others" },
];

fn build_status_value(cfg: &Value) -> Value {
    let mut root = serde_json::Map::new();
    let mut integrations = Vec::new();

    for def in APP_DEFS {
        let enabled = cfg.get(def.key).and_then(|v| v.as_bool()).unwrap_or(true);
        let installed = is_installed(def.key);
        let status = if !enabled {
            "Disabled"
        } else if installed {
            "Applied"
        } else {
            "Not Installed"
        };
        root.insert(def.key.into(), json!(status));
        integrations.push(IntegrationEntry {
            key: def.key.into(),
            label: def.label.into(),
            description: def.description.into(),
            category: def.category.into(),
            installed,
            enabled,
            status: status.into(),
        });
    }

    if let Some(custom_arr) = cfg.get("customApps").and_then(|v| v.as_array()) {
        for item in custom_arr {
            let Some(name) = item.get("name").and_then(|v| v.as_str()) else { continue };
            let key = item
                .get("key")
                .and_then(|v| v.as_str())
                .map(str::to_string)
                .unwrap_or_else(|| format!("custom_{}", name.to_lowercase().replace(' ', "_")));
            let enabled = cfg.get(&key).and_then(|v| v.as_bool()).unwrap_or(true);
            let bin_ok = item
                .get("binary")
                .and_then(|v| v.as_str())
                .map(|b| which(b).is_some())
                .unwrap_or(true);
            let status = if !enabled {
                "Disabled"
            } else if bin_ok {
                "Applied"
            } else {
                "Not Installed"
            };
            root.insert(key.clone(), json!(status));
            integrations.push(IntegrationEntry {
                key,
                label: name.into(),
                description: item
                    .get("description")
                    .and_then(|v| v.as_str())
                    .unwrap_or("Custom user template integration")
                    .into(),
                category: item
                    .get("category")
                    .and_then(|v| v.as_str())
                    .unwrap_or("Custom")
                    .into(),
                installed: bin_ok,
                enabled,
                status: status.into(),
            });
        }
    }

    root.insert("integrations".into(), json!(integrations));
    Value::Object(root)
}

pub fn refresh_status_cli() {
    let root_cfg = get_config();
    let cfg = root_cfg.get("theme").cloned().unwrap_or_else(|| json!({}));
    let val = build_status_value(&cfg);
    let json_str = serde_json::to_string_pretty(&val).unwrap_or_else(|_| "{}".into());
    let _ = atomic_write(&c_state_dir().join("theme_status.json"), &json_str);
    println!("{json_str}");
}

pub fn reapply_current() {
    let sch = get_scheme();
    apply_colours(&sch.colours, &sch.mode);
}

pub fn toggle_flag(key: &str, enabled: bool) {
    let path = user_config_path();
    let mut data: Value = fs::read_to_string(&path)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_else(|| json!({}));

    if let Some(obj) = data.as_object_mut() {
        let th = obj.entry("theme").or_insert_with(|| json!({}));
        if let Some(th_obj) = th.as_object_mut() {
            th_obj.insert(key.to_string(), json!(enabled));
        }
    }
    if let Ok(s) = serde_json::to_string_pretty(&data) {
        let _ = atomic_write(&path, &s);
    }
    reapply_current();
}

pub fn apply_colours(colours: &BTreeMap<String, String>, mode: &str) {
    let lock_path = c_state_dir().join("theme.lock");
    if let Some(p) = lock_path.parent() {
        let _ = fs::create_dir_all(p);
    }
    let Ok(lock_file) = File::create(&lock_path) else { return };
    use std::os::unix::io::AsRawFd;
    if nix::fcntl::flock(lock_file.as_raw_fd(), nix::fcntl::FlockArg::LockExclusiveNonblock).is_err() {
        return;
    }

    let root_cfg = get_config();
    let cfg = root_cfg.get("theme").cloned().unwrap_or_else(|| json!({}));
    let check = |k: &str| cfg.get(k).and_then(|v| v.as_bool()).unwrap_or(true);
    let status_val = build_status_value(&cfg);
    let is_applied = |k: &str| status_val.get(k).and_then(|v| v.as_str()) == Some("Applied");

    if is_applied("enableTerm") {
        apply_terms(&gen_sequences(colours));
    } else {
        clear_terms_sequences();
    }
    if is_applied("enableHypr") {
        apply_hypr(colours);
    }
    if is_applied("enableDiscord") {
        apply_discord(colours);
    }
    if is_applied("enableSpicetify") {
        if let Some(t) = gen_replace(colours, &templates_dir().join(format!("spicetify-{mode}.ini")), false) {
            let _ = atomic_write(&config_dir().join("spicetify/Themes/caelestia/color.ini"), &t);
        }
    }
    if check("enablePandora") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("pandora.json"), true) {
            let _ = atomic_write(
                &data_dir().join("PandoraLauncher/themes/caelestia.json"),
                &t.replace("{{ $mode }}", mode),
            );
        }
    }
    if is_applied("enableFuzzel") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("fuzzel.ini"), false) {
            let _ = atomic_write(&config_dir().join("fuzzel/fuzzel.ini"), &t);
        }
    }
    if is_applied("enableBtop") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("btop.theme"), true) {
            let _ = atomic_write(&config_dir().join("btop/themes/caelestia.theme"), &t);
            let _ = Command::new("killall").args(["-USR2", "btop"]).stderr(Stdio::null()).status();
        }
    }
    if is_applied("enableNvtop") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("nvtop.colors"), true) {
            let _ = atomic_write(&config_dir().join("nvtop/nvtop.colors"), &t);
        }
    }
    if is_applied("enableGtk") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("gtk.css"), true) {
            for v in ["gtk-3.0", "gtk-4.0"] {
                let _ = atomic_write(&config_dir().join(v).join("gtk.css"), &t);
            }
        }
        if let Some(t) = gen_replace(colours, &templates_dir().join("thunar.css"), true) {
            for v in ["gtk-3.0", "gtk-4.0"] {
                let _ = atomic_write(&config_dir().join(v).join("thunar.css"), &t);
            }
        }
        let _ = Command::new("dconf").args(["write", "/org/gnome/desktop/interface/gtk-theme", "'adw-gtk3-dark'"]).status();
        let _ = Command::new("dconf").args(["write", "/org/gnome/desktop/interface/color-scheme", &format!("'prefer-{mode}'") ]).status();
        let mode_cap = if mode == "light" { "Light" } else { "Dark" };
        let icon = cfg
            .get(&format!("iconTheme{mode_cap}"))
            .or_else(|| cfg.get("iconTheme"))
            .and_then(|v| v.as_str())
            .map(str::to_string)
            .unwrap_or_else(|| format!("Papirus-{mode_cap}"));
        let _ = Command::new("dconf").args(["write", "/org/gnome/desktop/interface/icon-theme", &format!("'{icon}'") ]).status();
    }
    if is_applied("enableQt") {
        if let Some(t) = gen_replace(colours, &templates_dir().join(format!("qt{mode}.colors")), true) {
            let _ = atomic_write(&config_dir().join("qtengine/caelestia.colors"), &t);
        }
        if let Ok(mut qcfg) = fs::read_to_string(templates_dir().join("qtengine.json")) {
            let mode_cap = if mode == "light" { "Light" } else { "Dark" };
            qcfg = qcfg.replace("{{ $mode }}", mode_cap);
            let _ = atomic_write(&config_dir().join("qtengine/config.json"), &qcfg);
        }
    }
    if is_applied("enableChromium") {
        apply_chromium(colours);
    }
    if is_applied("enableZed") {
        let zp = config_dir().join("zed/themes/caelestia.json");
        if zp.is_symlink() {
            let _ = fs::remove_file(&zp);
        }
        if let Some(c) = gen_replace_dynamic(colours, &templates_dir().join("zed.json"), mode) {
            let _ = atomic_write(&zp, &c);
        }
    }
    if is_applied("enableAlacritty") {
        apply_alacritty(colours);
    }
    if is_applied("enableKitty") {
        apply_kitty(colours);
    }
    if is_applied("enableFoot") {
        apply_foot(colours);
    }
    if is_applied("enableGhostty") {
        apply_ghostty(colours);
    }
    if is_applied("enableWezTerm") {
        apply_wezterm(colours);
    }
    if is_applied("enableNeovim") {
        let mut s = String::from("-- Nilastia Neovim Palette\nreturn {\n");
        let clean_re = Regex::new(r"[^a-zA-Z0-9_]").unwrap();
        for (k, v) in colours {
            let ck = clean_re.replace_all(k, "_");
            s.push_str(&format!("  {ck} = \"#{v}\",\n"));
        }
        s.push_str("}\n");
        let _ = atomic_write(&config_dir().join("nvim/lua/nilastia_theme.lua"), &s);
    }
    if is_applied("enableVSCode") {
        apply_vscode_like(colours, "Code");
        if config_dir().join("VSCodium").is_dir() {
            apply_vscode_like(colours, "VSCodium");
        }
    }
    if is_applied("enableCursor") {
        apply_vscode_like(colours, "Cursor");
    }
    if is_applied("enableAntigravity") {
        apply_vscode_like(colours, "Antigravity");
        apply_vscode_like(colours, "Antigravity IDE");
    }
    if is_applied("enableCava") {
        if let Some(t) = gen_replace(colours, &templates_dir().join("cava.conf"), true) {
            let _ = atomic_write(&config_dir().join("cava/config"), &t);
            let _ = Command::new("killall").args(["-USR2", "cava"]).stderr(Stdio::null()).status();
        }
    }
    if user_templates_dir().is_dir() {
        if let Ok(entries) = fs::read_dir(user_templates_dir()) {
            for e in entries.flatten() {
                if e.path().is_file() {
                    if let Some(c) = gen_replace_dynamic(colours, &e.path(), mode) {
                        let _ = atomic_write(&theme_dir().join(e.file_name()), &c);
                    }
                }
            }
        }
    }

    if let Some(custom_arr) = cfg.get("customApps").and_then(|v| v.as_array()) {
        for item in custom_arr {
            let Some(name) = item.get("name").and_then(|v| v.as_str()) else { continue };
            let key = item
                .get("key")
                .and_then(|v| v.as_str())
                .map(str::to_string)
                .unwrap_or_else(|| format!("custom_{}", name.to_lowercase().replace(' ', "_")));
            if !is_applied(&key) {
                continue;
            }
            if let (Some(tpl), Some(target)) = (
                item.get("template").and_then(|v| v.as_str()),
                item.get("target").and_then(|v| v.as_str()),
            ) {
                let tpl_path = Path::new(tpl);
                let target_expanded = target.replace("~", &home_dir().to_string_lossy());
                if let Some(rendered) = gen_replace_dynamic(colours, tpl_path, mode) {
                    let _ = atomic_write(Path::new(&target_expanded), &rendered);
                    if let Some(rcmd) = item.get("reloadCmd").and_then(|v| v.as_str()) {
                        let _ = Command::new("sh").args(["-c", rcmd]).stderr(Stdio::null()).status();
                    }
                }
            }
        }
    }

    if let Ok(json_str) = serde_json::to_string_pretty(&status_val) {
        let _ = atomic_write(&c_state_dir().join("theme_status.json"), &json_str);
    }

    if let Some(hook) = cfg.get("postHook").and_then(|v| v.as_str()) {
        let sch = get_scheme();
        let colours_json = serde_json::to_string(&sch.colours).unwrap_or_default();
        let _ = Command::new("sh")
            .args(["-c", hook])
            .env("SCHEME_NAME", &sch.name)
            .env("SCHEME_FLAVOUR", &sch.flavour)
            .env("SCHEME_MODE", &sch.mode)
            .env("SCHEME_VARIANT", &sch.variant)
            .env("SCHEME_COLOURS", colours_json)
            .stderr(Stdio::null())
            .status();
    }

    drop(lock_file);
    let _ = fs::remove_file(&lock_path);
}
