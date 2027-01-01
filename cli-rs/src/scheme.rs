use std::collections::{BTreeMap, BTreeSet};
use std::fmt;
use std::fs;
use std::path::PathBuf;

use rand::seq::SliceRandom;
use serde::{Deserialize, Serialize};

use crate::io::notify_args;
use crate::material::get_colours_for_image;
use crate::paths::{atomic_write, scheme_data_dir, scheme_path, user_scheme_dir};

pub const SCHEME_VARIANTS: &[&str] = &[
    "tonalspot",
    "vibrant",
    "expressive",
    "fidelity",
    "fruitsalad",
    "monochrome",
    "neutral",
    "rainbow",
    "content",
];

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Scheme {
    pub name: String,
    pub flavour: String,
    pub mode: String,
    pub variant: String,
    pub colours: BTreeMap<String, String>,
    #[serde(skip)]
    pub notify: bool,
}

impl Scheme {
    pub fn default_scheme() -> Self {
        let mut s = Self {
            name: "catppuccin".into(),
            flavour: "mocha".into(),
            mode: "dark".into(),
            variant: "tonalspot".into(),
            colours: BTreeMap::new(),
            notify: false,
        };
        if let Ok(c) = read_colours_from_file(&s.get_colours_path()) {
            s.colours = c;
        }
        s
    }

    pub fn get_colours_path(&self) -> PathBuf {
        let user_path = user_scheme_dir()
            .join(&self.name)
            .join(&self.flavour)
            .join(format!("{}.txt", self.mode));
        if user_path.exists() {
            user_path
        } else {
            scheme_data_dir()
                .join(&self.name)
                .join(&self.flavour)
                .join(format!("{}.txt", self.mode))
        }
    }

    pub fn save(&self) {
        if let Ok(json) = serde_json::to_string(self) {
            let _ = atomic_write(&scheme_path(), &json);
        }
    }

    pub fn set_name(&mut self, name: &str) -> Result<(), String> {
        if name == self.name {
            return Ok(());
        }
        let valid = get_scheme_names();
        if !valid.iter().any(|x| x == name) {
            if self.notify {
                notify_args(&[
                    "-u",
                    "critical",
                    "Unable to set scheme",
                    &format!("\"{name}\" is not a valid scheme.\nValid schemes are: {valid:?}"),
                ]);
            }
            return Err(format!("Invalid scheme name: {name}"));
        }
        self.name = name.to_string();
        self.check_flavour();
        self.check_mode();
        self.update_colours()?;
        Ok(())
    }

    pub fn set_flavour(&mut self, flavour: &str) -> Result<(), String> {
        if flavour == self.flavour {
            return Ok(());
        }
        let valid = get_scheme_flavours(Some(&self.name));
        if !valid.iter().any(|x| x == flavour) {
            if self.notify {
                notify_args(&[
                    "-u",
                    "critical",
                    "Unable to set scheme flavour",
                    &format!("\"{flavour}\" is not a valid flavour of scheme \"{}\".", self.name),
                ]);
            }
            return Err(format!("Invalid scheme flavour: {flavour}"));
        }
        self.flavour = flavour.to_string();
        self.check_mode();
        self.update_colours()?;
        Ok(())
    }

    pub fn set_mode(&mut self, mode: &str) -> Result<(), String> {
        if mode == self.mode {
            return Ok(());
        }
        let valid = get_scheme_modes(Some(&self.name), Some(&self.flavour));
        if !valid.iter().any(|x| x == mode) {
            if self.notify {
                notify_args(&[
                    "-u",
                    "critical",
                    "Unable to set scheme mode",
                    &format!("Scheme \"{} {}\" does not have a {mode} mode.", self.name, self.flavour),
                ]);
            }
            return Err(format!("Invalid scheme mode: {mode}"));
        }
        self.mode = mode.to_string();
        self.update_colours()?;
        Ok(())
    }

    pub fn set_variant(&mut self, variant: &str) -> Result<(), String> {
        if variant == self.variant {
            return Ok(());
        }
        self.variant = variant.to_string();
        self.update_colours()?;
        Ok(())
    }

    pub fn set_random(&mut self) -> Result<(), String> {
        let mut rng = rand::thread_rng();
        let names = get_scheme_names();
        if let Some(n) = names.choose(&mut rng) {
            self.name = n.clone();
        }
        let flavours = get_scheme_flavours(Some(&self.name));
        if let Some(f) = flavours.choose(&mut rng) {
            self.flavour = f.clone();
        }
        let modes = get_scheme_modes(Some(&self.name), Some(&self.flavour));
        if let Some(m) = modes.choose(&mut rng) {
            self.mode = m.clone();
        }
        self.update_colours()
    }

