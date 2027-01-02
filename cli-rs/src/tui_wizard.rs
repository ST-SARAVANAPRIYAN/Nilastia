use std::io::{self, BufRead, BufReader};
use std::path::Path;
use std::process::{Command, Stdio};

use crossterm::event::{self, Event, KeyCode};
use crossterm::terminal::{
    disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen,
};
use crossterm::ExecutableCommand;
use ratatui::backend::CrosstermBackend;
use ratatui::layout::{Constraint, Direction, Layout};
use ratatui::style::{Color, Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, Borders, List, ListItem, Paragraph};
use ratatui::Terminal;

#[derive(Clone)]
pub struct ChecklistItem {
    pub id: String,
    pub label: String,
    pub description: String,
    pub enabled: bool,
    pub locked: bool,
}

pub fn run_checklist_tui(
    mode_title: &str,
    info_lines: &[String],
    items: &mut [ChecklistItem],
) -> bool {
    if enable_raw_mode().is_err() {
        return true;
    }
    let mut stdout = io::stdout();
    if stdout.execute(EnterAlternateScreen).is_err() {
        let _ = disable_raw_mode();
        return true;
    }
    let backend = CrosstermBackend::new(stdout);
    let Ok(mut terminal) = Terminal::new(backend) else {
        let _ = disable_raw_mode();
        return true;
    };

    let mut cursor: usize = 0;
    let mut confirmed = false;

    loop {
        let _ = terminal.draw(|f| {
            let chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length((info_lines.len() as u16 + 3).min(8)),
                    Constraint::Min(6),
                    Constraint::Length(3),
                ])
                .split(f.area());

            let header_text: Vec<Line> = info_lines
                .iter()
                .map(|l| Line::from(Span::styled(l.as_str(), Style::default().fg(Color::Cyan))))
                .collect();
            let header = Paragraph::new(header_text).block(
                Block::default()
                    .title(format!(" Nilastia {mode_title} "))
                    .borders(Borders::ALL)
                    .border_style(Style::default().fg(Color::Magenta)),
            );
            f.render_widget(header, chunks[0]);

            let list_items: Vec<ListItem> = items
                .iter()
                .enumerate()
                .map(|(i, it)| {
                    let check = if it.enabled { "[x]" } else { "[ ]" };
                    let lock = if it.locked { " (required)" } else { "" };
                    let selected = i == cursor;
                    let style = if selected {
                        Style::default().bg(Color::DarkGray).add_modifier(Modifier::BOLD)
                    } else if it.enabled {
                        Style::default().fg(Color::White)
                    } else {
                        Style::default().fg(Color::Gray)
                    };
                    ListItem::new(vec![
                        Line::from(Span::styled(format!(" {check} {}{lock}", it.label), style)),
                        Line::from(Span::styled(
                            format!("     {}", it.description),
                            Style::default().fg(Color::DarkGray),
                        )),
                    ])
                })
                .collect();

            let list = List::new(list_items).block(
                Block::default()
                    .title(" Select Components ")
                    .borders(Borders::ALL),
            );
            f.render_widget(list, chunks[1]);

            let footer = Paragraph::new(" Up/Down: Move  |  Space: Toggle  |  Enter: Proceed  |  q/Esc: Cancel ")
                .style(Style::default().fg(Color::Yellow))
                .block(Block::default().borders(Borders::ALL));
            f.render_widget(footer, chunks[2]);
        });

        if let Ok(Event::Key(key)) = event::read() {
            match key.code {
                KeyCode::Up | KeyCode::Char('k') => {
                    cursor = cursor.saturating_sub(1);
                }
                KeyCode::Down | KeyCode::Char('j') => {
                    if cursor + 1 < items.len() {
                        cursor += 1;
                    }
                }
                KeyCode::Char(' ') => {
                    if let Some(it) = items.get_mut(cursor) {
                        if !it.locked {
                            it.enabled = !it.enabled;
                        }
                    }
                }
                KeyCode::Enter => {
                    confirmed = true;
                    break;
                }
                KeyCode::Char('q') | KeyCode::Esc => {
                    confirmed = false;
                    break;
                }
                _ => {}
            }
        }
    }

    let _ = disable_raw_mode();
    let _ = terminal.backend_mut().execute(LeaveAlternateScreen);
    let _ = terminal.show_cursor();
    confirmed
}

pub fn stream_command(
    program: &str,
    args: &[&str],
    cwd: Option<&Path>,
    check: bool,
) -> Result<i32, String> {
    let mut cmd = Command::new(program);
    cmd.args(args)
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    if let Some(dir) = cwd {
        cmd.current_dir(dir);
    }

    let mut child = cmd.spawn().map_err(|e| format!("Failed to spawn {program}: {e}"))?;
    let stderr_handle = child.stderr.take().map(|stderr| {
        std::thread::spawn(move || {
            for line in BufReader::new(stderr).lines().map_while(Result::ok) {
                eprintln!("  {line}");
            }
        })
    });
    if let Some(stdout) = child.stdout.take() {
        for line in BufReader::new(stdout).lines().map_while(Result::ok) {
            println!("  {line}");
        }
    }
    if let Some(h) = stderr_handle {
        let _ = h.join();
    }
    let status = child.wait().map_err(|e| e.to_string())?;
    let code = status.code().unwrap_or(1);
    if check && code != 0 {
        return Err(format!("`{program} {}` failed with exit code {code}", args.join(" ")));
    }
    Ok(code)
}
