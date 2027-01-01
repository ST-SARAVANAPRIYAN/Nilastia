use std::collections::BTreeMap;

use serde_json::json;

use crate::scheme::{
    get_scheme, get_scheme_flavours, get_scheme_modes, get_scheme_names, Scheme, SCHEME_VARIANTS,
};
use crate::theme::apply_colours;

pub fn list(names: bool, flavours: bool, modes: bool, variants: bool) {
    let count = [names, flavours, modes, variants].iter().filter(|&&b| b).count();
    let multiple = count > 1;

    if count > 0 {
        if names {
            let n = get_scheme_names();
            if multiple {
                println!("Names: {}", n.join(" "));
            } else {
                println!("{}", n.join("\n"));
            }
        }
        if flavours {
            let f = get_scheme_flavours(None);
            if multiple {
                println!("Flavours: {}", f.join(" "));
            } else {
                println!("{}", f.join("\n"));
            }
        }
        if modes {
            let m = get_scheme_modes(None, None);
            if multiple {
                println!("Modes: {}", m.join(" "));
            } else {
                println!("{}", m.join("\n"));
            }
        }
        if variants {
            if multiple {
                println!("Variants: {}", SCHEME_VARIANTS.join(" "));
            } else {
                println!("{}", SCHEME_VARIANTS.join("\n"));
            }
        }
        return;
    }

    let current = get_scheme();
    let mut out: BTreeMap<String, BTreeMap<String, BTreeMap<String, String>>> = BTreeMap::new();
    for sname in get_scheme_names() {
        let mut fl_map = BTreeMap::new();
        for fl in get_scheme_flavours(Some(&sname)) {
            let mut s = Scheme {
                name: sname.clone(),
                flavour: fl.clone(),
                mode: current.mode.clone(),
                variant: current.variant.clone(),
                colours: current.colours.clone(),
                notify: false,
            };
            let mlist = get_scheme_modes(Some(&sname), Some(&fl));
            if !mlist.is_empty() && !mlist.iter().any(|x| x == &s.mode) {
                s.mode = mlist[0].clone();
            }
            if s.update_colours_no_save().is_ok() {
                fl_map.insert(fl, s.colours);
            }
        }
        out.insert(sname, fl_map);
    }
    println!("{}", serde_json::to_string(&json!(out)).unwrap_or_else(|_| "{}".into()));
}

pub fn get(name: bool, flavour: bool, mode: bool, variant: bool) {
    let scheme = get_scheme();
    if name || flavour || mode || variant {
        if name {
            println!("{}", scheme.name);
        }
        if flavour {
            println!("{}", scheme.flavour);
        }
        if mode {
            println!("{}", scheme.mode);
        }
        if variant {
            println!("{}", scheme.variant);
        }
    } else {
        print!("{scheme}");
    }
}

pub fn set(
    notify: bool,
    random: bool,
    name: Option<String>,
    flavour: Option<String>,
    mode: Option<String>,
    variant: Option<String>,
) {
    let mut scheme = get_scheme();
    scheme.notify = notify;

    if random {
        if let Err(e) = scheme.set_random() {
            eprintln!("{e}");
            std::process::exit(1);
        }
        apply_colours(&scheme.colours, &scheme.mode);
    } else if name.is_some() || flavour.is_some() || mode.is_some() || variant.is_some() {
        if let Some(n) = name {
            if let Err(e) = scheme.set_name(&n) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
        if let Some(f) = flavour {
            if let Err(e) = scheme.set_flavour(&f) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
        if let Some(m) = mode {
            if let Err(e) = scheme.set_mode(&m) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
        if let Some(v) = variant {
            if let Err(e) = scheme.set_variant(&v) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
        apply_colours(&scheme.colours, &scheme.mode);
    } else {
        println!("No args given. Use --name, --flavour, --mode, --variant or --random to set a scheme");
    }
}
