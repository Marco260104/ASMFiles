use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::SystemTime;

use crate::{FsResult, PathGuard};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EntryKind {
    File,
    Directory,
    Symlink,
    BrokenSymlink,
    Other,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PreviewKind {
    Text,
    Hex,
    Pdf,
    CorruptPdf,
    Binary,
    Directory,
}

#[derive(Debug, Clone)]
pub struct Entry {
    pub path: std::path::PathBuf,
    pub kind: EntryKind,
    pub name: String,
    pub size: u64,
    pub modified: Option<SystemTime>,
    pub hidden: bool,
    pub extension: Option<String>,
}

/// Cooperative cancellation shared by I/O workers and UI actions.
#[derive(Debug, Clone, Default)]
pub struct CancellationToken(Arc<AtomicBool>);

impl CancellationToken {
    pub fn new() -> Self {
        Self(Arc::new(AtomicBool::new(false)))
    }

    pub fn check(&self) -> FsResult<()> {
        if self.0.load(Ordering::Relaxed) {
            Err(crate::FsError::Cancelled)
        } else {
            Ok(())
        }
    }

    pub fn is_cancelled(&self) -> bool {
        self.0.load(Ordering::Relaxed)
    }

    pub fn cancel(&self) {
        self.0.store(true, Ordering::Relaxed);
    }
}

/// Minimal filesystem seam. Implementations must return typed failures and never panic on caller paths.
pub trait FileSystem {
    fn list(&self, path: &Path, limit: usize, cancel: &CancellationToken) -> FsResult<Vec<Entry>>;
    fn metadata(&self, path: &Path) -> FsResult<Entry>;
}

#[derive(Debug, Default, Clone, Copy)]
pub struct Previewer;

pub trait PreviewInspector {
    fn inspect(&self, path: &Path, max_bytes: usize) -> FsResult<PreviewKind>;
}

pub trait EntrySorter {
    fn sort(&self, entries: &mut [Entry]);
}

pub fn path_guard_available(path: &Path) -> FsResult<bool> {
    PathGuard::normalize(path).map(|p| !p.as_os_str().is_empty())
}
