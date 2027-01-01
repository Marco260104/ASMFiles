use asmfiles::Mutator;
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-mutation-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn atomic_write_replaces_without_leaving_temp_files() {
    let root = root("write");
    let path = root.join("payload.txt");
    Mutator::atomic_write(&path, b"first").expect("first write");
    Mutator::atomic_write(&path, b"second").expect("replace");
    assert_eq!(fs::read(&path).expect("read"), b"second");
    assert_eq!(fs::read_dir(&root).expect("dir").count(), 1);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn duplicate_preserves_source_and_move_trash_is_recoverable() {
    let root = root("ops");
    let source = root.join("source.txt");
    let copy = root.join("copy.txt");
    fs::write(&source, b"bytes").expect("source");
    let report = Mutator::duplicate(&source, &copy).expect("duplicate");
    assert_eq!(report.bytes_copied, 5);
    assert!(source.exists() && copy.exists());
    let trash = root.join("trash");
    fs::create_dir_all(&trash).expect("trash");
    let trashed = Mutator::trash(&copy, &trash).expect("trash");
    assert!(trashed.exists());
    assert!(source.exists());
    let _ = fs::remove_dir_all(&root);
}
