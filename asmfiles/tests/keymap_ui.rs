use asmfiles::{Dialog, Reader, UiModel, ViewMode, filter_commands, shortcut};
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-ui-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn shortcuts_and_command_palette_cover_navigation_and_mutations() {
    assert_eq!(shortcut("Ctrl+T").unwrap(), asmfiles::Command::NewTab);
    assert_eq!(shortcut("F2").unwrap(), asmfiles::Command::Rename);
    assert_eq!(shortcut("Ctrl+K").unwrap(), asmfiles::Command::CommandPalette);
    assert!(filter_commands("rename").iter().any(|(label, _)| *label == "Rename"));
    assert!(shortcut("not-a-key").is_none());
}

#[test]
fn ui_model_renders_details_tree_and_dialogs() {
    let root = root("render");
    fs::write(root.join("alpha.txt"), b"a").expect("file");
    let mut ui = UiModel::new(root.clone());
    ui.view = ViewMode::Tree;
    ui.dialog = Dialog::Search;
    let mut entries = Reader::default().collect(&root, &asmfiles::CancellationToken::new()).expect("entries");
    ui.visible_entries(&mut entries);
    let rendered = ui.render_text(&entries);
    assert!(rendered.contains("alpha.txt"));
    assert!(rendered.contains("dialog: Search"));
    let _ = fs::remove_dir_all(&root);
}
