use std::path::PathBuf;

use eframe::egui;
use egui::{CentralPanel, Color32, Context, RichText, SidePanel, Stroke, TopBottomPanel};

use crate::bridge::{HeadlessBus, MutationRequest, UiEvent, UiRequest};
use crate::keymap::Command;
use crate::theme::{self, *};
use crate::{Dialog, Entry, EntryKind, PreviewKind, UiModel, ViewMode};

const PREVIEW_SAFE_BYTES: usize = 16 * 1024;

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
    show_sidebar: bool,
    status_tone: Color32,
}

impl ExplorerApp {
    pub fn new(path: PathBuf) -> Self {
        let bus = HeadlessBus::new();
        let mut app = Self { model: UiModel::new(path.clone()), entries: Vec::new(), bus, request_id: 0, status: String::from("Ready"), search_query: String::new(), preview: None, action_name: String::new(), last_frame: std::time::Instant::now(), show_sidebar: true, status_tone: TEXT_SECONDARY };
        let request_id = app.next_id();
        app.request(UiRequest::List { path, request_id });
        app
    }

    fn install_wake_context(&mut self, ctx: Context) {
        self.bus.worker.install_waker(move || ctx.request_repaint());
    }

    fn next_id(&mut self) -> u64 { self.request_id += 1; self.request_id }

    fn request(&mut self, request: UiRequest) {
        let _ = self.bus.worker.send(request);
    }

    fn set_status(&mut self, message: impl Into<String>, tone: Color32) {
        self.status = message.into();
        self.status_tone = tone;
    }

    fn drain_events(&mut self) {
        for event in self.bus.receive() {
            match event {
                UiEvent::Listed { path, result, .. } => match result {
                    Ok(entries) => {
                        self.entries = entries;
                        self.model.state.tabs[self.model.state.active].path = path;
                        self.selected_clear_if_needed();
                        self.set_status("Directory loaded", SUCCESS);
                    }
                    Err(error) => self.set_status(error.to_string(), DANGER),
                },
                UiEvent::Previewed { path, result, .. } => match result {
                    Ok(preview) => {
                        if self.model.selected.and_then(|index| self.entries.get(index)).is_some_and(|entry| entry.path == path) {
                            self.preview = Some(preview);
                            self.set_status("Preview refreshed", SUCCESS);
                        }
                    }
                    Err(error) => self.set_status(error.to_string(), DANGER),
                },
                UiEvent::Found { result, .. } => match result {
                    Ok(entries) => {
                        self.entries = entries;
                        self.selected_clear_if_needed();
                        self.set_status("Search complete", SUCCESS);
                    }
                    Err(error) => self.set_status(error.to_string(), DANGER),
                },
                UiEvent::Mutated { operation, result } => match result {
                    Ok(path) => {
                        self.set_status(format!("{operation}: {}", path.display()), SUCCESS);
                        let path = self.model.state.active_tab().path.clone();
                        let request_id = self.next_id();
                        self.request(UiRequest::List { path, request_id });
                    }
                    Err(error) => self.set_status(error.to_string(), DANGER),
                },
                UiEvent::Failed(message) => self.set_status(message, DANGER),
            }
        }
    }

    fn selected_clear_if_needed(&mut self) {
        if self.model.selected.is_some_and(|index| index >= self.entries.len()) {
            self.model.selected = None;
            self.preview = None;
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
        } else {
            self.set_status("Select a file to preview", WARNING);
        }
    }

    fn start_search(&mut self) {
        let root = self.model.state.active_tab().path.clone();
        let query = self.search_query.clone();
        let request_id = self.next_id();
        self.request(UiRequest::Search { root, query, options: crate::SearchOptions::default(), cancel: crate::CancellationToken::new(), request_id });
        self.set_status("Searching in background", ACCENT);
    }

