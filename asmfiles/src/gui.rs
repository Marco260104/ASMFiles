use std::path::PathBuf;

use eframe::egui;
use egui::{CentralPanel, Context, SidePanel, TopBottomPanel};

use crate::bridge::{HeadlessBus, MutationRequest, UiEvent, UiRequest};
use crate::keymap::Command;
use crate::{Dialog, Entry, UiModel, ViewMode};

pub struct ExplorerApp {
    model: UiModel,
    entries: Vec<Entry>,
    bus: HeadlessBus,
    request_id: u64,
    status: String,
    search_query: String,
    preview: Option<crate::Preview>,
    action_name: String,
    last_frame: std::time::Instant,
}

impl ExplorerApp {
    pub fn new(path: PathBuf) -> Self {
        let mut app = Self { model: UiModel::new(path.clone()), entries: Vec::new(), bus: HeadlessBus::new(), request_id: 0, status: String::from("ready"), search_query: String::new(), preview: None, action_name: String::new(), last_frame: std::time::Instant::now() };
        let id = app.next_id();
        app.request(UiRequest::List { path, request_id: id });
        app
    }

    fn next_id(&mut self) -> u64 { self.request_id += 1; self.request_id }

    fn request(&mut self, request: UiRequest) {
        let _ = self.bus.worker.send(request);
    }

    fn drain_events(&mut self) {
        for event in self.bus.receive() {
            match event {
                UiEvent::Listed { path, result, .. } => match result {
                    Ok(entries) => { self.entries = entries; self.model.state.tabs[self.model.state.active].path = path; self.status = "listed".to_owned(); }
                    Err(error) => self.status = error.to_string(),
                },
                UiEvent::Previewed { result, .. } => match result { Ok(preview) => self.preview = Some(preview), Err(error) => self.status = error.to_string() },
                UiEvent::Found { result, .. } => match result { Ok(entries) => { self.entries = entries; self.status = "search complete".to_owned(); }, Err(error) => self.status = error.to_string() },
                UiEvent::Mutated { operation, result } => match result { Ok(path) => { self.status = format!("{operation}: {}", path.display()); let path = self.model.state.active_tab().path.clone(); let request_id = self.next_id(); self.request(UiRequest::List { path, request_id }); }, Err(error) => self.status = error.to_string() },
                UiEvent::Failed(message) => self.status = message,
            }
        }
    }

    fn open(&mut self, path: PathBuf) {
        let request_id = self.next_id();
        self.request(UiRequest::List { path, request_id });
    }

    fn preview_selected(&mut self) {
        if let Some(entry) = self.model.selected.and_then(|index| self.entries.get(index)) {
            let path = entry.path.clone();
            let request_id = self.next_id();
            self.request(UiRequest::Preview { path, request_id });
        }
    }

    fn apply_command(&mut self, command: Command) {
        match command {
            Command::Back => if let Some(path) = self.model.state.tabs[self.model.state.active].back() { self.open(path); },
            Command::Forward => if let Some(path) = self.model.state.tabs[self.model.state.active].forward() { self.open(path); },
            Command::Refresh => { self.model.state.tabs[self.model.state.active].path = self.model.state.active_tab().path.clone(); self.open(self.model.state.active_tab().path.clone()); },
            Command::NewTab => { let path = self.model.state.active_tab().path.clone(); self.model.state.add_tab(path.clone()); self.open(path); },
            Command::Search => self.model.dialog = Dialog::Search,
            Command::CommandPalette => self.model.dialog = Dialog::None,
            Command::ToggleSplit => self.model.state.toggle_split(),
            Command::ToggleHidden => self.model.show_hidden = !self.model.show_hidden,
            Command::Copy | Command::Move | Command::Duplicate | Command::Rename | Command::Trash => self.model.dialog = Dialog::ConfirmTrash,
        }
    }

