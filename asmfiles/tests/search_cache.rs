use asmfiles::{CancellationToken, EntryCache, SearchOptions, search};
use std::fs;
use std::path::PathBuf;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-search-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(root.join("nested")).expect("root");
    root
}

#[test]
fn cache_is_lru_bounded_and_ttl_aware() {
    let cache = EntryCache::new(1, Duration::from_millis(10));
    cache.put(PathBuf::from("a"), Vec::new());
    cache.put(PathBuf::from("b"), Vec::new());
    assert!(cache.get(&PathBuf::from("a")).is_none());
    assert!(cache.get(&PathBuf::from("b")).is_some());
    assert_eq!(cache.stats().evictions, 1);
    std::thread::sleep(Duration::from_millis(15));
    assert!(cache.get(&PathBuf::from("b")).is_none());
}

#[test]
fn recursive_search_filters_and_cancels() {
    let root = root("walk");
    fs::write(root.join("nested").join("target.txt"), b"x").expect("file");
    fs::write(root.join(".hidden.txt"), b"x").expect("file");
    let matches = search(&root, "target", &SearchOptions { max_entries: 20, max_depth: 4, include_hidden: false }, &CancellationToken::new()).expect("search");
    assert_eq!(matches.len(), 1);
    let token = CancellationToken::new();
    token.cancel();
    assert!(search(&root, "", &SearchOptions::default(), &token).is_err());
    let _ = fs::remove_dir_all(&root);
}
