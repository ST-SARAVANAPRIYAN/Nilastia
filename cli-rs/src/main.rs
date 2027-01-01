mod commands;
mod depth;
mod dots_state;
mod hypr;
mod io;
mod material;
mod paths;
mod scheme;
mod system;
mod theme;
mod tui_wizard;

use clap::{Parser, Subcommand, ValueEnum};

#[derive(Parser)]
#[command(name = "nilastia", about = "Main control script for the Nilastia workspace", version)]
struct Cli {
    #[command(subcommand)]
    command: Option<Commands>,
}

#[derive(Subcommand)]
enum Commands {
    /// Start or message the shell
    Shell {
        /// A message to send to the shell
        message: Vec<String>,
        #[arg(short, long)]
        daemon: bool,
        #[arg(short, long)]
        show: bool,
        #[arg(short, long)]
        log: bool,
        #[arg(short, long)]
        kill: bool,
        #[arg(long, value_name = "RULES")]
        log_rules: Option<String>,
    },
    /// Toggle a special workspace
    Toggle {
        workspace: String,
    },
    /// Manage the colour scheme
    Scheme {
        #[command(subcommand)]
        sub: SchemeCommands,
    },
    /// Take a screenshot
    Screenshot {
        #[arg(short, long, num_args = 0..=1, default_missing_value = "slurp")]
        region: Option<String>,
        #[arg(short, long)]
        freeze: bool,
    },
    /// Start or control a screen recording
    Record {
        #[arg(long)]
        start: bool,
        #[arg(long)]
        stop: bool,
        #[arg(short, long, num_args = 0..=1, default_missing_value = "slurp")]
        region: Option<String>,
        #[arg(short, long)]
        sound: bool,
        #[arg(short, long)]
        pause: bool,
        #[arg(short, long)]
        clipboard: bool,
        #[arg(long, value_parser = ["auto", "nvidia", "intel"])]
        gpu: Option<String>,
        #[arg(short = 'k', long, value_parser = ["auto", "h264", "hevc", "av1"])]
        codec: Option<String>,
        #[arg(short, long, value_parser = ["auto", "wf-recorder", "gpu-screen-recorder"])]
        backend: Option<String>,
        #[arg(short, long)]
        fps: Option<u32>,
        #[arg(short, long, value_parser = ["medium", "high", "very_high", "ultra"])]
        quality: Option<String>,
    },
    /// Open clipboard history
    Clipboard {
        #[arg(short, long)]
        delete: bool,
    },
    /// Emoji/glyph utilities
    Emoji {
        #[arg(short, long)]
        picker: bool,
        #[arg(short, long)]
        fetch: bool,
    },
    /// Manage the wallpaper
    Wallpaper {
        #[arg(short, long, num_args = 0..=1, default_missing_value = "__CURRENT__")]
        print: Option<String>,
        #[arg(short, long, num_args = 0..=1, default_missing_value = "__DEFAULT__")]
        random: Option<String>,
        #[arg(short, long)]
        file: Option<String>,
        #[arg(short, long)]
        no_filter: bool,
        #[arg(short, long, default_value_t = 0.8)]
        threshold: f64,
        #[arg(short = 'N', long)]
        no_smart: bool,
    },
    /// Window resizer daemon
    Resizer {
        #[arg(short, long)]
        daemon: bool,
        pattern: Option<String>,
        #[arg(value_parser = ["titleContains", "titleExact", "titleRegex", "initialTitle"])]
        match_type: Option<String>,
        width: Option<String>,
        height: Option<String>,
        actions: Option<String>,
    },
    /// Install Nilastia workspace (interactive TUI)
    Install {
        #[arg(long)]
        aur_helper: Option<String>,
        #[arg(long)]
        skip_packages: bool,
        #[arg(long)]
        no_tui: bool,
        #[arg(long)]
        noconfirm: bool,
        #[arg(long)]
        minimal: bool,
        #[arg(long)]
        extras: bool,
    },
    /// Update and rebuild Nilastia workspace
    Update {
        #[arg(long)]
        aur_helper: Option<String>,
        #[arg(long)]
        no_tui: bool,
        #[arg(long)]
        noconfirm: bool,
    },
    /// Configure niri outputs
    Output {
        name: String,
        #[arg(short, long)]
        mode: Option<String>,
        #[arg(short, long)]
        scale: Option<f64>,
        #[arg(long)]
        vrr: bool,
        #[arg(long)]
        no_vrr: bool,
        #[arg(long)]
        off: bool,
        #[arg(long)]
        on: bool,
    },
    /// Manage configuration backups
    Backup {
        #[arg(value_enum)]
        action: BackupAction,
        #[arg(short, long)]
        name: Option<String>,
    },
    /// Run system health diagnostics
    Doctor,
    /// Uninstall the Nilastia dotfiles
    Uninstall,
    /// Open interactive terminal control dashboard
    Tui,
    /// Lock the screen
    Lock,
    /// Manage colour scheme & app integrations
    Theme {
        #[command(subcommand)]
        sub: ThemeCommands,
    },
    /// Natural-language configuration
    Config {
        #[command(subcommand)]
        sub: Option<ConfigCommands>,
    },
    /// Depth wallpaper foreground extraction & AI model manager
    Depth {
        #[command(subcommand)]
        sub: DepthCommands,
    },
}

