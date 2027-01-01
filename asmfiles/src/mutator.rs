use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};

use crate::{FsError, FsResult, PathGuard};

#[derive(Debug, Clone)]
pub struct MutationReport {
    pub bytes_copied: u64,
    pub atomic_writes: u64,
    pub rollback: bool,
}

#[derive(Debug, Clone, Copy, Default)]
pub struct Mutator;

impl Mutator {
    pub fn create_dir(parent: &Path, name: &str) -> FsResult<PathBuf> {
        PathGuard::validate_name(name)?;
        let mut path = parent.to_path_buf();
        path.push(name);
        fs::create_dir(&path).map_err(|e| FsError::from_io(&path, e))?;
        Ok(path)
    }

    /// Writes through a sibling temp file. Existing content is replaced only after flush/sync/rename.
    pub fn atomic_write(destination: &Path, bytes: &[u8]) -> FsResult<u64> {
        let temp = PathGuard::atomic_temp_path(destination)?;
        let result = (|| {
            let mut file = OpenOptions::new().write(true).create_new(true).open(&temp).map_err(|e| FsError::from_io(&temp, e))?;
            file.write_all(bytes).map_err(|e| FsError::from_io(&temp, e))?;
            file.flush().map_err(|e| FsError::from_io(&temp, e))?;
            file.sync_all().map_err(|e| FsError::from_io(&temp, e))?;
            drop(file);
            fs::rename(&temp, destination).map_err(|e| FsError::from_io(destination, e))?;
            Ok(bytes.len() as u64)
        })();
        if result.is_err() {
            let _ = fs::remove_file(&temp);
        }
        result
    }

    pub fn create_file(parent: &Path, name: &str, bytes: &[u8]) -> FsResult<PathBuf> {
        PathGuard::validate_name(name)?;
        let mut path = parent.to_path_buf();
        path.push(name);
        if path.exists() {
            return Err(FsError::UnsafeDestination(path));
        }
        Self::atomic_write(&path, bytes)?;
        Ok(path)
    }

    pub fn rename(source: &Path, destination: &Path) -> FsResult<MutationReport> {
        if destination.exists() {
            return Err(FsError::UnsafeDestination(destination.to_path_buf()));
        }
        fs::rename(source, destination).map_err(|e| FsError::from_io(source, e))?;
        Ok(MutationReport { bytes_copied: 0, atomic_writes: 0, rollback: false })
    }

    pub fn duplicate(source: &Path, destination: &Path) -> FsResult<MutationReport> {
        if destination.exists() {
            return Err(FsError::UnsafeDestination(destination.to_path_buf()));
        }
        Self::copy(source, destination)
    }

    pub fn copy(source: &Path, destination: &Path) -> FsResult<MutationReport> {
        if !source.is_file() {
            return Err(FsError::UnsafeDestination(source.to_path_buf()));
        }
        if destination.exists() {
            return Err(FsError::UnsafeDestination(destination.to_path_buf()));
        }
        let temp = PathGuard::atomic_temp_path(destination)?;
        let mut input = File::open(source).map_err(|e| FsError::from_io(source, e))?;
        let mut output = OpenOptions::new().write(true).create_new(true).open(&temp).map_err(|e| FsError::from_io(&temp, e))?;
        let mut buffer = [0u8; 64 * 1024];
        let mut copied = 0u64;
        let operation = (|| {
            loop {
                let read = input.read(&mut buffer).map_err(|e| FsError::from_io(source, e))?;
                if read == 0 {
                    break;
                }
                output.write_all(&buffer[..read]).map_err(|e| FsError::from_io(&temp, e))?;
                copied += read as u64;
            }
            output.flush().map_err(|e| FsError::from_io(&temp, e))?;
            output.sync_all().map_err(|e| FsError::from_io(&temp, e))?;
            drop(output);
            fs::rename(&temp, destination).map_err(|e| FsError::from_io(destination, e))?;
            Ok(MutationReport { bytes_copied: copied, atomic_writes: 1, rollback: false })
        })();
        if operation.is_err() {
            let _ = fs::remove_file(&temp);
        }
        operation
    }

    pub fn move_entry(source: &Path, destination: &Path) -> FsResult<MutationReport> {
        if destination.exists() {
            return Err(FsError::UnsafeDestination(destination.to_path_buf()));
        }
        match fs::rename(source, destination) {
            Ok(()) => Ok(MutationReport { bytes_copied: 0, atomic_writes: 0, rollback: false }),
            Err(error) if is_cross_device(&error) => {
                let report = Self::copy(source, destination)?;
                if let Err(error) = fs::remove_file(source) {
                    let _ = fs::remove_file(destination);
                    return Err(FsError::from_io(source, error));
                }
                Ok(MutationReport { rollback: false, ..report })
            }
            Err(error) => Err(FsError::from_io(source, error)),
        }
    }

    /// Moves an entry into a quarantine/trash directory; never silently deletes user data.
    pub fn trash(source: &Path, trash_dir: &Path) -> FsResult<PathBuf> {
        if !trash_dir.exists() {
            Self::create_dir(trash_dir.parent().ok_or_else(|| FsError::UnsafeDestination(trash_dir.to_path_buf()))?, trash_dir.file_name().and_then(|n| n.to_str()).unwrap_or("trash"))?;
        }
        let name = source.file_name().ok_or_else(|| FsError::UnsafeDestination(source.to_path_buf()))?;
        let destination = trash_dir.join(name);
        Self::move_entry(source, &destination)?;
        Ok(destination)
    }

    /// Removes an otherwise-contained file after a rollback. Kept private to the module's transaction boundary.
    #[allow(dead_code)]
    fn rollback_temp(path: &Path) {
        let _ = fs::remove_file(path);
    }
}

fn is_cross_device(error: &io::Error) -> bool {
    cfg!(windows) && error.raw_os_error() == Some(17) || error.kind() == io::ErrorKind::CrossesDevices
}
