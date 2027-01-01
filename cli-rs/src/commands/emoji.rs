use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::process::{Command, Stdio};

use serde_json::Value;

use crate::io::warn;
use crate::paths::cli_data_dir;

pub fn run(picker: bool, fetch: bool) {
    let emojis_path = cli_data_dir().join("emojis.txt");
    if picker {
        let emojis = fs::read_to_string(&emojis_path).unwrap_or_default();
        let mut fuzzel = match Command::new("fuzzel")
            .args(["--dmenu", "--placeholder=Type to search emojis"])
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
        {
            Ok(c) => c,
            Err(_) => return,
        };
        if let Some(mut stdin) = fuzzel.stdin.take() {
            let _ = stdin.write_all(emojis.as_bytes());
        }
        if let Ok(out) = fuzzel.wait_with_output() {
            if out.status.success() {
                let chosen = String::from_utf8_lossy(&out.stdout);
                if let Some(first) = chosen.split_whitespace().next() {
                    if let Ok(mut cp) = Command::new("wl-copy").stdin(Stdio::piped()).spawn() {
                        if let Some(mut stdin) = cp.stdin.take() {
                            let _ = stdin.write_all(first.as_bytes());
                        }
                        let _ = cp.wait();
                    }
                }
            }
        }
    } else if fetch {
        fetch_emojis(&emojis_path);
    } else if let Ok(text) = fs::read_to_string(&emojis_path) {
        print!("{text}");
    }
}

fn fetch_emojis(dest: &std::path::Path) {
    let mut data: Vec<String> = vec![
        "¿? question upside down reversed spanish".into(),
        "← left arrow".into(),
        "↑ up arrow".into(),
        "→ right arrow".into(),
        "↓ down arrow".into(),
        "←↑→↓ all directions up down left right arrows".into(),
        "⇇ leftwards paired arrows".into(),
        "⇉ rightwards paired arrows".into(),
        "⇈ upwards paired arrows".into(),
        "⇊ downwards paired arrows".into(),
        "⬱ three leftwards arrows".into(),
        "⇶ three rightwards arrows".into(),
        "• dot circle separator".into(),
        "「」 japanese quote square bracket".into(),
        "¯\\_(ツ)_/¯ shrug idk i dont know".into(),
        "(ง🔥ﾛ🔥)ง person with fire eyes eyes on fire".into(),
        "↵ enter key return".into(),
        "° degrees".into(),
        "™ tm trademark".into(),
        "® registered trademark".into(),
        "© copyright".into(),
        "— em dash".into(),
        "󰖳 windows super key".into(),
    ];

    let emojis_url = "https://raw.githubusercontent.com/milesj/emojibase/refs/heads/master/packages/data/en/compact.raw.json";
    if let Ok(resp) = ureq::get(emojis_url).call() {
        if let Ok(body) = resp.into_string() {
            if let Ok(Value::Array(arr)) = serde_json::from_str::<Value>(&body) {
                for item in arr {
                    let mut line = Vec::new();
                    if let Some(u) = item.get("unicode").and_then(|v| v.as_str()) {
                        line.push(u.to_string());
                    }
                    match item.get("emoticon") {
                        Some(Value::String(s)) => line.push(s.clone()),
                        Some(Value::Array(a)) => {
                            for x in a {
                                if let Some(s) = x.as_str() {
                                    line.push(s.to_string());
                                }
                            }
                        }
                        _ => {}
                    }
                    if let Some(lbl) = item.get("label").and_then(|v| v.as_str()) {
                        line.push(lbl.to_string());
                    }
                    if let Some(Value::Array(tags)) = item.get("tags") {
                        for t in tags {
                            if let Some(s) = t.as_str() {
                                line.push(s.to_string());
                            }
                        }
                    }
                    data.push(line.join(" "));
                }
            }
        }
    } else {
        warn("Failed to fetch emojibase data");
    }

    let glyphs_url = "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/refs/heads/master/glyphnames.json";
    if let Ok(resp) = ureq::get(glyphs_url).call() {
        if let Ok(body) = resp.into_string() {
            if let Ok(Value::Object(map)) = serde_json::from_str::<Value>(&body) {
                let mut buckets: BTreeMap<String, Vec<String>> = BTreeMap::new();
                for (name, val) in map {
                    if name == "METADATA" {
                        continue;
                    }
                    if let Some(ch) = val.get("char").and_then(|v| v.as_str()) {
                        buckets.entry(ch.to_string()).or_default().push(format!("nf-{name}"));
                    }
                }
                for (glyph, names) in buckets {
                    data.push(format!("{glyph}  {}", names.join(" ")));
                }
            }
        }
    } else {
        warn("Failed to fetch nerd-fonts glyphnames");
    }

    if let Some(p) = dest.parent() {
        let _ = fs::create_dir_all(p);
    }
    let _ = fs::write(dest, data.join("\n"));
}