    fn show_dialog(&mut self, ctx: &Context) {
        if self.model.dialog == Dialog::None { return; }
        egui::Window::new("Action").show(ctx, |ui| {
            if self.model.dialog == Dialog::Search {
                ui.label("Recursive search term");
                ui.add(egui::TextEdit::singleline(&mut self.search_query).hint_text("name"));
                if ui.button("Run").clicked() {
                    let root = self.model.state.active_tab().path.clone();
                    let query = self.search_query.clone();
                    let request_id = self.next_id();
                    self.request(UiRequest::Search { root, query, options: crate::SearchOptions::default(), cancel: crate::CancellationToken::new(), request_id });
                    self.model.dialog = Dialog::None;
                }
                return;
            }
            ui.label("Name for create/rename; destination for copy/move/duplicate");
            ui.add(egui::TextEdit::singleline(&mut self.action_name).hint_text("name.txt"));
            if ui.button("Create file").clicked() && !self.action_name.is_empty() {
                self.request(UiRequest::Mutate { operation: MutationRequest::CreateFile { parent: self.model.state.active_tab().path.clone(), name: self.action_name.clone(), bytes: Vec::new() } });
                self.model.dialog = Dialog::None;
            }
            if ui.button("Create folder").clicked() && !self.action_name.is_empty() {
                self.request(UiRequest::Mutate { operation: MutationRequest::CreateDir { parent: self.model.state.active_tab().path.clone(), name: self.action_name.clone() } });
                self.model.dialog = Dialog::None;
            }
            let selected = self.model.selected.and_then(|index| self.entries.get(index)).cloned();
            if ui.button("Rename selected").clicked() && !self.action_name.is_empty() && selected.is_some() {
                let entry = selected.clone();
                if let Some(entry) = entry {
                    let mut destination = entry.path.clone();
                    destination.set_file_name(&self.action_name);
                    self.request(UiRequest::Mutate { operation: MutationRequest::Rename { source: entry.path.clone(), destination } });
                    self.model.dialog = Dialog::None;
                }
            }
            if ui.button("Duplicate selected").clicked() && !self.action_name.is_empty() && selected.is_some() {
                let entry = selected.clone();
                if let Some(entry) = entry {
                    let mut destination = self.model.state.active_tab().path.clone();
                    destination.push(&self.action_name);
                    self.request(UiRequest::Mutate { operation: MutationRequest::Duplicate { source: entry.path.clone(), destination } });
                    self.model.dialog = Dialog::None;
                }
            }
            if ui.button("Confirm trash selected").clicked() && selected.is_some() {
                let entry = selected.clone();
                if let Some(entry) = entry {
                    let trash_dir = self.model.state.active_tab().path.join(".trash");
                    self.request(UiRequest::Mutate { operation: MutationRequest::Trash { source: entry.path.clone(), trash_dir } });
                    self.model.dialog = Dialog::None;
                }
            }
            if ui.button("Close").clicked() { self.model.dialog = Dialog::None; }
        });
    }
}

impl eframe::App for ExplorerApp {
    fn update(&mut self, ctx: &Context, _frame: &mut eframe::Frame) {
        let now = std::time::Instant::now();
        let frame_elapsed = now.duration_since(self.last_frame);
        self.last_frame = now;
        crate::metrics::record_gui_frame(frame_elapsed);
        self.drain_events();
        ctx.request_repaint_after(std::time::Duration::from_millis(50));
        if ctx.input(|input| input.key_pressed(egui::Key::Escape)) { self.model.dialog = Dialog::None; }
        TopBottomPanel::top("toolbar").show(ctx, |ui| {
            ui.horizontal(|ui| {
                if ui.button("Back").clicked() { self.apply_command(Command::Back); }
                if ui.button("Forward").clicked() { self.apply_command(Command::Forward); }
                if ui.button("Refresh").clicked() { self.apply_command(Command::Refresh); }
                if ui.button("Search").clicked() { self.apply_command(Command::Search); }
                if ui.button("Split").clicked() { self.apply_command(Command::ToggleSplit); }
                if ui.button("New").clicked() { self.apply_command(Command::CommandPalette); }
                if ui.button("Actions").clicked() { self.model.dialog = Dialog::Rename; }
                ui.label(&self.status);
            });
        });
        let mut opened = None;
        SidePanel::left("tree").show(ctx, |ui| {
            ui.heading("ASMFiles");
            ui.label(self.model.state.active_tab().path.display().to_string());
            for crumb in self.model.state.active_tab().breadcrumbs() {
                if ui.link(crate::navigation::breadcrumb_label(&crumb)).clicked() { opened = Some(crumb); }
            }
            ui.separator();
            for (index, entry) in self.entries.iter().enumerate() {
                let label = format!("{} {}", if entry.kind == crate::EntryKind::Directory { "DIR" } else { "FILE" }, entry.name);
                if ui.selectable_label(self.model.selected == Some(index), label).clicked() {
                    self.model.selected = Some(index);
                    if entry.kind == crate::EntryKind::Directory { opened = Some(entry.path.clone()); }
                }
            }
        });
        if let Some(path) = opened { self.open(path); }
        TopBottomPanel::bottom("status").show(ctx, |ui| {
            ui.horizontal(|ui| { ui.label(format!("{} entries", self.entries.len())); if ui.button("View preview").clicked() { self.preview_selected(); } ; if let Some(preview) = &self.preview { ui.label(format!("{:?}", preview.kind)); } });
        });
        CentralPanel::default().show(ctx, |ui| {
            ui.horizontal(|ui| {
                if ui.selectable_label(self.model.view == ViewMode::Details, "Details").clicked() { self.model.view = ViewMode::Details; }
                if ui.selectable_label(self.model.view == ViewMode::Tree, "Tree").clicked() { self.model.view = ViewMode::Tree; }
                ui.add(egui::TextEdit::singleline(&mut self.model.filter).hint_text("filter"));
            });
            if self.model.dialog == Dialog::Search {
                ui.horizontal(|ui| { ui.label("Search"); ui.add(egui::TextEdit::singleline(&mut self.search_query).hint_text("name")); if ui.button("Run").clicked() { let root = self.model.state.active_tab().path.clone(); let query = self.search_query.clone(); let request_id = self.next_id(); self.request(UiRequest::Search { root, query, options: crate::SearchOptions::default(), cancel: crate::CancellationToken::new(), request_id }); } ; if ui.button("Cancel").clicked() { self.model.dialog = Dialog::None; } });
            }
            let mut filtered = self.entries.clone();
            self.model.visible_entries(&mut filtered);
            for entry in &filtered {
                ui.label(format!("{}  {}", entry.name, entry.size));
            }
        });
        self.show_dialog(ctx);
    }
}

