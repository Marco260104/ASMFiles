#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Command {
    Back,
    Forward,
    Refresh,
    NewTab,
    Search,
    Rename,
    Copy,
    Move,
    Duplicate,
    Trash,
    ToggleHidden,
    CommandPalette,
    ToggleSplit,
}

pub const COMMANDS: &[(&str, Command)] = &[
    ("Back", Command::Back),
    ("Forward", Command::Forward),
    ("Refresh", Command::Refresh),
    ("New tab", Command::NewTab),
    ("Search", Command::Search),
    ("Rename", Command::Rename),
    ("Copy", Command::Copy),
    ("Move", Command::Move),
    ("Duplicate", Command::Duplicate),
    ("Trash", Command::Trash),
    ("Toggle hidden files", Command::ToggleHidden),
    ("Command palette", Command::CommandPalette),
    ("Toggle split view", Command::ToggleSplit),
];

pub fn shortcut(event: &str) -> Option<Command> {
    match event.to_ascii_lowercase().replace(' ', "").as_str() {
        "alt+left" => Some(Command::Back),
        "alt+right" => Some(Command::Forward),
        "f5" => Some(Command::Refresh),
        "ctrl+t" => Some(Command::NewTab),
        "ctrl+f" => Some(Command::Search),
        "f2" => Some(Command::Rename),
        "ctrl+c" => Some(Command::Copy),
        "ctrl+x" => Some(Command::Move),
        "ctrl+d" => Some(Command::Duplicate),
        "delete" => Some(Command::Trash),
        "ctrl+h" => Some(Command::ToggleHidden),
        "ctrl+shift+p" | "ctrl+k" => Some(Command::CommandPalette),
        "ctrl+shift+s" | "ctrl+\\" => Some(Command::ToggleSplit),
        _ => None,
    }
}

pub fn filter(query: &str) -> Vec<(&'static str, Command)> {
    let query = query.to_ascii_lowercase();
    COMMANDS.iter().copied().filter(|(label, _)| label.to_ascii_lowercase().contains(&query)).collect()
}
