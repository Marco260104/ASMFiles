//! Design tokens for the ASMFiles desktop surface.

use eframe::egui::{self, Color32, Context, FontFamily, FontId, Stroke, TextStyle};

pub const WINDOW_BG: Color32 = Color32::from_rgb(19, 21, 25);
pub const TOP_BAR: Color32 = Color32::from_rgb(28, 31, 38);
pub const SIDEBAR_BG: Color32 = Color32::from_rgb(23, 26, 32);
pub const PANEL_BG: Color32 = Color32::from_rgb(16, 18, 22);
pub const SURFACE: Color32 = Color32::from_rgb(32, 36, 45);
pub const SURFACE_HOVER: Color32 = Color32::from_rgb(43, 48, 60);
pub const SURFACE_PRESSED: Color32 = Color32::from_rgb(53, 59, 74);
pub const SELECTION: Color32 = Color32::from_rgb(37, 66, 88);
pub const BORDER: Color32 = Color32::from_rgb(55, 61, 75);
pub const DIVIDER: Color32 = Color32::from_rgb(35, 40, 50);
pub const TEXT: Color32 = Color32::from_rgb(232, 236, 245);
pub const TEXT_SECONDARY: Color32 = Color32::from_rgb(164, 173, 190);
pub const TEXT_TERTIARY: Color32 = Color32::from_rgb(112, 122, 140);
pub const ACCENT: Color32 = Color32::from_rgb(108, 190, 255);
pub const ACCENT_STRONG: Color32 = Color32::from_rgb(73, 155, 226);
pub const ACCENT_WARM: Color32 = Color32::from_rgb(245, 183, 95);
pub const FOLDER: Color32 = Color32::from_rgb(242, 190, 102);
pub const TEXT_FILE: Color32 = Color32::from_rgb(156, 176, 205);
pub const SUCCESS: Color32 = Color32::from_rgb(115, 207, 145);
pub const WARNING: Color32 = Color32::from_rgb(245, 183, 95);
pub const DANGER: Color32 = Color32::from_rgb(234, 116, 126);

pub const SPACE_XS: f32 = 4.0;
pub const SPACE_SM: f32 = 8.0;
pub const SPACE_MD: f32 = 12.0;
pub const SPACE_LG: f32 = 18.0;
pub const RADIUS_SM: f32 = 5.0;
pub const RADIUS_MD: f32 = 8.0;
pub const RADIUS_LG: f32 = 12.0;
pub const TOP_BAR_HEIGHT: f32 = 64.0;
pub const ROW_HEIGHT: f32 = 28.0;
pub const STATUS_BAR_HEIGHT: f32 = 26.0;
pub const SIDEBAR_WIDTH: f32 = 244.0;
pub const PREVIEW_WIDTH: f32 = 318.0;

pub fn install(ctx: &Context) {
    let mut visuals = egui::Visuals::dark();
    visuals.panel_fill = WINDOW_BG;
    visuals.window_fill = PANEL_BG;
    visuals.extreme_bg_color = Color32::from_rgb(12, 14, 18);
    visuals.faint_bg_color = SURFACE;
    visuals.widgets.noninteractive.bg_fill = SIDEBAR_BG;
    visuals.widgets.noninteractive.bg_stroke = Stroke::new(1.0_f32, DIVIDER);
    visuals.widgets.noninteractive.fg_stroke = Stroke::new(1.0_f32, TEXT);
    visuals.widgets.inactive.bg_fill = SURFACE;
    visuals.widgets.inactive.weak_bg_fill = SURFACE;
    visuals.widgets.inactive.bg_stroke = Stroke::new(1.0_f32, BORDER);
    visuals.widgets.inactive.fg_stroke = Stroke::new(1.0_f32, TEXT);
    visuals.widgets.inactive.corner_radius = egui::CornerRadius::same(RADIUS_MD as u8);
    visuals.widgets.hovered.bg_fill = SURFACE_HOVER;
    visuals.widgets.hovered.weak_bg_fill = SURFACE_HOVER;
    visuals.widgets.hovered.bg_stroke = Stroke::new(1.0_f32, ACCENT);
    visuals.widgets.hovered.fg_stroke = Stroke::new(1.0_f32, Color32::WHITE);
    visuals.widgets.hovered.corner_radius = egui::CornerRadius::same(RADIUS_MD as u8);
    visuals.widgets.active.bg_fill = SURFACE_PRESSED;
    visuals.widgets.active.weak_bg_fill = SURFACE_PRESSED;
    visuals.widgets.active.bg_stroke = Stroke::new(1.0_f32, ACCENT_STRONG);
    visuals.widgets.active.fg_stroke = Stroke::new(1.0_f32, Color32::WHITE);
    visuals.widgets.active.corner_radius = egui::CornerRadius::same(RADIUS_MD as u8);
    visuals.selection.bg_fill = SELECTION;
    visuals.selection.stroke = Stroke::new(1.0_f32, ACCENT);
    visuals.hyperlink_color = ACCENT;
    visuals.warn_fg_color = WARNING;
    visuals.error_fg_color = DANGER;
    ctx.set_visuals(visuals);

    let mut style = (*ctx.style()).clone();
    style.spacing.item_spacing = egui::vec2(SPACE_SM, SPACE_XS);
    style.spacing.button_padding = egui::vec2(SPACE_MD, SPACE_XS);
    style.spacing.window_margin = egui::Margin::same(SPACE_LG as i8);
    style.text_styles.insert(TextStyle::Heading, FontId::new(22.0, FontFamily::Proportional));
    style.text_styles.insert(TextStyle::Body, FontId::new(14.0, FontFamily::Proportional));
    style.text_styles.insert(TextStyle::Button, FontId::new(13.0, FontFamily::Proportional));
    style.text_styles.insert(TextStyle::Small, FontId::new(11.5, FontFamily::Proportional));
    style.text_styles.insert(TextStyle::Monospace, FontId::new(12.5, FontFamily::Monospace));
    ctx.set_style(style);
}

pub fn panel_frame(fill: Color32) -> egui::Frame {
    egui::Frame::new().fill(fill).inner_margin(egui::Margin::symmetric(SPACE_MD as i8, SPACE_SM as i8)).stroke(Stroke::new(1.0_f32, DIVIDER))
}
