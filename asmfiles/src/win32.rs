//! Win32 ComCtl32/GDI frontend. The window procedure performs no filesystem I/O;
//! all reads, searches, previews and mutations are dispatched through `HeadlessBus`.

use std::ffi::c_void;
use std::path::PathBuf;
use std::ptr::{self, null_mut};

use windows_sys::Win32::Foundation::{HWND, LPARAM, LRESULT, WPARAM};
use windows_sys::Win32::Graphics::Dwm::{DwmSetWindowAttribute, DWMWA_USE_IMMERSIVE_DARK_MODE};
use windows_sys::Win32::Graphics::Gdi::{CreateFontIndirectW, CreateSolidBrush, DeleteObject, InvalidateRect, LOGFONTW};
use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
use windows_sys::Win32::UI::Controls::{InitCommonControlsEx, ICC_LISTVIEW_CLASSES, INITCOMMONCONTROLSEX, LVS_EX_FULLROWSELECT, LVS_EX_GRIDLINES, LVS_EX_HEADERDRAGDROP, LVCF_FMT, LVCF_SUBITEM, LVCF_TEXT, LVCF_WIDTH, LVCFMT_LEFT, LVCFMT_RIGHT, LVCOLUMNW, LVIF_TEXT, LVITEMW, LVN_COLUMNCLICK, LVM_DELETEALLITEMS, LVM_INSERTITEMW, LVM_SETCOLUMNW, LVM_SETEXTENDEDLISTVIEWSTYLE, LVM_SETITEMTEXTW};
use windows_sys::Win32::UI::WindowsAndMessaging::{CreateWindowExW, DefWindowProcW, DispatchMessageW, GetDlgItem, GetMessageW, GetWindowTextLengthW, GetWindowTextW, MoveWindow, PostMessageW, PostQuitMessage, RegisterClassExW, SendMessageW, SetWindowLongPtrW, SetWindowTextW, ShowWindow, TranslateMessage, CS_HREDRAW, CS_VREDRAW, HMENU, MSG, SW_SHOWNORMAL, WINDOW_EX_STYLE, WINDOW_STYLE, WNDCLASSEXW, WM_APP, WM_COMMAND, WM_CONTEXTMENU, WM_CREATE, WM_DESTROY, WM_KEYDOWN, WM_NOTIFY, WM_SIZE, WS_CHILD, WS_EX_APPWINDOW, WS_VISIBLE};

use crate::bridge::{HeadlessBus, UiEvent, UiRequest};
use crate::{Entry, EntryKind, SearchOptions, CancellationToken};

const ID_CLIENT: usize = 1001;
const ID_SIDEBAR: usize = 1002;
const ID_LIST: usize = 1003;
const ID_PREVIEW: usize = 1004;
const ID_STATUS: usize = 1005;
const ID_SEARCH: usize = 1006;
const ID_ADDRESS: usize = 1007;
const ID_ACTION: usize = 1100;
const WM_WORKER: u32 = WM_APP + 17;
const LVN_ITEMACTIVATE: u32 = 4294967182;
const LVN_ITEMCHANGED: u32 = 4294967195;
const ES_AUTOHSCROLL: u32 = 128;

struct NativeState {
    hwnd: HWND,
    list: HWND,
    status: HWND,
    search: HWND,
    address: HWND,
    bus: HeadlessBus,
    entries: Vec<Entry>,
    current: PathBuf,
    selected: Option<usize>,
    next_request: u64,
    _font: *mut c_void,
    _brush: *mut c_void,
}

fn wide(text: &str) -> Vec<u16> {
    text.encode_utf16().chain(std::iter::once(0)).collect()
}

fn set_text(hwnd: HWND, text: &str) {
    let value = wide(text);
    unsafe { SetWindowTextW(hwnd, value.as_ptr()); }
}

fn get_text(hwnd: HWND) -> String {
    let length = unsafe { GetWindowTextLengthW(hwnd) } as usize;
    let mut buffer = vec![0u16; length + 1];
    unsafe { GetWindowTextW(hwnd, buffer.as_mut_ptr(), buffer.len() as i32); }
    String::from_utf16_lossy(&buffer[..length])
}

fn class_name(name: &str) -> Vec<u16> { wide(name) }

#[allow(clippy::too_many_arguments)]
fn create_child(ex_style: WINDOW_EX_STYLE, class: &str, title: &str, style: WINDOW_STYLE, x: i32, y: i32, w: i32, h: i32, parent: HWND, id: usize) -> HWND {
    let class = class_name(class);
    let title = wide(title);
    unsafe { CreateWindowExW(ex_style, class.as_ptr(), title.as_ptr(), style | WS_CHILD | WS_VISIBLE, x, y, w, h, parent, id as HMENU, GetModuleHandleW(null_ptr()), null_ptr()) }
}

