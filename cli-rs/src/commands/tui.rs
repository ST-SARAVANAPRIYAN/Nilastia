use crate::commands::{doctor, shell, update};
use crate::scheme::get_scheme;
use crate::tui_wizard::{run_checklist_tui, ChecklistItem};

pub fn run() {
    let scheme = get_scheme();
    let info_lines = vec![
        "Nilastia Control Dashboard".into(),
        format!(
            "Active Scheme: {} ({}, {})",
            scheme.name, scheme.flavour, scheme.mode
        ),
    ];
    let mut items = vec![
        ChecklistItem {
            id: "tui:doctor".into(),
            label: "Run System Doctor".into(),
            description: "Check GPU drivers, CPU priorities, dependencies & greetd".into(),
            enabled: false,
            locked: false,
        },
        ChecklistItem {
            id: "tui:update".into(),
            label: "Update & Rebuild Nilastia".into(),
            description: "Launch interactive updater".into(),
            enabled: false,
            locked: false,
        },
        ChecklistItem {
            id: "tui:restart".into(),
            label: "Restart Shell Service".into(),
            description: "Restart niri-nilastia-shell.service".into(),
            enabled: false,
            locked: false,
        },
    ];

    if !run_checklist_tui("Control Dashboard", &info_lines, &mut items) {
        return;
    }

    for it in items.into_iter().filter(|i| i.enabled) {
        match it.id.as_str() {
            "tui:doctor" => doctor::run(),
            "tui:update" => update::run(None, false, false),
            "tui:restart" => shell::run(vec!["restart".into()], false, false, false, false, None),
            _ => {}
        }
    }
}
