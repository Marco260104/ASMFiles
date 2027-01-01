use std::ffi::OsString;
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use crate::{FsError, FsResult};

/// Normalizes user input lexically and rejects names that cannot be represented safely.
pub struct PathGuard;

impl PathGuard {
    pub fn validate_name(name: &str) -> FsResult<&str> {
        if name.is_empty() || name == "." || name == ".." || name.len() > 255 {
            return Err(FsError::InvalidName(name.to_owned()));
        }
        if name.contains(['\0', '/', '\\']) {
            return Err(FsError::InvalidName(name.to_owned()));
        }
        if cfg!(windows) {
            let upper = name.to_ascii_uppercase();
            let reserved = upper == "CON" || upper == "PRN" || upper == "AUX" || upper == "NUL"
                || (upper.len() == 4 && (&upper[..3] == "COM" || &upper[..3] == "LPT") && upper.as_bytes()[3].is_ascii_digit());
            if reserved || name.ends_with(' ') || name.ends_with('.') || name.contains(['<', '>', ':', '"', '|', '?', '*']) {
                return Err(FsError::InvalidName(name.to_owned()));
            }
        }
        Ok(name)
    }

    pub fn normalize(path: &Path) -> FsResult<PathBuf> {
        let mut output = PathBuf::new();
        for raw in path.components() {
            match raw {
                Component::Prefix(_) | Component::RootDir => output.push(raw.as_os_str()),
                Component::CurDir => {}
                Component::ParentDir => {
                    if !output.pop() {
                        return Err(FsError::UnsafeDestination(path.to_path_buf()));
                    }
                }
                Component::Normal(part) => output.push(part),
            }
        }
        if output.as_os_str().is_empty() {
            return Err(FsError::UnsafeDestination(path.to_path_buf()));
        }
        Ok(output)
    }

    /// Resolves symlinks in the existing prefix, then verifies that the final path stays below root.
    pub fn ensure_within(root: &Path, candidate: &Path) -> FsResult<PathBuf> {
        let root = root.canonicalize().map_err(|e| FsError::from_io(root, e))?;
        let candidate = Self::normalize(candidate)?;
        let existing = candidate.ancestors().find(|p| p.exists()).unwrap_or(&candidate);
        let resolved_prefix = existing.canonicalize().map_err(|e| FsError::from_io(existing, e))?;
        if !resolved_prefix.starts_with(&root) {
            return Err(FsError::UnsafeDestination(candidate));
        }
        Ok(candidate)
    }

    pub fn atomic_temp_path(destination: &Path) -> FsResult<PathBuf> {
        let parent = destination.parent().ok_or_else(|| FsError::UnsafeDestination(destination.to_path_buf()))?;
        let stem = destination.file_name().ok_or_else(|| FsError::UnsafeDestination(destination.to_path_buf()))?;
        let nonce = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos();
        let mut name = OsString::from(".");
        name.push(stem);
        name.push(format!(".asmfiles.{}.{}.tmp", std::process::id(), nonce));
        Ok(parent.join(name))
    }

    pub fn is_hidden(path: &Path) -> bool {
        let named = path.file_name().map(|n| n.to_string_lossy().starts_with('.')).unwrap_or(false);
        if named {
            return true;
        }
        #[cfg(windows)]
        {
            use std::os::windows::fs::MetadataExt;
            const FILE_ATTRIBUTE_HIDDEN: u32 = 0x2;
            fs::symlink_metadata(path)
                .map(|m| m.file_attributes() & FILE_ATTRIBUTE_HIDDEN != 0)
                .unwrap_or(false)
        }
        #[cfg(not(windows))]
        {
            false
        }
    }
}

pub fn normalize_user_path(path: &Path) -> FsResult<PathBuf> {
    PathGuard::normalize(path)
}
