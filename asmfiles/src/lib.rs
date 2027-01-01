//! ASMFiles: a bounded, non-panicking filesystem explorer library.

pub mod error;
pub mod contracts;
pub mod cache;
pub mod path_guard;
pub mod reader;
pub mod mutator;
pub mod search;
pub mod sort;
pub mod preview;
pub mod navigation;
pub mod session;
pub mod keymap;
pub mod ui;
pub mod metrics;
pub mod identity;
pub mod bridge;
#[cfg(feature = "egui")]
pub mod gui;
#[cfg(feature = "egui")]
pub mod theme;
#[cfg(windows)]
pub mod win32;

pub use contracts::{CancellationToken, Entry, EntryKind, EntrySorter, FileSystem, PreviewInspector, PreviewKind, Previewer};
pub use error::{FsError, FsResult};
pub use path_guard::{PathGuard, normalize_user_path};
pub use reader::{Page, Reader};
pub use mutator::{MutationReport, Mutator};
pub use cache::{CacheStats, EntryCache};
pub use search::{SearchOptions, search};
pub use sort::{NaturalSorter, SortField, natural_cmp};
pub use preview::{Preview, hex_dump};
pub use navigation::{ExplorerState, Tab, breadcrumb_label};
pub use keymap::{Command, COMMANDS, filter as filter_commands, shortcut};
pub use ui::{Dialog, UiModel, ViewMode};
pub use bridge::{HeadlessBus, MutationRequest, UiEvent, UiRequest, Worker};