    fn apply_command(&mut self, command: Command) {
        match command {
            Command::Back => {
                if let Some(path) = self.model.state.tabs[self.model.state.active].back() { self.open(path); }
            }
            Command::Forward => {
                if let Some(path) = self.model.state.tabs[self.model.state.active].forward() { self.open(path); }
            }
            Command::Refresh => {
                let path = self.model.state.active_tab().path.clone();
                self.open(path);
            }
            Command::NewTab => {
                let path = self.model.state.active_tab().path.clone();
                self.model.state.add_tab(path.clone());
                self.open(path);
            }
            Command::Search => self.model.dialog = Dialog::Search,
            Command::CommandPalette => self.model.dialog = Dialog::None,
            Command::ToggleSplit => self.model.state.toggle_split(),
            Command::ToggleHidden => self.model.show_hidden = !self.model.show_hidden,
            Command::Copy | Command::Move | Command::Duplicate | Command::Rename | Command::Trash => self.model.dialog = Dialog::Rename,
        }
    }

    fn entry_kind_label(entry: &Entry) -> (&'static str, Color32) {
        match entry.kind {
            EntryKind::Directory => ("▸", FOLDER),
            EntryKind::Symlink | EntryKind::BrokenSymlink => ("↗", ACCENT_WARM),
            EntryKind::Other => ("•", TEXT_TERTIARY),
            EntryKind::File => match entry.extension.as_deref() {
                Some("pdf") => ("P", DANGER),
                Some("png" | "jpg" | "jpeg" | "gif" | "webp") => ("▧", ACCENT),
                Some("rs" | "py" | "js" | "ts" | "json" | "toml" | "c" | "h") => ("{}", ACCENT),
                _ => ("▤", TEXT_FILE),
            },
        }
    }

    fn entry_kind_name(entry: &Entry) -> String {
        match entry.kind {
            EntryKind::Directory => "Folder".to_owned(),
            EntryKind::Symlink => "Link".to_owned(),
            EntryKind::BrokenSymlink => "Broken link".to_owned(),
            EntryKind::Other => "Other".to_owned(),
            EntryKind::File => entry.extension.as_deref().map(|ext| format!("{} file", ext.to_uppercase())).unwrap_or_else(|| "File".to_owned()),
        }
    }

    fn format_size(bytes: u64) -> String {
        if bytes < 1024 { format!("{bytes} B") }
        else if bytes < 1024 * 1024 { format!("{:.1} KB", bytes as f64 / 1024.0) }
        else if bytes < 1024 * 1024 * 1024 { format!("{:.1} MB", bytes as f64 / (1024.0 * 1024.0)) }
        else { format!("{:.1} GB", bytes as f64 / (1024.0 * 1024.0 * 1024.0)) }
    }

