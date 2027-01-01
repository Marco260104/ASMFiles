use std::env;
use std::path::PathBuf;
use std::process::ExitCode;

#[global_allocator]
static GLOBAL: asmfiles::metrics::CountingAllocator = asmfiles::metrics::CountingAllocator;

use std::time::Instant;

use asmfiles::{CancellationToken, Dialog, Reader, UiModel, filter_commands, shortcut, ViewMode};

fn main() -> ExitCode {
    let args: Vec<String> = env::args().skip(1).collect();
    match args.first().map(String::as_str) {
        Some("--version") => {
            println!("asmfiles {}", env!("CARGO_PKG_VERSION"));
            ExitCode::SUCCESS
        }
        Some("--gui") => {
            let path = PathBuf::from(args.get(1).cloned().unwrap_or_else(|| std::env::current_dir().map(|p| p.to_string_lossy().into_owned()).unwrap_or_else(|_| ".".to_owned())));
            #[cfg(windows)]
            match asmfiles::win32::run(path) {
                Ok(()) => ExitCode::SUCCESS,
                Err(error) => { eprintln!("Win32 GUI startup failed: {error}"); ExitCode::from(1) }
            }
            #[cfg(not(windows))]
            {
                #[cfg(feature = "egui")]
                {
                    let mut native_options = eframe::NativeOptions::default();
                    native_options.viewport = native_options.viewport.with_inner_size(eframe::egui::vec2(1180.0, 760.0)).with_min_inner_size(eframe::egui::vec2(900.0, 560.0));
                    match eframe::run_native("ASMFiles Explorer", native_options, Box::new(move |_cc| Ok(Box::new(asmfiles::gui::ExplorerApp::new(path))))) {
                        Ok(()) => ExitCode::SUCCESS,
                        Err(error) => { eprintln!("GUI startup failed: {error}"); ExitCode::from(1) }
                    }
                }
                #[cfg(not(feature = "egui"))]
                { let _ = path; eprintln!("No GUI backend is enabled on this target; use --cli or enable feature egui"); ExitCode::from(2) }
            }
        }
        Some("--gui-egui") => {
            #[cfg(feature = "egui")]
            {
                let path = PathBuf::from(args.get(1).cloned().unwrap_or_else(|| std::env::current_dir().map(|p| p.to_string_lossy().into_owned()).unwrap_or_else(|_| ".".to_owned())));
                let mut native_options = eframe::NativeOptions::default();
                native_options.viewport = native_options.viewport.with_inner_size(eframe::egui::vec2(1180.0, 760.0)).with_min_inner_size(eframe::egui::vec2(900.0, 560.0));
                match eframe::run_native("ASMFiles Explorer (egui)", native_options, Box::new(move |_cc| Ok(Box::new(asmfiles::gui::ExplorerApp::new(path))))) {
                    Ok(()) => ExitCode::SUCCESS,
                    Err(error) => { eprintln!("egui GUI startup failed: {error}"); ExitCode::from(1) }
                }
            }
            #[cfg(not(feature = "egui"))]
            { eprintln!("egui backend was not built; rebuild with --features egui"); ExitCode::from(2) }
        }
        Some("--help") | None => {
            println!("ASMFiles explorer\n  asmfiles --version\n  asmfiles --help\n  asmfiles --cli <path>\n  asmfiles --command <text>\n  asmfiles --bench <path>\n  asmfiles --gui [path] (Win32 ComCtl32)\n  asmfiles --gui-egui [path] (optional eframe/glow)");
            ExitCode::SUCCESS
        }
        Some("--metrics") => {
            let events = asmfiles::metrics::event_counters();
            println!("worker_events={} fs_traversals={} gui_frames={} gui_frame_total_us={} gui_frame_last_us={} gui_frame_max_us={}", events.worker_events, events.fs_traversals, events.gui_frames, events.gui_frame_total_us, events.gui_frame_last_us, events.gui_frame_max_us);
            ExitCode::SUCCESS
        }
        Some("--command") => {
            let query = args.get(1).map(String::as_str).unwrap_or_default();
            for (label, command) in filter_commands(query) {
                println!("{label} -> {command:?}");
            }
            ExitCode::SUCCESS
        }
        Some("--cli") => {
            let Some(path) = args.get(1) else {
                eprintln!("--cli requires a directory path");
                return ExitCode::from(2);
            };
            let path = PathBuf::from(path);
            let mut ui = UiModel::new(path.clone());
            ui.view = ViewMode::Details;
            ui.dialog = Dialog::None;
            match Reader::default().collect(&path, &asmfiles::CancellationToken::new()) {
                Ok(mut entries) => {
                    ui.visible_entries(&mut entries);
                    print!("{}", ui.render_text(&entries));
                    ExitCode::SUCCESS
                }
                Err(error) => {
                    eprintln!("{error}");
                    ExitCode::from(1)
                }
            }
        }
        Some("--key") => {
            match args.get(1).and_then(|value| shortcut(value)) {
                Some(command) => {
                    println!("{command:?}");
                    ExitCode::SUCCESS
                }
                None => {
                    println!("unbound");
                    ExitCode::SUCCESS
                }
            }
        }
        Some("--bench") => {
            let Some(path) = args.get(1) else {
                eprintln!("--bench requires a directory path");
                return ExitCode::from(2);
            };
            let path = PathBuf::from(path);
            let reader = Reader::default();
            let token = CancellationToken::new();
            let warmup = reader.collect(&path, &token);
            if let Err(error) = warmup {
                eprintln!("{error}");
                return ExitCode::from(1);
            }
            let mut samples = Vec::with_capacity(asmfiles::metrics::benchmark_runs());
            for _ in 0..asmfiles::metrics::benchmark_runs() {
                let start = Instant::now();
                match reader.collect(&path, &token) {
                    Ok(_) => samples.push(start.elapsed().as_micros() as u64),
                    Err(error) => {
                        eprintln!("{error}");
                        return ExitCode::from(1);
                    }
                }
            }
            let p50 = asmfiles::metrics::percentile(&mut samples, 0.50).unwrap_or_default();
            let p95 = asmfiles::metrics::percentile(&mut samples, 0.95).unwrap_or_default();
            println!("runs={} allocated_bytes={} allocations={} p50_us={} p95_us={}", samples.len(), asmfiles::metrics::allocated_bytes(), asmfiles::metrics::allocation_count(), p50, p95);
            ExitCode::SUCCESS
        }
        Some(other) => {
            eprintln!("unknown argument: {other}");
            ExitCode::from(2)
        }
    }
}
