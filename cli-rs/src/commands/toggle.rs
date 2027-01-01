use std::collections::HashSet;

use serde_json::{json, Value};

use crate::hypr;
use crate::io::which;
use crate::paths::get_config;

fn is_subset(superset: &Value, subset: &Value) -> bool {
    let Some(sub_obj) = subset.as_object() else {
        return superset == subset;
    };
    let Some(sup_obj) = superset.as_object() else {
        return false;
    };

    for (k, v) in sub_obj {
        let Some(sup_v) = sup_obj.get(k) else {
            return false;
        };
        if v.is_object() {
            if !is_subset(sup_v, v) {
                return false;
            }
        } else if let Some(s) = v.as_str() {
            if !sup_v.as_str().map(|sv| sv.contains(s)).unwrap_or(false) {
                return false;
            }
        } else if let Some(arr) = v.as_array() {
            let Some(sup_arr) = sup_v.as_array() else {
                return false;
            };
            let sup_set: HashSet<String> = sup_arr.iter().map(|x| x.to_string()).collect();
            if !arr.iter().all(|x| sup_set.contains(&x.to_string())) {
                return false;
            }
        } else if v != sup_v {
            return false;
        }
    }
    true
}

fn default_toggles() -> Value {
    json!({
        "communication": {
            "discord": {
                "enable": true,
                "match": [{"class": "discord"}],
                "command": ["discord"],
                "move": true,
            },
            "whatsapp": {
                "enable": true,
                "match": [{"class": "whatsapp"}],
                "move": true,
            },
        },
        "music": {
            "spotify": {
                "enable": true,
                "match": [{"class": "Spotify"}, {"initialTitle": "Spotify"}, {"initialTitle": "Spotify Free"}],
                "command": ["spicetify", "watch", "-s"],
                "move": true,
            },
            "feishin": {
                "enable": true,
                "match": [{"class": "feishin"}],
                "move": true,
            },
        },
        "sysmon": {
            "btop": {
                "enable": true,
                "match": [{"class": "btop", "title": "btop", "workspace": {"name": "special:sysmon"}}],
                "command": ["foot", "-a", "btop", "-T", "btop", "fish", "-C", "exec btop"],
            },
        },
        "todo": {
            "todoist": {
                "enable": true,
                "match": [{"class": "Todoist"}],
                "command": ["todoist"],
                "move": true,
            },
        },
    })
}

fn merge_json(overlay: &mut Value, base: &Value) {
    if let (Some(o_map), Some(b_map)) = (overlay.as_object_mut(), base.as_object()) {
        for (k, v) in b_map {
            match o_map.get_mut(k) {
                Some(existing) if existing.is_object() && v.is_object() => merge_json(existing, v),
                None => {
                    o_map.insert(k.clone(), v.clone());
                }
                _ => {}
            }
        }
    }
}

fn shell_quote(s: &str) -> String {
    if s.chars()
        .all(|c| c.is_ascii_alphanumeric() || "-_./:=@".contains(c))
        && !s.is_empty()
    {
        s.to_string()
    } else {
        format!("'{}'", s.replace('\'', "'\"'\"'"))
    }
}

pub fn run(workspace: String) {
    if workspace == "specialws" {
        if let Ok(Value::Array(monitors)) = hypr::message_json("monitors") {
            if let Some(target) = monitors
                .iter()
                .find(|m| m.get("focused").and_then(|f| f.as_bool()).unwrap_or(false))
            {
                let name = target
                    .get("specialWorkspace")
                    .and_then(|sw| sw.get("name"))
                    .and_then(|n| n.as_str())
                    .unwrap_or("");
                let special = if name.len() > 8 { &name[8..] } else { "special" };
                hypr::dispatch("togglespecialworkspace", &[special]);
            }
        }
        return;
    }

    let mut cfg = get_config()
        .get("toggles")
        .cloned()
        .unwrap_or_else(|| json!({}));
    merge_json(&mut cfg, &default_toggles());

    let mut clients_cache: Option<Vec<Value>> = None;
    let mut get_clients = || -> Vec<Value> {
        if let Some(ref c) = clients_cache {
            return c.clone();
        }
        let fetched = hypr::message_json("clients")
            .ok()
            .and_then(|v| v.as_array().cloned())
            .unwrap_or_default();
        clients_cache = Some(fetched.clone());
        fetched
    };

    let mut spawned = false;
    if let Some(ws_map) = cfg.get(&workspace).and_then(|v| v.as_object()) {
        for client in ws_map.values() {
            if !client.get("enable").and_then(|e| e.as_bool()).unwrap_or(false) {
                continue;
            }
            let matches = client
                .get("match")
                .and_then(|m| m.as_array())
                .cloned()
                .unwrap_or_default();
            let selector = |c: &Value| matches.iter().any(|m| is_subset(c, m));

            if let Some(cmd_arr) = client.get("command").and_then(|c| c.as_array()) {
                let cmd: Vec<&str> = cmd_arr.iter().filter_map(|x| x.as_str()).collect();
                if let Some(first) = cmd.first() {
                    let exists = first.ends_with(".desktop") || which(first).is_some();
                    let clients = get_clients();
                    if exists && !clients.iter().any(&selector) {
                        let joined: Vec<String> = cmd.iter().map(|s| shell_quote(s)).collect();
                        let exec_arg =
                            format!("[workspace special:{workspace}] {}", joined.join(" "));
                        hypr::dispatch("exec", &[&exec_arg]);
                        spawned = true;
                    }
                }
            }

            if client.get("move").and_then(|m| m.as_bool()).unwrap_or(false) {
                for c in get_clients() {
                    if selector(&c) {
                        let cur_ws = c
                            .get("workspace")
                            .and_then(|w| w.get("name"))
                            .and_then(|n| n.as_str())
                            .unwrap_or("");
                        if cur_ws != format!("special:{workspace}") {
                            let addr = c.get("address").and_then(|a| a.as_str()).unwrap_or("");
                            let arg = format!("special:{workspace},address:{addr}");
                            hypr::dispatch("movetoworkspacesilent", &[&arg]);
                        }
                    }
                }
            }
        }
    }

    if !spawned {
        hypr::dispatch("togglespecialworkspace", &[&workspace]);
    }
}
