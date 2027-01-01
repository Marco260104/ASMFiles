use std::fs::{self, File};
use std::io::{Read, Seek, SeekFrom};
use std::path::Path;

use crate::{FsError, FsResult, PreviewKind, Previewer};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Preview {
    pub kind: PreviewKind,
    pub bytes_read: usize,
    pub note: String,
}

impl Previewer {
    /// Inspects only bounded header bytes; source files are opened read-only and never materialized in full.
    pub fn inspect(&self, path: &Path, max_bytes: usize) -> FsResult<Preview> {
        let limit = max_bytes.clamp(16, 64 * 1024);
        let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
        if metadata.is_dir() {
            return Ok(Preview { kind: PreviewKind::Directory, bytes_read: 0, note: "directory listing metadata".to_owned() });
        }
        let mut file = File::open(path).map_err(|e| FsError::from_io(path, e))?;
        let mut header = vec![0u8; limit.min(metadata.len() as usize)];
        file.read_exact(&mut header).map_err(|e| FsError::from_io(path, e))?;
        let mut kind = classify_header(path, &header);
        if kind == PreviewKind::Pdf && (metadata.len() < 8 || !Self::pdf_tail(path, limit)?) {
            kind = PreviewKind::CorruptPdf;
        }
        Ok(Preview { kind, bytes_read: header.len(), note: preview_note(kind) })
    }

    pub fn pdf_tail(path: &Path, max_bytes: usize) -> FsResult<bool> {
        let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
        if metadata.len() < 5 { return Ok(false); }
        let mut file = File::open(path).map_err(|e| FsError::from_io(path, e))?;
        let span = (max_bytes.clamp(16, 64 * 1024) as u64).min(metadata.len());
        file.seek(SeekFrom::End(-(span as i64))).map_err(|e| FsError::from_io(path, e))?;
        let mut tail = vec![0u8; span as usize];
        file.read_exact(&mut tail).map_err(|e| FsError::from_io(path, e))?;
        Ok(tail.windows(5).any(|window| window == b"%%EOF"))
    }
}

pub fn hex_dump(bytes: &[u8], max_bytes: usize) -> String {
    let mut output = String::new();
    for chunk in bytes.chunks(16).take(max_bytes / 16 + 1) {
        for byte in chunk {
            output.push_str(&format!("{byte:02x} "));
        }
        output.push('\n');
    }
    output
}

fn classify_header(path: &Path, header: &[u8]) -> PreviewKind {
    if header.starts_with(b"%PDF-") {
        return PreviewKind::Pdf;
    }
    if path.extension().is_some_and(|ext| ext.eq_ignore_ascii_case("pdf")) {
        return PreviewKind::CorruptPdf;
    }
    if header.starts_with(b"%PDF-") && header.len() < 8 { return PreviewKind::CorruptPdf; }
    if header.starts_with(b"<!DOCTYPE html") || header.starts_with(b"<html") {
        return PreviewKind::Binary;
    }
    if header.iter().all(|byte| *byte == 0 || *byte >= 0x20 || *byte == b'\n' || *byte == b'\r' || *byte == b'\t') {
        PreviewKind::Text
    } else {
        PreviewKind::Binary
    }
}

fn preview_note(kind: PreviewKind) -> String {
    match kind {
        PreviewKind::Text => "UTF-8/ASCII text preview".to_owned(),
        PreviewKind::Hex => "hex preview".to_owned(),
        PreviewKind::Pdf => "PDF header and bounded EOF marker verified".to_owned(),
        PreviewKind::CorruptPdf => "PDF payload is truncated, malformed, or lacks a PDF header/EOF marker".to_owned(),
        PreviewKind::Binary => "binary or HTML payload; use hex view".to_owned(),
        PreviewKind::Directory => "directory".to_owned(),
    }
}
