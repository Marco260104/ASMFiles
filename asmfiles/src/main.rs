use std::env;
use std::path::PathBuf;
use std::process::ExitCode;

use asmfiles::{Dialog, Reader, UiModel, filter_commands, shortcut, ViewMode};

fn main() -> ExitCode {
    let args: Vec<String> = env::args().skip(1).collect();
    match args.first().map(String::as_str) {
        Some("--version") => {
            println!("asmfiles {}", env!("CARGO_PKG_VERSION"));
            ExitCode::SUCCESS
        }
        Some("--help") | None => {
            println!("ASMFiles explorer\n  asmfiles --version\n  asmfiles --help\n  asmfiles --cli <path>\n  asmfiles --command <text>");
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
        Some(other) => {
            eprintln!("unknown argument: {other}");
            ExitCode::from(2)
        }
    }
}
