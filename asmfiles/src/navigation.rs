use std::path::{Path, PathBuf};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Tab {
    pub path: PathBuf,
    pub history: Vec<PathBuf>,
    pub cursor: usize,
}

impl Tab {
    pub fn new(path: PathBuf) -> Self {
        Self { path: path.clone(), history: vec![path], cursor: 0 }
    }

    pub fn navigate(&mut self, path: PathBuf) {
        if self.history.get(self.cursor) == Some(&path) {
            return;
        }
        self.history.truncate(self.cursor + 1);
        self.history.push(path.clone());
        self.cursor += 1;
        self.path = path;
    }

    pub fn back(&mut self) -> Option<PathBuf> {
        if self.cursor == 0 { return None; }
        self.cursor -= 1;
        self.path = self.history[self.cursor].clone();
        Some(self.path.clone())
    }

    pub fn forward(&mut self) -> Option<PathBuf> {
        if self.cursor + 1 >= self.history.len() { return None; }
        self.cursor += 1;
        self.path = self.history[self.cursor].clone();
        Some(self.path.clone())
    }

    pub fn breadcrumbs(&self) -> Vec<PathBuf> {
        let mut crumbs = Vec::new();
        let mut current = Some(self.path.as_path());
        while let Some(path) = current {
            if path.as_os_str().is_empty() { break; }
            crumbs.push(path.to_path_buf());
            current = path.parent();
        }
        crumbs.reverse();
        crumbs
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExplorerState {
    pub tabs: Vec<Tab>,
    pub active: usize,
    pub split: bool,
}

impl ExplorerState {
    pub fn new(path: PathBuf) -> Self {
        Self { tabs: vec![Tab::new(path)], active: 0, split: false }
    }

    pub fn active_tab(&self) -> &Tab {
        &self.tabs[self.active]
    }

    pub fn add_tab(&mut self, path: PathBuf) -> usize {
        self.tabs.push(Tab::new(path));
        self.active = self.tabs.len() - 1;
        self.active
    }

    pub fn close_tab(&mut self, index: usize) -> bool {
        if self.tabs.len() <= 1 || index >= self.tabs.len() { return false; }
        self.tabs.remove(index);
        self.active = self.active.min(self.tabs.len() - 1);
        true
    }

    pub fn toggle_split(&mut self) {
        self.split = !self.split;
    }
}

pub fn breadcrumb_label(path: &Path) -> String {
    path.file_name().map(|name| name.to_string_lossy().into_owned()).unwrap_or_else(|| path.display().to_string())
}