fn show_event(state: &mut NativeState, event: UiEvent) {
    match event {
        UiEvent::Listed { path, result, .. } => match result {
            Ok(entries) => {
                state.current = path;
                state.entries = entries;
                state.selected = None;
                set_text(state.address, &state.current.display().to_string());
                set_text(state.status, &format!("{} items", state.entries.len()));
            }
            Err(error) => set_text(state.status, &error.to_string()),
        },
        UiEvent::Found { result, .. } => match result {
            Ok(entries) => {
                state.entries = entries;
                state.selected = None;
                set_text(state.address, &state.current.display().to_string());
                set_text(state.status, &format!("{} items", state.entries.len()));
            }
            Err(error) => set_text(state.status, &error.to_string()),
        },
        UiEvent::Previewed { result, .. } => match result {
            Ok(preview) => {
                set_text(state.status, &format!("Preview: {:?} - {}", preview.kind, preview.note));
                if let Some(entry) = state.selected.and_then(|index| state.entries.get(index)) {
                    let preview_panel = unsafe { GetDlgItem(state.hwnd, ID_PREVIEW as i32) };
                    if !preview_panel.is_null() {
                        set_text(preview_panel, &format!("{}\n{}\n{:?}\n{}", entry.name, entry.path.display(), preview.kind, preview.note));
                    }
                }
            }
            Err(error) => set_text(state.status, &error.to_string()),
        },
        UiEvent::Mutated { operation, result } => match result {
            Ok(path) => {
                set_text(state.status, &format!("{operation}: {}", path.display()));
                let request_id = state.next_request;
                state.next_request += 1;
                state.bus.worker.send(UiRequest::List { path: state.current.clone(), request_id });
            }
            Err(error) => set_text(state.status, &error.to_string()),
        },
        UiEvent::Failed(message) => set_text(state.status, &message),
    }
}

unsafe extern "system" fn wnd_proc(hwnd: HWND, msg: u32, wparam: WPARAM, lparam: LPARAM) -> LRESULT {
    let state_ptr = unsafe { windows_sys::Win32::UI::WindowsAndMessaging::GetWindowLongPtrW(hwnd, -21) } as *mut NativeState;
    if state_ptr.is_null() { return unsafe { DefWindowProcW(hwnd, msg, wparam, lparam) }; }
    let state = unsafe { &mut *state_ptr };
    match msg {
        WM_WORKER => {
            while let Some(event) = state.bus.worker.try_recv() { show_event(state, event); }
            populate_list(state);
            unsafe { InvalidateRect(state.hwnd, null_ptr(), 0); }
            0
        }
        WM_NOTIFY => {
            let hdr = lparam as *const windows_sys::Win32::UI::Controls::NMHDR;
            if !hdr.is_null() {
                let code = unsafe { (*hdr).code };
                if code == LVN_COLUMNCLICK || code == LVN_ITEMACTIVATE || code == LVN_ITEMCHANGED {
                    let index = if code == LVN_ITEMCHANGED { -1 } else { unsafe { (*(lparam as *const windows_sys::Win32::UI::Controls::NMITEMACTIVATE)).iItem } };
                    if index >= 0 && let Ok(index) = usize::try_from(index) {
                        state.selected = Some(index);
                        if code == LVN_ITEMACTIVATE && let Some(entry) = state.entries.get(index).cloned() {
                            if entry.kind == EntryKind::Directory { state.current = entry.path; let request_id = state.next_request; state.next_request += 1; state.bus.worker.send(UiRequest::List { path: state.current.clone(), request_id }); }
                            else { let request_id = state.next_request; state.next_request += 1; state.bus.worker.send(UiRequest::Preview { path: entry.path, request_id }); }
                        }
                    }
                }
            }
            0
        }
        WM_CONTEXTMENU => {
            set_text(state.status, "Context: Preview, Open, Rename, Duplicate, Move to trash");
            0
        }
        WM_COMMAND => {
            let id = wparam & 0xFFFF;
            match id {
                ID_SEARCH => {
                    let query = get_text(state.search);
                    let root = state.current.clone();
                    let request_id = { state.next_request += 1; state.next_request };
                    state.bus.worker.send(UiRequest::Search { root, query, options: SearchOptions::default(), cancel: CancellationToken::new(), request_id });
                    set_text(state.status, "Searching in background");
                }
                ID_ACTION => {
                    let request_id = { state.next_request += 1; state.next_request };
                    state.bus.worker.send(UiRequest::List { path: state.current.clone(), request_id });
                    set_text(state.status, "Refreshing");
                }
                _ => {}
            }
            0
        }
        WM_KEYDOWN => {
            if wparam == 0x46 && ((unsafe { windows_sys::Win32::UI::Input::KeyboardAndMouse::GetKeyState(0x11) } & -32768i16) != 0) { /* Ctrl+F focus search */ }
            0
        }
        WM_SIZE => {
            let width = (lparam & 0xFFFF) as i32;
            let height = ((lparam >> 16) & 0xFFFF) as i32;
            let side = 236;
            let preview = if width > 760 { 320 } else { 0 };
            let top = 108;
            let status_h = 26;
            let content_w = (width - side - preview).max(100);
            let content_h = (height - top - status_h).max(80);
            move_child(hwnd, ID_CLIENT, side, top, content_w, content_h);
            move_child(hwnd, ID_SIDEBAR, 0, top, side, content_h);
            move_child(hwnd, ID_PREVIEW, side + content_w, top, preview, content_h);
            move_child(hwnd, ID_LIST, side, top + 28, content_w, content_h - 28);
            move_child(hwnd, ID_STATUS, 0, height - status_h, width, status_h);
            move_child(hwnd, ID_ADDRESS, 8, 38, width - 250, 26);
            move_child(hwnd, ID_SEARCH, width - 232, 38, 220, 26);
            0
        }
        WM_DESTROY => { unsafe { PostQuitMessage(0); } 0 }
        WM_CREATE => 0,
        _ => unsafe { DefWindowProcW(hwnd, msg, wparam, lparam) },
    }
}

