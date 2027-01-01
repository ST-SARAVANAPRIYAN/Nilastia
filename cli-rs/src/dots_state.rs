use std::collections::BTreeMap;
use std::fs;

use serde::{Deserialize, Serialize};

use crate::paths::{atomic_write, dots_state_path};

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DotsState {
    #[serde(default = "default_aur")]
    pub aur_helper: String,
    #[serde(default)]
    pub applied_rev: Option<String>,
    #[serde(default)]
    pub enabled_components: Vec<String>,
    #[serde(default)]
    pub packages: BTreeMap<String, String>,
    #[serde(default)]
    pub local_packages: BTreeMap<String, Vec<String>>,
    #[serde(default)]
    pub deployed_files: BTreeMap<String, String>,
}

fn default_aur() -> String {
    "paru".into()
}

impl Default for DotsState {
    fn default() -> Self {
        Self {
            aur_helper: default_aur(),
            applied_rev: None,
            enabled_components: Vec::new(),
            packages: BTreeMap::new(),
            local_packages: BTreeMap::new(),
            deployed_files: BTreeMap::new(),
        }
    }
}

impl DotsState {
    pub fn load() -> Self {
        fs::read_to_string(dots_state_path())
            .ok()
            .and_then(|s| serde_json::from_str::<DotsState>(&s).ok())
            .unwrap_or_default()
    }

    pub fn save(&self) {
        if let Ok(json) = serde_json::to_string(self) {
            let _ = atomic_write(&dots_state_path(), &json);
        }
    }
}