#[derive(Subcommand)]
enum SchemeCommands {
    /// List available schemes
    List {
        #[arg(short, long)]
        names: bool,
        #[arg(short, long)]
        flavours: bool,
        #[arg(short, long)]
        modes: bool,
        #[arg(short, long)]
        variants: bool,
    },
    /// Get scheme properties
    Get {
        #[arg(short, long)]
        name: bool,
        #[arg(short, long)]
        flavour: bool,
        #[arg(short, long)]
        mode: bool,
        #[arg(short, long)]
        variant: bool,
    },
    /// Set the current scheme
    Set {
        #[arg(long)]
        notify: bool,
        #[arg(short, long)]
        random: bool,
        #[arg(short, long)]
        name: Option<String>,
        #[arg(short, long)]
        flavour: Option<String>,
        #[arg(short, long, value_parser = ["dark", "light"])]
        mode: Option<String>,
        #[arg(short, long)]
        variant: Option<String>,
    },
}

#[derive(Clone, Copy, ValueEnum)]
enum BackupAction {
    Create,
    List,
    Restore,
}

#[derive(Subcommand)]
enum ThemeCommands {
    /// Scan installed apps and update theme_status.json
    Status,
    /// Re-apply the current scheme to all enabled app integrations
    Apply,
    /// Enable or disable an app integration and re-apply
    Toggle {
        key: String,
        enabled: String,
    },
}

#[derive(Subcommand)]
enum DepthCommands {
    /// List available AI cutout models and download status
    Models {
        #[arg(long)]
        json: bool,
    },
    /// Download ONNX Runtime and a depth cutout model
    Download {
        model: String,
    },
    /// Delete a downloaded depth cutout model
    Delete {
        model: String,
    },
    /// Extract foreground PNG from an image (defaults to current wallpaper)
    Extract {
        input: Option<String>,
        #[arg(short, long, default_value = "rmbg-1.4-int8")]
        model: String,
        #[arg(short, long)]
        output: Option<String>,
    },
}

#[derive(Subcommand)]
enum ConfigCommands {
    /// Modify configuration using natural language
    Ask {
        query: Vec<String>,
        #[arg(long)]
        dry_run: bool,
        #[arg(long)]
        explain: bool,
        #[arg(long, default_value_t = 0.80)]
        confidence: f64,
        #[arg(long)]
        model: Option<String>,
        #[arg(long)]
        no_fallback: bool,
    },
}

