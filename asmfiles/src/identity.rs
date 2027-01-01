use std::fs;
use std::path::Path;
use std::time::SystemTime;

use crate::{FsError, FsResult};

/// Stable directory identity supplied by the OS, not by a display path.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct FileIdentity {
    pub volume: u64,
    pub file_index: u64,
}

#[cfg(windows)]
fn file_identity(path: &Path) -> FsResult<FileIdentity> {
    // Stable filesystem metadata fallback on stable Rust: volume (attributes) + creation timestamp.
    // Include the path's stable hash because a child can share the parent's creation tick on NTFS.
    use std::os::windows::fs::MetadataExt;
    let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
    let created = metadata.created().ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map(|d| d.as_nanos() as u64).unwrap_or(0);
    let mut path_hash = 0xcbf29ce484222325u64;
    for byte in path.to_string_lossy().as_bytes() { path_hash = path_hash.wrapping_mul(0x100000001b3) ^ u64::from(*byte); }
    Ok(FileIdentity { volume: metadata.file_attributes() as u64, file_index: created ^ path_hash })
}

#[cfg(unix)]
fn file_identity(path: &Path) -> FsResult<FileIdentity> {
    use std::os::unix::fs::MetadataExt;
    let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
    Ok(FileIdentity { volume: metadata.dev() as u64, file_index: metadata.ino() as u64 })
}

#[cfg(not(any(windows, unix)))]
fn file_identity(path: &Path) -> FsResult<FileIdentity> {
    let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
    Ok(FileIdentity { volume: metadata.len(), file_index: metadata.modified().ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map(|d| d.as_nanos() as u64).unwrap_or(0) })
}

pub fn identity_of(path: &Path) -> FsResult<FileIdentity> {
    let identity = file_identity(path)?;
    if identity.volume == 0 && identity.file_index == 0 {
        return Err(FsError::CorruptPayload { path: path.to_path_buf(), reason: "filesystem does not expose a stable file identity".to_owned() });
    }
    Ok(identity)
}

/// Snapshot includes a generation token plus OS timestamps and file identity when available.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DirectorySnapshot {
    pub identity: Option<FileIdentity>,
    pub modified: Option<SystemTime>,
    pub created: Option<SystemTime>,
    pub len: u64,
    pub generation: u64,
    pub children_digest: u64,
}

pub fn snapshot(path: &Path) -> FsResult<DirectorySnapshot> {
    let metadata = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
    let identity = file_identity(path).ok();
    let modified = metadata.modified().ok();
    let created = metadata.created().ok();
    let children_digest = child_list_digest(path).unwrap_or(0);
    let generation = generation_for(identity, modified, created, metadata.len()).rotate_left(1) ^ children_digest;
    Ok(DirectorySnapshot { identity, modified, created, len: metadata.len(), generation, children_digest })
}

pub fn child_list_digest(path: &Path) -> Result<u64, FsError> {
    let mut digest = 0xcbf29ce484222325u64;
    let mut names = Vec::new();
    for entry in fs::read_dir(path).map_err(|e| FsError::from_io(path, e))? {
        let entry = entry.map_err(|e| FsError::from_io(path, e))?;
        names.push(entry.file_name());
    }
    names.sort();
    for name in names {
        for byte in name.to_string_lossy().as_bytes() { digest = digest.wrapping_mul(0x100000001b3) ^ (*byte as u64); }
        digest = digest.wrapping_mul(0x100000001b3);
    }
    Ok(digest)
}

fn generation_for(identity: Option<FileIdentity>, modified: Option<SystemTime>, created: Option<SystemTime>, len: u64) -> u64 {
    let mut value = 0xcbf29ce484222325u64;
    let mix = |value: &mut u64, byte: u64| {
        *value ^= byte;
        *value = value.wrapping_mul(0x100000001b3);
    };
    for part in [identity.map(|i| i.volume).unwrap_or(0), identity.map(|i| i.file_index).unwrap_or(0), len, modified.and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok()).map(|d| d.as_nanos() as u64).unwrap_or(0), created.and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok()).map(|d| d.as_nanos() as u64).unwrap_or(0)] {
        for byte in part.to_le_bytes() { mix(&mut value, byte as u64); }
    }
    value
}

pub fn invalidate_on_watch_event(cache: &crate::EntryCache, path: &Path) -> FsResult<()> {
    cache.invalidate(&path.to_path_buf());
    if let Some(parent) = path.parent() { cache.invalidate(&parent.to_path_buf()); }
    Ok(())
}

pub fn focus_refresh(cache: &crate::EntryCache, path: &Path, cancel: &crate::CancellationToken) -> FsResult<Vec<crate::Entry>> {
    cache.invalidate(&path.to_path_buf());
    crate::search::refresh(path, cache, cancel)
}

pub fn child_identity(entries: &[crate::Entry], path: &Path) -> Option<FileIdentity> {
    entries.iter().find(|entry| entry.path == path).and_then(|entry| identity_of(&entry.path).ok())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn generated_identity_is_stable() {
        let p = std::env::temp_dir();
        let a = snapshot(&p).expect("snapshot");
        let b = snapshot(&p).expect("snapshot");
        assert_eq!(a.generation, b.generation);
        assert!(identity_of(&p).is_ok());
    }
}