fn move_child(parent: HWND, id: usize, x: i32, y: i32, w: i32, h: i32) {
    unsafe { MoveWindow(GetDlgItem(parent, id as i32), x, y, w, h, 1); }
}

fn null_ptr<T>() -> *mut T { ptr::null_mut() }

pub fn run(initial: PathBuf) -> Result<(), String> {
    let instance = unsafe { GetModuleHandleW(ptr::null()) };
    init_controls();
    let class_name_value = class_name("AsmFilesNativeWindow");
    let cursor = unsafe { windows_sys::Win32::UI::WindowsAndMessaging::LoadCursorW(null_mut(), windows_sys::Win32::UI::WindowsAndMessaging::IDC_ARROW) };
    let class = WNDCLASSEXW { cbSize: std::mem::size_of::<WNDCLASSEXW>() as u32, style: CS_HREDRAW | CS_VREDRAW, lpfnWndProc: Some(wnd_proc), hInstance: instance, hCursor: cursor, lpszClassName: class_name_value.as_ptr(), ..WNDCLASSEXW::default() };
    unsafe { RegisterClassExW(&class); }
    let title = wide("ASMFiles Explorer");
    let hwnd = unsafe { CreateWindowExW(WS_EX_APPWINDOW, class_name_value.as_ptr(), title.as_ptr(), windows_sys::Win32::UI::WindowsAndMessaging::WS_OVERLAPPEDWINDOW, 80, 60, 1180, 720, null_ptr(), null_ptr(), instance, null_ptr()) };
    if hwnd.is_null() { return Err("CreateWindowExW failed".to_owned()); }
    let brush = unsafe { CreateSolidBrush(0x0012100c) };
    let font = create_font();
    let list = create_child(windows_sys::Win32::UI::WindowsAndMessaging::WS_EX_CLIENTEDGE, "SysListView32", "", 0x0001 | 0x0004 | 0x0008 | 0x0040 | 0x00008000, 0, 0, 10, 10, hwnd, ID_LIST);
    let client = create_child(0, "STATIC", "", 0, 0, 0, 10, 10, hwnd, ID_CLIENT);
    let status = create_child(0, "STATIC", "Ready", 0, 0, 0, 10, 10, hwnd, ID_STATUS);
    let _ = (client, status);
    let search = create_child(windows_sys::Win32::UI::WindowsAndMessaging::WS_EX_CLIENTEDGE as WINDOW_EX_STYLE, "EDIT", "", ES_AUTOHSCROLL, 0, 0, 10, 10, hwnd, ID_SEARCH);
    let address = create_child(windows_sys::Win32::UI::WindowsAndMessaging::WS_EX_CLIENTEDGE as WINDOW_EX_STYLE, "EDIT", "", ES_AUTOHSCROLL, 0, 0, 10, 10, hwnd, ID_ADDRESS);
    let sidebar = create_child(0, "STATIC", "Home\nFavorites\nThis PC\nNetwork", 0, 0, 0, 10, 10, hwnd, ID_SIDEBAR);
    let preview = create_child(0, "STATIC", "Preview", 0, 0, 0, 10, 10, hwnd, ID_PREVIEW);
    setup_list(list);
    unsafe {
        let _ = DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE as u32, &1i32 as *const i32 as *const c_void, std::mem::size_of::<i32>() as u32);
        for control in [list, status, search, address, sidebar, preview] { SendMessageW(control, windows_sys::Win32::UI::WindowsAndMessaging::WM_SETFONT, font as usize, 1); }
        let state = Box::new(NativeState { hwnd, list, status, search, address, bus: HeadlessBus::new(), entries: Vec::new(), current: initial.clone(), selected: None, next_request: 0, _font: font, _brush: brush });
        let ptr = Box::into_raw(state);
        SetWindowLongPtrW(hwnd, -21, ptr as isize);
        let wake_hwnd = hwnd as usize;
        (*ptr).bus.worker.install_waker(move || { PostMessageW(wake_hwnd as HWND, WM_WORKER, 0, 0); });
        let request_id = (*ptr).next_request;
        (*ptr).bus.worker.send(UiRequest::List { path: initial, request_id });
        ShowWindow(hwnd, SW_SHOWNORMAL);
        InvalidateRect(hwnd, null_ptr(), 1);
        let mut message: MSG = std::mem::zeroed();
        while GetMessageW(&mut message, null_ptr(), 0, 0) > 0 { TranslateMessage(&message); DispatchMessageW(&message); }
        drop(Box::from_raw(ptr));
        let _ = DeleteObject(font);
        let _ = DeleteObject(brush);
    }
    Ok(())
}

