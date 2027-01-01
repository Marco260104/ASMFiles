use std::fs;
use std::path::Path;
use std::collections::HashSet;

use crate::{CancellationToken, Entry, FsError, FsResult, PathGuard, Reader};

#[derive(Debug, Clone)]
pub struct SearchOptions {
    pub include_hidden: bool,
    pub max_entries: usize,
    pub max_depth: usize,
}

impl Default for SearchOptions {
    fn default() -> Self {
        Self { include_hidden: false, max_entries: 20_000, max_depth: 64 }
    }
}

pub fn search(root: &Path, query: &str, options: &SearchOptions, cancel: &CancellationToken) -> FsResult<Vec<Entry>> {
    let query = query.to_ascii_lowercase();
    let reader = Reader::default();
    let mut matches = Vec::new();
    let mut visited = 0usize;
    let mut stack = vec![(root.to_path_buf(), 0usize)];
    let mut seen: HashSet<crate::identity::FileIdentity> = HashSet::new();
    while let Some((directory, depth)) = stack.pop() {
        cancel.check()?;
        if let Ok(icon) = crate::identity::identity_of(&directory) {
            if seen.contains(&icon) { continue; }
            seen.insert(icon);
        }
        for entry in reader.collect(&directory, cancel)? {
            visited += 1;
            if visited > options.max_entries {
                return Err(FsError::LimitExceeded { operation: "recursive search", limit: options.max_entries });
            }
            if !options.include_hidden && (entry.hidden || PathGuard::is_hidden(&entry.path)) {
                continue;
            }
            if entry.name.to_ascii_lowercase().contains(&query) {
                matches.push(entry.clone());
                if matches.len() >= options.max_entries {
                    return Ok(matches);
                }
            }
            if entry.kind == crate::EntryKind::Directory && depth < options.max_depth {
                stack.push((entry.path, depth + 1));
            }
        }
    }
    Ok(matches)
}

pub fn refresh(path: &Path, cache: &crate::EntryCache, cancel: &CancellationToken) -> FsResult<Vec<Entry>> {
    if let Some(value) = cache.get(&path.to_path_buf()) {
        return Ok(value);
    }
    let entries = Reader::default().collect(path, cancel)?;
    cache.put(path.to_path_buf(), entries.clone());
    Ok(entries)
}

pub fn entries_in(path: &Path) -> FsResult<Vec<Entry>> {
    let _ = fs::metadata(path).map_err(|e| FsError::from_io(path, e))?;
    Reader::default().collect(path, &CancellationToken::new())
}
