use std::env;

fn main() {
    let mut args = env::args().skip(1);
    match args.next().as_deref() {
        Some("--version") => println!("asmfiles {}", env!("CARGO_PKG_VERSION")),
        Some("--help") | None => print_help(),
        Some(other) => {
            println!("unknown argument: {other}");
            print_help();
        }
    }
}

fn print_help() {
    println!("ASMFiles explorer\n  asmfiles --version\n  asmfiles --help\n  asmfiles --cli <path>");
}
