use std::process;

use crate::io::{error, info};

pub fn run(query: Vec<String>) {
    let parts: Vec<&str> = if query.first().map(|s| s.eq_ignore_ascii_case("ask")).unwrap_or(false) {
        query[1..].iter().map(|s| s.as_str()).collect()
    } else {
        query.iter().map(|s| s.as_str()).collect()
    };

    if parts.is_empty() {
        info("Usage: nilastia config ask <request>");
        println!("Example: nilastia config ask 'make terminal 80% opaque'");
        return;
    }

    error("nilastia-needle plugin is not available in the standalone Rust binary.");
    process::exit(1);
}