fn main() {
    let cli = Cli::parse();
    match cli.command {
        None => {
            use clap::CommandFactory;
            let _ = Cli::command().print_help();
            println!();
        }
        Some(Commands::Shell {
            message,
            daemon,
            show,
            log,
            kill,
            log_rules,
        }) => commands::shell::run(message, daemon, show, log, kill, log_rules),
        Some(Commands::Toggle { workspace }) => commands::toggle::run(workspace),
        Some(Commands::Scheme { sub }) => match sub {
            SchemeCommands::List {
                names,
                flavours,
                modes,
                variants,
            } => commands::scheme::list(names, flavours, modes, variants),
            SchemeCommands::Get {
                name,
                flavour,
                mode,
                variant,
            } => commands::scheme::get(name, flavour, mode, variant),
            SchemeCommands::Set {
                notify,
                random,
                name,
                flavour,
                mode,
                variant,
            } => commands::scheme::set(notify, random, name, flavour, mode, variant),
        },
        Some(Commands::Wallpaper {
            print,
            random,
            file,
            no_filter,
            threshold,
            no_smart,
        }) => commands::wallpaper::run(print, random, file, no_filter, threshold, no_smart),
        Some(Commands::Lock) => commands::lock::run(),
        Some(Commands::Clipboard { delete }) => commands::clipboard::run(delete),
        Some(Commands::Emoji { picker, fetch }) => commands::emoji::run(picker, fetch),
        Some(Commands::Screenshot { region, freeze }) => commands::screenshot::run(region, freeze),
        Some(Commands::Output {
            name,
            mode,
            scale,
            vrr,
            no_vrr,
            off,
            on,
        }) => commands::output::run(name, mode, scale, vrr, no_vrr, off, on),
        Some(Commands::Record {
            start,
            stop,
            region,
            sound,
            pause,
            clipboard,
            gpu,
            codec,
            backend,
            fps,
            quality,
        }) => commands::record::run(commands::record::RecordArgs {
            start,
            stop,
            region,
            sound,
            pause,
            clipboard,
            gpu,
            codec,
            backend,
            fps,
            quality,
        }),
        Some(Commands::Resizer {
            daemon,
            pattern,
            match_type,
            width,
            height,
            actions,
        }) => commands::resizer::run(daemon, pattern, match_type, width, height, actions),
        Some(Commands::Install {
            aur_helper,
            skip_packages,
            no_tui,
            noconfirm,
            minimal,
            extras,
        }) => commands::install::run(aur_helper, skip_packages, no_tui, noconfirm, minimal, extras),
        Some(Commands::Update {
            aur_helper,
            no_tui,
            noconfirm,
        }) => commands::update::run(aur_helper, no_tui, noconfirm),
        Some(Commands::Backup { action, name }) => {
            let act = match action {
                BackupAction::Create => "create",
                BackupAction::List => "list",
                BackupAction::Restore => "restore",
            };
            commands::backup::run(act, name);
        }
        Some(Commands::Doctor) => commands::doctor::run(),
        Some(Commands::Uninstall) => commands::uninstall::run(),
        Some(Commands::Tui) => commands::tui::run(),
        Some(Commands::Theme { sub }) => match sub {
            ThemeCommands::Status => theme::refresh_status_cli(),
            ThemeCommands::Apply => theme::reapply_current(),
            ThemeCommands::Toggle { key, enabled } => {
                let on = matches!(enabled.to_lowercase().as_str(), "true" | "1" | "on" | "yes");
                theme::toggle_flag(&key, on);
            }
        },
        Some(Commands::Config { sub }) => {
            let query = match sub {
                Some(ConfigCommands::Ask { query, .. }) => query,
                None => Vec::new(),
            };
            commands::config::run(query);
        }
        Some(Commands::Depth { sub }) => {
            let code = match sub {
                DepthCommands::Models { json } => depth::cmd_models(json),
                DepthCommands::Download { model } => depth::cmd_download(&model),
                DepthCommands::Delete { model } => depth::cmd_delete(&model),
                DepthCommands::Extract {
                    input,
                    model,
                    output,
                } => depth::cmd_extract(input, &model, output),
            };
            std::process::exit(code);
        }
    }
}
