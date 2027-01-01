use std::io::Write;
use std::process::{Command, Stdio};

pub fn run(delete: bool) {
    let clip = match Command::new("cliphist").arg("list").output() {
        Ok(o) if o.status.success() => o.stdout,
        _ => return,
    };

    let fuzzel_args: &[&str] = if delete {
        &["--dmenu", "--prompt=del > ", "--placeholder=Delete from clipboard"]
    } else {
        &["--dmenu", "--placeholder=Type to search clipboard"]
    };

    let mut fuzzel = match Command::new("fuzzel")
        .args(fuzzel_args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
    {
        Ok(c) => c,
        Err(_) => return,
    };
    if let Some(mut stdin) = fuzzel.stdin.take() {
        let _ = stdin.write_all(&clip);
    }
    let out = match fuzzel.wait_with_output() {
        Ok(o) if o.status.success() => o.stdout,
        _ => return,
    };

    if delete {
        if let Ok(mut del) = Command::new("cliphist")
            .arg("delete")
            .stdin(Stdio::piped())
            .spawn()
        {
            if let Some(mut stdin) = del.stdin.take() {
                let _ = stdin.write_all(&out);
            }
            let _ = del.wait();
        }
    } else if let Ok(mut dec) = Command::new("cliphist")
        .arg("decode")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
    {
        if let Some(mut stdin) = dec.stdin.take() {
            let _ = stdin.write_all(&out);
        }
        if let Ok(decoded) = dec.wait_with_output() {
            if decoded.status.success() {
                if let Ok(mut cp) = Command::new("wl-copy").stdin(Stdio::piped()).spawn() {
                    if let Some(mut stdin) = cp.stdin.take() {
                        let _ = stdin.write_all(&decoded.stdout);
                    }
                    let _ = cp.wait();
                }
            }
        }
    }
}