fn init_controls() {
    let icc = INITCOMMONCONTROLSEX { dwSize: std::mem::size_of::<INITCOMMONCONTROLSEX>() as u32, dwICC: ICC_LISTVIEW_CLASSES };
    unsafe { InitCommonControlsEx(&icc); }
}

fn create_font() -> *mut c_void {
    let face = wide("Segoe UI");
    let mut log_font: LOGFONTW = unsafe { std::mem::zeroed() };
    log_font.lfHeight = -14;
    log_font.lfWeight = 400;
    for (dst, src) in log_font.lfFaceName.iter_mut().zip(face.iter().copied()) { *dst = src; }
    unsafe { CreateFontIndirectW(&log_font) }
}

fn setup_list(list: HWND) {
    unsafe {
        SendMessageW(list, LVM_SETEXTENDEDLISTVIEWSTYLE, 0, (LVS_EX_FULLROWSELECT | LVS_EX_GRIDLINES | LVS_EX_HEADERDRAGDROP) as isize);
        let columns = [("Name", 360, LVCFMT_LEFT), ("Modified", 150, LVCFMT_LEFT), ("Type", 120, LVCFMT_LEFT), ("Size", 90, LVCFMT_RIGHT)];
        for (index, (label, width, format)) in columns.iter().enumerate() {
            let mut text = wide(label);
            let mut column = LVCOLUMNW { mask: LVCF_TEXT | LVCF_WIDTH | LVCF_FMT | LVCF_SUBITEM, fmt: *format, cx: *width, pszText: text.as_mut_ptr(), iSubItem: index as i32, ..std::mem::zeroed() };
            SendMessageW(list, LVM_SETCOLUMNW, index as WPARAM, &mut column as *mut _ as isize);
        }
    }
}

fn populate_list(state: &NativeState) {
    unsafe { SendMessageW(state.list, LVM_DELETEALLITEMS, 0, 0); }
    for (index, entry) in state.entries.iter().enumerate() {
        let name = wide(&entry.name);
        let mut item = LVITEMW { mask: LVIF_TEXT, iItem: index as i32, iSubItem: 0, pszText: name.as_ptr() as *mut u16, cchTextMax: name.len() as i32, ..unsafe { std::mem::zeroed() } };
        unsafe { let row = SendMessageW(state.list, LVM_INSERTITEMW, 0, &mut item as *mut _ as isize); let size = entry.size.to_string();
        for (sub, value) in [(1, "Modified".to_owned()), (2, if entry.kind == EntryKind::Directory { "Folder".to_owned() } else { "File".to_owned() }), (3, size)] { let mut text = wide(&value); let mut subitem = LVITEMW { iItem: row as i32, iSubItem: sub, pszText: text.as_mut_ptr(), ..std::mem::zeroed() }; SendMessageW(state.list, LVM_SETITEMTEXTW, row as usize, &mut subitem as *mut _ as isize); } }
    }
}