    pub fn check_flavour(&mut self) {
        let flavours = get_scheme_flavours(Some(&self.name));
        if !flavours.iter().any(|x| x == &self.flavour) {
            if let Some(first) = flavours.first() {
                self.flavour = first.clone();
            }
        }
    }

    pub fn check_mode(&mut self) {
        let modes = get_scheme_modes(Some(&self.name), Some(&self.flavour));
        if !modes.iter().any(|x| x == &self.mode) {
            if let Some(first) = modes.first() {
                self.mode = first.clone();
            }
        }
    }

    pub fn update_colours_no_save(&mut self) -> Result<(), String> {
        if self.name == "dynamic" {
            match get_colours_for_image(None, self) {
                Ok(c) => {
                    self.colours = c;
                    Ok(())
                }
                Err(e) => {
                    if self.notify {
                        notify_args(&[
                            "-u",
                            "critical",
                            "Unable to set dynamic scheme",
                            "No wallpaper set. Please set a wallpaper via `nilastia wallpaper` first.",
                        ]);
                    }
                    Err(e)
                }
            }
        } else {
            self.colours = read_colours_from_file(&self.get_colours_path())?;
            Ok(())
        }
    }

    pub fn update_colours(&mut self) -> Result<(), String> {
        self.update_colours_no_save()?;
        self.save();
        Ok(())
    }
}

impl fmt::Display for Scheme {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        writeln!(f, "Current scheme:")?;
        writeln!(f, "    Name: {}", self.name)?;
        writeln!(f, "    Flavour: {}", self.flavour)?;
        writeln!(f, "    Mode: {}", self.mode)?;
        writeln!(f, "    Variant: {}", self.variant)?;
        writeln!(f, "    Colours:")?;
        for (n, c) in &self.colours {
            if c.len() >= 6 {
                let r = u8::from_str_radix(&c[0..2], 16).unwrap_or(255);
                let g = u8::from_str_radix(&c[2..4], 16).unwrap_or(255);
                let b = u8::from_str_radix(&c[4..6], 16).unwrap_or(255);
                writeln!(f, "        {n}: \x1b[38;2;{r};{g};{b}m{c}\x1b[0m")?;
            } else {
                writeln!(f, "        {n}: {c}")?;
            }
        }
        Ok(())
    }
}

pub fn read_colours_from_file(path: &PathBuf) -> Result<BTreeMap<String, String>, String> {
    let text = fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut map = BTreeMap::new();
    for line in text.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        if let Some((k, v)) = trimmed.split_once(' ') {
            map.insert(k.trim().to_string(), v.trim().to_string());
        }
    }
    Ok(map)
}

pub fn get_scheme() -> Scheme {
    if let Ok(s) = fs::read_to_string(scheme_path()) {
        if let Ok(sch) = serde_json::from_str::<Scheme>(&s) {
            return sch;
        }
    }
    let s = Scheme::default_scheme();
    s.save();
    s
}

pub fn get_scheme_names() -> Vec<String> {
    let mut set = BTreeSet::new();
    for dir in [scheme_data_dir(), user_scheme_dir()] {
        if let Ok(entries) = fs::read_dir(dir) {
            for e in entries.flatten() {
                if e.path().is_dir() {
                    if let Some(n) = e.file_name().to_str() {
                        set.insert(n.to_string());
                    }
                }
            }
        }
    }
    let mut out: Vec<String> = set.into_iter().collect();
    out.push("dynamic".into());
    out
}

pub fn get_scheme_flavours(name: Option<&str>) -> Vec<String> {
    let current = get_scheme();
    let n = name.unwrap_or(&current.name);
    if n == "dynamic" {
        return vec!["default".into(), "hard".into()];
    }
    let mut set = BTreeSet::new();
    for base in [scheme_data_dir(), user_scheme_dir()] {
        if let Ok(entries) = fs::read_dir(base.join(n)) {
            for e in entries.flatten() {
                if e.path().is_dir() {
                    if let Some(f) = e.file_name().to_str() {
                        set.insert(f.to_string());
                    }
                }
            }
        }
    }
    set.into_iter().collect()
}

pub fn get_scheme_modes(name: Option<&str>, flavour: Option<&str>) -> Vec<String> {
    let current = get_scheme();
    let n = name.unwrap_or(&current.name);
    let fl = flavour.unwrap_or(&current.flavour);
    if n == "dynamic" {
        return vec!["light".into(), "dark".into()];
    }
    let mut set = BTreeSet::new();
    for base in [scheme_data_dir(), user_scheme_dir()] {
        if let Ok(entries) = fs::read_dir(base.join(n).join(fl)) {
            for e in entries.flatten() {
                let p = e.path();
                if p.is_file() {
                    if let Some(stem) = p.file_stem().and_then(|s| s.to_str()) {
                        set.insert(stem.to_string());
                    }
                }
            }
        }
    }
    set.into_iter().collect()
}
