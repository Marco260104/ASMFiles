use asmfiles::{ExplorerState, session};
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

#[test]
fn history_tabs_breadcrumbs_and_split_are_stateful() {
    let mut state = ExplorerState::new(PathBuf::from("root/a"));
    let tab = &mut state.tabs[0];
    tab.navigate(PathBuf::from("root/b"));
    assert_eq!(tab.back(), Some(PathBuf::from("root/a")));
    assert_eq!(tab.forward(), Some(PathBuf::from("root/b")));
    assert_eq!(state.active_tab().breadcrumbs()[0], PathBuf::from("root"));
    let second = state.add_tab(PathBuf::from("root/c"));
    assert_eq!(second, 1);
    assert!(state.close_tab(second));
    state.toggle_split();
    assert!(state.split);
}

#[test]
fn session_roundtrip_is_atomic_line_format() {
    let root = std::env::temp_dir().join(format!("asmfiles-session-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    let mut state = ExplorerState::new(root.join("a"));
    state.add_tab(root.join("b"));
    state.toggle_split();
    let path = root.join("session.txt");
    session::persist(&state, &path).expect("persist");
    let restored = session::restore(&path).expect("restore");
    assert_eq!(restored.tabs.len(), 2);
    assert!(restored.split);
    let _ = fs::remove_dir_all(&root);
}
