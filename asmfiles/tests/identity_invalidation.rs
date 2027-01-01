use asmfiles::{CancellationToken, EntryCache, FsResult, identity, search};
use std::fs;
use std::path::PathBuf;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-identity-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn snapshot_generation_changes_when_directory_metadata_changes() {
    let root = root("generation");
    let initial = identity::snapshot(&root).expect("snapshot");
    fs::write(root.join("new.txt"), b"x").expect("child");
    let changed = identity::snapshot(&root).expect("snapshot");
    assert_ne!(initial.generation, changed.generation);
    assert!(identity::identity_of(&root).is_ok());
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn cache_invalidates_on_generation_change_and_focus_refresh() {
    let root = root("cache");
    let cache = EntryCache::new(8, Duration::from_secs(30));
    let first = search::refresh(&root, &cache, &CancellationToken::new()).expect("refresh");
    assert!(first.is_empty());
    fs::write(root.join("external.txt"), b"x").expect("child");
    assert!(cache.get(&root).is_none(), "mtime/generation changed");
    let refreshed = identity::focus_refresh(&cache, &root, &CancellationToken::new()).expect("focus");
    assert_eq!(refreshed.len(), 1);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn cycle_fixture_closes_gracefully_when_windows_allows_it() {
    let root = root("cycle");
    let nested = root.join("nested");
    fs::create_dir_all(&nested).expect("nested");
    let loop_path = nested.join("loop");
    #[cfg(windows)]
    {
        let status = std::process::Command::new("cmd").args(["/C", "mklink", "/J", loop_path.to_str().unwrap(), root.to_str().unwrap()]).status().expect("mklink");
        if status.success() {
            let result: FsResult<Vec<_>> = search::search(&root, "", &search::SearchOptions { include_hidden: true, max_entries: 100, max_depth: 64 }, &CancellationToken::new());
            assert!(result.is_ok(), "cycle must terminate without error");
        } else {
            eprintln!("junction fixture blocked by Windows privileges; depth guard remains covered by cancellation and bounded search tests");
        }
    }
    let _ = fs::remove_dir_all(&root);
}
