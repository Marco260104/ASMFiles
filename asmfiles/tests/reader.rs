use asmfiles::{CancellationToken, FsError, Reader};
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-reader-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn paginates_large_directory_without_loading_all() {
    let root = root("large");
    for index in 0..32 {
        fs::write(root.join(format!("entry-{index:02}.txt")), b"x").expect("entry");
    }
    let reader = Reader::new(7, 100);
    let token = CancellationToken::new();
    let first = reader.page(&root, 0, &token).expect("page");
    assert_eq!(first.entries.len(), 7);
    assert!(first.next.is_some());
    let all = reader.collect(&root, &token).expect("collect");
    assert_eq!(all.len(), 32);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn cancellation_stops_directory_read() {
    let root = root("cancel");
    fs::write(root.join("one.txt"), b"1").expect("entry");
    let token = CancellationToken::new();
    token.cancel();
    let error = Reader::default().page(&root, 0, &token).expect_err("must cancel");
    assert!(matches!(error, FsError::Cancelled));
    let _ = fs::remove_dir_all(&root);
}
