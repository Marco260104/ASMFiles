use std::fs::{self, FileType};
use std::path::{Path, PathBuf};
use std::time::SystemTime;

use crate::contracts::{CancellationToken, Entry, EntryKind, FileSystem};
use crate::{FsError, FsResult};

#[derive(Debug, Clone)]
pub struct Reader {
    pub page_size: usize,
    pub max_entries: usize,
}

impl Default for Reader {
    fn default() -> Self {
        Self { page_size: 256, max_entries: 100_000 }
    }
}

#[derive(Debug, Clone)]
pub struct Page {
    pub entries: Vec<Entry>,
    pub next: Option<usize>,
}

impl Reader {
    pub fn new(page_size: usize, max_entries: usize) -> Self {
        Self { page_size: page_size.max(1), max_entries: max_entries.max(1) }
    }

    /// Reads one bounded page. The directory is never collected into an unbounded Vec.
    pub fn page(&self, path: &Path, offset: usize, cancel: &CancellationToken) -> FsResult<Page> {
        cancel.check()?;
        let mut entries = Vec::with_capacity(self.page_size.min(self.max_entries));
        let iter = fs::read_dir(path).map_err(|e| FsError::from_io(path, e))?;
        let mut emitted = 0usize;
        for (index, result) in iter.enumerate() {
            cancel.check()?;
            let item = result.map_err(|e| FsError::from_io(path, e))?;
            if index >= offset && emitted < self.page_size {
                if index >= self.max_entries {
                    return Err(FsError::LimitExceeded { operation: "directory read", limit: self.max_entries });
                }
                entries.push(self.describe(item.path()));
                emitted += 1;
            }
            if emitted == self.page_size {
                let next = index + 1;
                return Ok(Page { entries, next: Some(next) });
            }
        }
        Ok(Page { entries, next: None })
    }

    pub fn describe(&self, path: PathBuf) -> Entry {
        let metadata = fs::symlink_metadata(&path);
        let file_type = metadata.as_ref().ok().map(|m| m.file_type());
        let kind = classify(&path, file_type);
        let name = path.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let extension = path.extension().map(|e| e.to_string_lossy().to_ascii_lowercase());
        let (size, modified) = metadata.as_ref().ok().map(|m| (m.len(), m.modified().ok())).unwrap_or((0, None));
        Entry {
            path: path.clone(),
            kind,
            hidden: crate::path_guard::PathGuard::is_hidden(&path),
            name,
            size,
            modified: modified.or(None::<SystemTime>),
            extension,
        }
    }

    pub fn collect(&self, path: &Path, cancel: &CancellationToken) -> FsResult<Vec<Entry>> {
        let mut output = Vec::new();
        let mut offset = 0usize;
        loop {
            let page = self.page(path, offset, cancel)?;
            output.extend(page.entries);
            match page.next {
                Some(next) => offset = next,
                None => return Ok(output),
            }
        }
    }
}

fn classify(path: &Path, file_type: Option<FileType>) -> EntryKind {
    match file_type {
        Some(kind) if kind.is_symlink() => {
            if fs::metadata(path).is_ok() { EntryKind::Symlink } else { EntryKind::BrokenSymlink }
        }
        Some(kind) if kind.is_dir() => EntryKind::Directory,
        Some(kind) if kind.is_file() => EntryKind::File,
        Some(_) => EntryKind::Other,
        None => EntryKind::Other,
    }
}

impl FileSystem for Reader {
    fn list(&self, path: &Path, limit: usize, cancel: &CancellationToken) -> FsResult<Vec<Entry>> {
        let capped = Self::new(self.page_size.min(limit.max(1)), limit.max(1));
        capped.collect(path, cancel)
    }

    fn metadata(&self, path: &Path) -> FsResult<Entry> {
        fs::symlink_metadata(path).map_err(|e| FsError::from_io(path, e))?;
        Ok(self.describe(path.to_path_buf()))
    }
}
