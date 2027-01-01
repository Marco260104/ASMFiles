use asmfiles::{PreviewKind, Previewer};
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-preview-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn detects_corrupt_pdf_and_html_without_panicking() {
    let root = root("headers");
    let fake = root.join("fake.pdf");
    let text = root.join("notes.txt");
    fs::write(&fake, b"<!DOCTYPE html><html></html>").expect("fake");
    fs::write(&text, b"plain text\n").expect("text");
    let inspector = Previewer;
    assert_eq!(inspector.inspect(&fake, 4096).expect("inspect").kind, PreviewKind::CorruptPdf);
    assert_eq!(inspector.inspect(&text, 4096).expect("inspect").kind, PreviewKind::Text);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn truncated_pdf_and_binary_malformed_preview_are_reported_without_panic() {
    let root = root("truncated");
    let truncated = root.join("truncated.pdf");
    let short = root.join("short.pdf");
    let html = root.join("fake.txt");
    fs::write(&truncated, b"%PDF-1.5\n1 0 obj without eof").expect("truncated");
    fs::write(&short, b"%PDF-").expect("short");
    fs::write(&html, b"<!DOCTYPE html><html>").expect("html");
    let inspector = Previewer;
    assert_eq!(inspector.inspect(&truncated, 64).expect("inspect").kind, PreviewKind::CorruptPdf);
    assert_eq!(inspector.inspect(&short, 64).expect("inspect").kind, PreviewKind::CorruptPdf);
    assert_eq!(inspector.inspect(&html, 64).expect("inspect").kind, PreviewKind::Binary);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn pdf_header_and_tail_are_bounded() {
    let root = root("pdf");
    let pdf = root.join("doc.pdf");
    fs::write(&pdf, b"%PDF-1.5\n1 0 obj\n%%EOF\n").expect("pdf");
    let inspector = Previewer;
    let preview = inspector.inspect(&pdf, 32).expect("inspect");
    assert_eq!(preview.kind, PreviewKind::Pdf);
    assert!(preview.bytes_read <= 64 * 1024);
    assert!(Previewer::pdf_tail(&pdf, 32).expect("tail"));
    let _ = fs::remove_dir_all(&root);
}