    fn header(&mut self, ctx: &Context) {
        TopBottomPanel::top("command_bar").exact_height(TOP_BAR_HEIGHT).frame(theme::panel_frame(TOP_BAR)).show(ctx, |ui| {
            ui.horizontal_centered(|ui| {
                ui.horizontal(|ui| {
                    ui.label(RichText::new("ASMFiles").size(16.0).strong().color(TEXT));
                    if ui.add(egui::Button::new(RichText::new("‹").size(18.0).color(TEXT_SECONDARY)).frame(false)).on_hover_text("Back").clicked() { self.apply_command(Command::Back); }
                    if ui.add(egui::Button::new(RichText::new("›").size(18.0).color(TEXT_SECONDARY)).frame(false)).on_hover_text("Forward").clicked() { self.apply_command(Command::Forward); }
                    if ui.add(egui::Button::new(RichText::new("↻").size(16.0).color(TEXT_SECONDARY)).frame(false)).on_hover_text("Refresh").clicked() { self.apply_command(Command::Refresh); }
                });
                ui.separator();
                ui.horizontal(|ui| {
                    ui.label(RichText::new("▤").color(TEXT_TERTIARY));
                    let crumbs = self.model.state.active_tab().breadcrumbs();
                    for (index, crumb) in crumbs.iter().enumerate() {
                        if index > 0 { ui.label(RichText::new("/").color(TEXT_TERTIARY)); }
                        let selected = index + 1 == crumbs.len();
                        let label = RichText::new(crate::navigation::breadcrumb_label(crumb)).size(13.0).color(if selected { TEXT } else { TEXT_SECONDARY });
                        if ui.add(egui::Button::new(label).frame(false)).clicked() { self.open(crumb.clone()); }
                    }
                });
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.add(egui::Button::new(RichText::new("Search").color(TEXT)).min_size(egui::vec2(78.0, 28.0))).clicked() { self.apply_command(Command::Search); }
                    let search = egui::TextEdit::singleline(&mut self.search_query).hint_text("Search this folder").frame(false).desired_width(210.0);
                    let response = ui.add_sized([210.0, 30.0], search).on_hover_text("Search recursively");
                    if response.lost_focus() && ui.input(|input| input.key_pressed(egui::Key::Enter)) { self.start_search(); }
                    ui.label(RichText::new("⌕").size(18.0).color(ACCENT));
                    if ui.add(egui::Button::new(RichText::new("Actions").color(TEXT_SECONDARY)).frame(false)).clicked() { self.model.dialog = Dialog::Rename; }
                });
            });
        });
    }

    fn sidebar(&mut self, ctx: &Context) {
        if !self.show_sidebar { return; }
        let mut opened = None;
        SidePanel::left("navigation").default_width(SIDEBAR_WIDTH).frame(theme::panel_frame(SIDEBAR_BG)).show(ctx, |ui| {
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                ui.label(RichText::new("WORKSPACE").size(11.0).strong().color(TEXT_TERTIARY));
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.add(egui::Button::new(RichText::new("−").color(TEXT_TERTIARY)).frame(false)).clicked() { self.show_sidebar = false; }
                });
            });
            ui.add_space(8.0);
            let root = self.model.state.active_tab().path.clone();
            ui.label(RichText::new(crate::navigation::breadcrumb_label(&root)).size(15.0).strong().color(TEXT));
            ui.label(RichText::new(root.display().to_string()).size(10.5).color(TEXT_TERTIARY));
            ui.add_space(14.0);
            ui.label(RichText::new("FILES").size(11.0).strong().color(TEXT_TERTIARY));
            ui.add_space(4.0);
            for (index, entry) in self.entries.clone().iter().enumerate() {
                let (glyph, _color) = Self::entry_kind_label(entry);
                let selected = self.model.selected == Some(index);
                let text = format!("{glyph}   {}", entry.name);
                let label = RichText::new(text).color(if selected { Color32::WHITE } else { TEXT_SECONDARY });
                let response = ui.add_sized([ui.available_width(), ROW_HEIGHT], egui::Button::new(label).fill(if selected { SELECTION } else if entry.kind == EntryKind::Directory && entry.name.starts_with('.') { SURFACE } else { Color32::TRANSPARENT }).stroke(Stroke::new(1.0_f32, if selected { ACCENT_STRONG } else { Color32::TRANSPARENT }))).on_hover_text(format!("{} - {}", entry.name, Self::entry_kind_name(entry)));
                if response.double_clicked() && entry.kind == EntryKind::Directory { opened = Some(entry.path.clone()); }
                if response.clicked() {
                    if entry.kind != EntryKind::Directory { let request_id = self.next_id(); let path = entry.path.clone(); self.request(UiRequest::Preview { path, request_id }); }
                    self.model.selected = Some(index);
                }
                let mut menu_action = None;
                response.context_menu(|ui| {
                    ui.label(RichText::new(&entry.name).strong().color(TEXT_SECONDARY));
                    ui.separator();
                    if ui.button("Preview").clicked() { menu_action = Some("preview"); ui.close(); }
                    if ui.button("Open folder").clicked() { menu_action = Some("open"); ui.close(); }
                    if ui.button("Rename / actions...").clicked() { menu_action = Some("rename"); ui.close(); }
                    if ui.button("Duplicate").clicked() { menu_action = Some("duplicate"); ui.close(); }
                    if ui.button(RichText::new("Move to trash").color(DANGER)).clicked() { menu_action = Some("trash"); ui.close(); }
                });
                if let Some(action) = menu_action {
                    self.model.selected = Some(index);
                    match action {
                        "preview" => { let request_id = self.next_id(); let path = entry.path.clone(); self.request(UiRequest::Preview { path, request_id }); }
                        "open" => { opened = Some(entry.path.clone()); }
                        "rename" => { self.model.dialog = Dialog::Rename; self.action_name = entry.name.clone(); }
                        "duplicate" => { let mut destination = self.model.state.active_tab().path.clone(); destination.push(format!("{}.copy", entry.name)); self.request(UiRequest::Mutate { operation: MutationRequest::Duplicate { source: entry.path.clone(), destination } }); }
                        "trash" => { let trash_dir = self.model.state.active_tab().path.join(".trash"); self.request(UiRequest::Mutate { operation: MutationRequest::Trash { source: entry.path.clone(), trash_dir } }); }
                        _ => {}
                    }
                }
            }
            if self.entries.is_empty() {
                ui.add_space(14.0);
                ui.label(RichText::new("This folder is empty.").color(TEXT_TERTIARY));
            }
        });
        if let Some(path) = opened { self.open(path); }
    }

    fn file_table(&mut self, ui: &mut egui::Ui) {
        let mut filtered = self.entries.clone();
        self.model.visible_entries(&mut filtered);
        ui.horizontal(|ui| {
            ui.label(RichText::new("NAME").size(11.0).strong().color(TEXT_TERTIARY));
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| { ui.label(RichText::new("SIZE").size(11.0).strong().color(TEXT_TERTIARY)); ui.add_space(34.0); });
        });
        ui.add(egui::Separator::default().spacing(8.0));
        if filtered.is_empty() {
            ui.add_space(42.0);
            ui.vertical_centered(|ui| {
                ui.label(RichText::new("No files here").size(18.0).strong().color(TEXT));
                ui.add_space(6.0);
                ui.label(RichText::new("Choose another folder or adjust the filter.").color(TEXT_TERTIARY));
            });
            return;
        }
        egui::ScrollArea::vertical().auto_shrink([false, false]).show(ui, |ui| {
            for (index, entry) in filtered.iter().enumerate() {
                let selected = self.model.selected == Some(index);
                let width = ui.available_width();
                let response = ui.allocate_response(egui::vec2(width, ROW_HEIGHT), egui::Sense::click());
                let fill = if selected { SELECTION } else if response.hovered() { SURFACE_HOVER } else if index % 2 == 0 { Color32::from_rgb(21, 24, 30) } else { PANEL_BG };
                ui.painter().rect_filled(response.rect, RADIUS_SM, fill);
                if selected { ui.painter().rect_stroke(response.rect, RADIUS_SM, Stroke::new(1.0_f32, ACCENT_STRONG), egui::StrokeKind::Inside); }
                let mut content = ui.new_child(egui::UiBuilder::new().max_rect(response.rect.shrink2(egui::vec2(10.0, 0.0))));
                content.horizontal_centered(|ui| {
                    let (glyph, color) = Self::entry_kind_label(entry);
                    ui.label(RichText::new(glyph).size(14.0).strong().color(color));
                    ui.add_space(8.0);
                    ui.label(RichText::new(&entry.name).size(13.0).color(TEXT));
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        ui.label(RichText::new(if entry.kind == EntryKind::Directory { "—".to_owned() } else { Self::format_size(entry.size) }).monospace().size(11.5).color(TEXT_SECONDARY));
                        ui.add_space(8.0);
                    });
                });
                if response.clicked() {
                    self.model.selected = Some(index);
                    let path = entry.path.clone();
                    let request_id = self.next_id();
                    self.request(UiRequest::Preview { path, request_id });
                }
                if response.double_clicked() && entry.kind == EntryKind::Directory { self.open(entry.path.clone()); }
            }
        });
    }

    fn preview_pane(&mut self, ctx: &Context) {
        let selected: Option<Entry> = self.model.selected.and_then(|index| self.entries.get(index)).cloned();
        SidePanel::right("preview").default_width(PREVIEW_WIDTH).frame(theme::panel_frame(PANEL_BG)).show(ctx, |ui| {
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                ui.label(RichText::new("PREVIEW").size(11.0).strong().color(TEXT_TERTIARY));
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.add(egui::Button::new(RichText::new("↗").color(TEXT_SECONDARY)).frame(false)).on_hover_text("Preview selected").clicked() { self.preview_selected(); }
                });
            });
            ui.add_space(10.0);
            if let Some(entry) = selected.clone() {
                ui.label(RichText::new(&entry.name).size(15.0).strong().color(TEXT));
                ui.label(RichText::new(Self::entry_kind_name(&entry)).size(11.5).color(TEXT_TERTIARY));
                ui.add_space(12.0);
                ui.separator();
                ui.add_space(8.0);
                ui.label(RichText::new(Self::format_size(entry.size)).size(13.0).color(TEXT_SECONDARY));
                if let Some(preview) = &self.preview {
                    ui.add_space(12.0);
                    ui.label(RichText::new(match preview.kind { PreviewKind::Pdf => "PDF verified", PreviewKind::CorruptPdf => "PDF unavailable", PreviewKind::Text => "Text preview", PreviewKind::Hex => "Hex preview", PreviewKind::Binary => "Binary content", PreviewKind::Directory => "Directory" }).size(13.0).strong().color(match preview.kind { PreviewKind::CorruptPdf => DANGER, _ => ACCENT }));
                    ui.add_space(6.0);
                    ui.label(RichText::new(&preview.note).size(11.5).color(TEXT_TERTIARY));
                } else {
                    ui.add_space(12.0);
                    ui.label(RichText::new("Select a file to inspect its content metadata.").size(11.5).color(TEXT_TERTIARY));
                }
            } else {
                ui.add_space(24.0);
                ui.label(RichText::new("Select a file").size(15.0).strong().color(TEXT));
                ui.label(RichText::new("Preview metadata appears here.").size(11.5).color(TEXT_TERTIARY));
            }
        });
        let _ = selected;
    }

    fn status_bar(&mut self, ctx: &Context) {
        TopBottomPanel::bottom("status").exact_height(STATUS_BAR_HEIGHT).frame(theme::panel_frame(TOP_BAR)).show(ctx, |ui| {
            ui.horizontal_centered(|ui| {
                ui.label(RichText::new("●").size(10.0).color(self.status_tone));
                ui.add_space(5.0);
                ui.label(RichText::new(&self.status).size(11.5).color(self.status_tone));
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.add(egui::Button::new(RichText::new("Preview").size(11.5).color(TEXT_SECONDARY)).frame(false)).clicked() { self.preview_selected(); }
                    ui.label(RichText::new(format!("{} items", self.entries.len())).size(11.5).color(TEXT_TERTIARY));
                    ui.label(RichText::new(if self.model.state.split { "Split on" } else { "Single pane" }).size(11.5).color(TEXT_TERTIARY));
                });
            });
        });
    }

    fn show_dialog(&mut self, ctx: &Context) {
        if self.model.dialog == Dialog::None { return; }
        egui::Window::new("ASMFiles action").collapsible(false).resizable(false).anchor(egui::Align2::CENTER_CENTER, egui::vec2(0.0, 0.0)).frame(egui::Frame::new().fill(SURFACE).inner_margin(egui::Margin::same(18)).corner_radius(RADIUS_LG)).show(ctx, |ui| {
            ui.set_min_width(380.0);
            if self.model.dialog == Dialog::Search {
                ui.label(RichText::new("Search files").size(17.0).strong().color(TEXT));
                ui.label(RichText::new("Find matching names recursively in this folder.").size(11.5).color(TEXT_TERTIARY));
                ui.add_space(10.0);
                ui.add(egui::TextEdit::singleline(&mut self.search_query).hint_text("Name contains…").desired_width(f32::INFINITY));
                ui.add_space(12.0);
                ui.horizontal(|ui| { if ui.add(egui::Button::new(RichText::new("Search").color(Color32::BLACK).strong()).fill(ACCENT_STRONG)).clicked() { self.start_search(); self.model.dialog = Dialog::None; } else if ui.button("Cancel").clicked() { self.model.dialog = Dialog::None; } });
                return;
            }
            ui.label(RichText::new("Create and manage").size(17.0).strong().color(TEXT));
            ui.label(RichText::new("Use a name for create or rename; use a destination for duplicate.").size(11.5).color(TEXT_TERTIARY));
            ui.add_space(10.0);
            ui.add(egui::TextEdit::singleline(&mut self.action_name).hint_text("name.txt").desired_width(f32::INFINITY));
            ui.add_space(12.0);
            let selected = self.model.selected.and_then(|index| self.entries.get(index)).cloned();
            ui.horizontal(|ui| {
                if ui.button("Create file").clicked() && !self.action_name.is_empty() {
                    self.request(UiRequest::Mutate { operation: MutationRequest::CreateFile { parent: self.model.state.active_tab().path.clone(), name: self.action_name.clone(), bytes: Vec::new() } });
                    self.model.dialog = Dialog::None;
                }
                if ui.button("Create folder").clicked() && !self.action_name.is_empty() {
                    self.request(UiRequest::Mutate { operation: MutationRequest::CreateDir { parent: self.model.state.active_tab().path.clone(), name: self.action_name.clone() } });
                    self.model.dialog = Dialog::None;
                }
            });
            ui.add_space(8.0);
            ui.separator();
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                let rename_selected = selected.clone();
            if ui.add_enabled(selected.is_some() && !self.action_name.is_empty(), egui::Button::new("Rename")).clicked() && let Some(entry) = rename_selected {
                let mut destination = entry.path.clone(); destination.set_file_name(&self.action_name); self.request(UiRequest::Mutate { operation: MutationRequest::Rename { source: entry.path.clone(), destination } }); self.model.dialog = Dialog::None;
            }
            let duplicate_selected = selected.clone();
            if ui.add_enabled(selected.is_some() && !self.action_name.is_empty(), egui::Button::new("Duplicate")).clicked() && let Some(entry) = duplicate_selected {
                let mut destination = self.model.state.active_tab().path.clone(); destination.push(&self.action_name); self.request(UiRequest::Mutate { operation: MutationRequest::Duplicate { source: entry.path.clone(), destination } }); self.model.dialog = Dialog::None;
            }
            });
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                let trash_selected = selected.clone();
                if ui.add_enabled(selected.is_some(), egui::Button::new(RichText::new("Move to trash").color(DANGER))).clicked() && let Some(entry) = trash_selected {
                    let trash_dir = self.model.state.active_tab().path.join(".trash"); self.request(UiRequest::Mutate { operation: MutationRequest::Trash { source: entry.path.clone(), trash_dir } }); self.model.dialog = Dialog::None;
                }
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| { if ui.button("Close").clicked() { self.model.dialog = Dialog::None; } });
            });
        });
    }
}

