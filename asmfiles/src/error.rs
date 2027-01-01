use std::fmt;
use std::io;
use std::path::PathBuf;

/// Typed failures returned to the UI instead of allowing user paths to panic.
#[derive(Debug)]
pub enum FsError {
    Io { path: PathBuf, kind: io::ErrorKind, message: String },
    InvalidName(String),
    SymlinkLoop(PathBuf),
    NotFound(PathBuf),
    PermissionDenied(PathBuf),
    Cancelled,
    LimitExceeded { operation: &'static str, limit: usize },
    UnsafeDestination(PathBuf),
    CrossDevice(PathBuf, PathBuf),
    CorruptPayload { path: PathBuf, reason: String },
    Transaction(String),
}

pub type FsResult<T> = Result<T, FsError>;

impl FsError {
    pub fn from_io(path: impl Into<PathBuf>, error: io::Error) -> Self {
        let path = path.into();
        match error.kind() {
            io::ErrorKind::NotFound => Self::NotFound(path),
            io::ErrorKind::PermissionDenied => Self::PermissionDenied(path),
            kind => Self::Io { path, kind, message: error.to_string() },
        }
    }

    pub fn kind(&self) -> &'static str {
        match self {
            Self::Io { .. } => "io",
            Self::InvalidName(_) => "invalid-name",
            Self::SymlinkLoop(_) => "symlink-loop",
            Self::NotFound(_) => "not-found",
            Self::PermissionDenied(_) => "permission-denied",
            Self::Cancelled => "cancelled",
            Self::LimitExceeded { .. } => "limit-exceeded",
            Self::UnsafeDestination(_) => "unsafe-destination",
            Self::CrossDevice(_, _) => "cross-device",
            Self::CorruptPayload { .. } => "corrupt-payload",
            Self::Transaction(_) => "transaction",
        }
    }
}

impl fmt::Display for FsError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { path, kind, message } => write!(f, "{kind:?} at {}: {message}", path.display()),
            Self::InvalidName(name) => write!(f, "invalid file name: {name}"),
            Self::SymlinkLoop(path) => write!(f, "symlink loop at {}", path.display()),
            Self::NotFound(path) => write!(f, "not found: {}", path.display()),
            Self::PermissionDenied(path) => write!(f, "permission denied: {}", path.display()),
            Self::Cancelled => f.write_str("operation cancelled"),
            Self::LimitExceeded { operation, limit } => write!(f, "{operation} exceeded limit of {limit}"),
            Self::UnsafeDestination(path) => write!(f, "unsafe destination: {}", path.display()),
            Self::CrossDevice(from, to) => write!(f, "cross-device move from {} to {}", from.display(), to.display()),
            Self::CorruptPayload { path, reason } => write!(f, "invalid payload {}: {reason}", path.display()),
            Self::Transaction(message) => write!(f, "transaction failed: {message}"),
        }
    }
}

impl std::error::Error for FsError {}
