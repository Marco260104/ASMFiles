use std::path::Path;

use crate::{Entry, ExplorerState, FsResult, Reader, SortField, NaturalSorter, EntrySorter, Previewer, session};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ViewMode {
    Tree,
    Details,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Dialog {
    None,
    Search,
    Rename,
    Conflict,
    ConfirmTrash,
    Metadata,
}

#[derive(Debug, Clone)]
pub struct UiModel {
    pub state: ExplorerState,
    pub view: ViewMode,
    pub dialog: Dialog,
    pub show_hidden: bool,
    pub filter: String,
    pub selected: Option<usize>,
    pub inline_rename: bool,
    pub sort_field: SortField,
    pub sort_descending: bool,
}

impl UiModel {
    pub fn new(path: std::path::PathBuf) -> Self {
        Self { state: ExplorerState::new(path), view: ViewMode::Details, dialog: Dialog::None, show_hidden: false, filter: String::new(), selected: None, inline_rename: false, sort_field: SortField::Name, sort_descending: false }
    }

    pub fn visible_entries(&self, entries: &mut Vec<Entry>) {
        entries.retain(|entry| self.show_hidden || !entry.hidden);
        if !self.filter.is_empty() {
            entries.retain(|entry| entry.name.to_ascii_lowercase().contains(&self.filter.to_ascii_lowercase()));
        }
        NaturalSorter { field: self.sort_field, descending: self.sort_descending }.sort(entries);
    }

    pub fn render_text(&self, entries: &[Entry]) -> String {
        let mut output = format!("{}\n", self.state.active_tab().path.display());
        output.push_str(&self.state.active_tab().breadcrumbs().iter().map(|p| p.display().to_string()).collect::<Vec<_>>().join(" > "));
        output.push('\n');
        for (index, entry) in entries.iter().enumerate() {
            let marker = if self.selected == Some(index) { ">" } else { " " };
            output.push_str(&format!("{marker} [{}] {} ({})\n", match entry.kind { crate::EntryKind::Directory => "dir", crate::EntryKind::BrokenSymlink => "!", _ => "file" }, entry.name, entry.size));
        }
        if self.dialog != Dialog::None { output.push_str(&format!("dialog: {:?}\n", self.dialog)); }
        output
    }

    pub fn open_dir(&mut self, path: &Path) -> FsResult<Vec<Entry>> {
        let entries = Reader::default().collect(path, &crate::CancellationToken::new())?;
        self.state.tabs[self.state.active].navigate(path.to_path_buf());
        self.selected = None;
        Ok(entries)
    }

    pub fn preview(&self, path: &Path) -> FsResult<crate::Preview> {
        Previewer.inspect(path, 4096)
    }

    pub fn save_session(&self, path: &Path) -> FsResult<()> {
        session::persist(&self.state, path)
    }
}