impl eframe::App for ExplorerApp {
    fn update(&mut self, ctx: &Context, _frame: &mut eframe::Frame) {
        if !ctx.memory(|memory| memory.data.get_temp::<bool>(egui::Id::new("asmfiles-theme-ready")).unwrap_or(false)) {
            theme::install(ctx);
            self.install_wake_context(ctx.clone());
            ctx.memory_mut(|memory| memory.data.insert_temp(egui::Id::new("asmfiles-theme-ready"), true));
        }
        let now = std::time::Instant::now();
        let frame_elapsed = now.duration_since(self.last_frame);
        self.last_frame = now;
        crate::metrics::record_gui_frame(frame_elapsed);
        if ctx.input(|input| input.key_pressed(egui::Key::Escape)) { self.model.dialog = Dialog::None; }
        self.drain_events();
        if self.model.dialog != Dialog::None { ctx.request_repaint_after(std::time::Duration::from_millis(250)); }
        self.header(ctx);
        self.sidebar(ctx);
        self.preview_pane(ctx);
        self.status_bar(ctx);
        CentralPanel::default().frame(theme::panel_frame(PANEL_BG)).show(ctx, |ui| {
            ui.horizontal(|ui| {
                if ui.selectable_label(self.model.view == ViewMode::Details, RichText::new("Details").size(12.0)).clicked() { self.model.view = ViewMode::Details; }
                if ui.selectable_label(self.model.view == ViewMode::Tree, RichText::new("Tree").size(12.0)).clicked() { self.model.view = ViewMode::Tree; }
                ui.separator();
                ui.add(egui::TextEdit::singleline(&mut self.model.filter).hint_text("Filter this folder").desired_width(280.0));
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.add(egui::Button::new(RichText::new(if self.model.show_hidden { "Hidden on" } else { "Hidden off" }).size(11.5).color(TEXT_SECONDARY)).frame(false)).clicked() { self.model.show_hidden = !self.model.show_hidden; }
                });
            });
            ui.add_space(8.0);
            self.file_table(ui);
        });
        self.show_dialog(ctx);
        let _ = PREVIEW_SAFE_BYTES;
    }
}
