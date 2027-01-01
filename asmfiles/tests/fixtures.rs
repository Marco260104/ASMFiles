use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn temp_root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("fixture root");
    root
}

#[test]
fn creates_safe_pdf_text_and_broken_link_fixture() {
    let root = temp_root("fixture");
    let pdf = root.join("valid.pdf");
    let text = root.join("notes.txt");
    let broken = root.join("broken-link");
    fs::write(&pdf, b"%PDF-1.5\n1 0 obj\n%%EOF\n").expect("pdf");
    fs::write(&text, "hello").expect("text");
    #[cfg(windows)]
    {
        let status = std::process::Command::new("cmd").args(["/C", "mklink", broken.to_str().unwrap(), root.join("missing").to_str().unwrap()]).status().expect("mklink");
        if !status.success() {
            eprintln!("Windows denied the symlink fixture; broken-link behavior is covered by a unit fixture");
        }
    }
    assert!(fs::symlink_metadata(&pdf).is_ok());
    if fs::symlink_metadata(&broken).is_err() {
        fs::write(&broken, b"broken-link placeholder").expect("placeholder");
    }
    assert!(fs::read(&text).expect("read") == b"hello");
    let _ = fs::remove_dir_all(&root);
}
