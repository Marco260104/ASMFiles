use asmfiles::{HeadlessBus, SearchOptions, UiRequest};
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn root(label: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("asmfiles-bridge-{label}-{}-{}", std::process::id(), SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()));
    fs::create_dir_all(&root).expect("root");
    root
}

#[test]
fn headless_bus_completes_list_search_and_preview_requests() {
    let root = root("events");
    fs::write(root.join("needle.txt"), b"payload").expect("file");
    let bus = HeadlessBus::new();
    bus.submit(UiRequest::List { path: root.clone(), request_id: 7 });
    let listed = bus.wait_for_list(7).expect("list");
    assert_eq!(listed.len(), 1);
    bus.submit(UiRequest::Search { root: root.clone(), query: "needle".to_owned(), options: SearchOptions::default(), cancel: asmfiles::CancellationToken::new(), request_id: 8 });
    let events = loop { let events = bus.receive(); if events.iter().any(|e| matches!(e, asmfiles::UiEvent::Found { request_id: 8, .. })) { break events; } };
    assert!(events.iter().any(|event| matches!(event, asmfiles::UiEvent::Found { request_id: 8, result: Ok(items) } if items.len() == 1)));
    bus.submit(UiRequest::Preview { path: root.join("needle.txt"), request_id: 9 });
    let events = loop { let events = bus.receive(); if events.iter().any(|e| matches!(e, asmfiles::UiEvent::Previewed { request_id: 9, .. })) { break events; } };
    assert!(events.iter().any(|event| matches!(event, asmfiles::UiEvent::Previewed { request_id: 9, result: Ok(preview), .. } if preview.kind == asmfiles::PreviewKind::Text)));
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn headless_bus_dispatches_mutation_off_the_render_thread() {
    let root = root("mutate");
    let bus = HeadlessBus::new();
    bus.submit(UiRequest::Mutate { operation: asmfiles::MutationRequest::CreateFile { parent: root.clone(), name: "new.txt".to_owned(), bytes: b"x".to_vec() } });
    let events = loop { let events = bus.receive(); if events.iter().any(|e| matches!(e, asmfiles::UiEvent::Mutated { .. })) { break events; } };
    assert!(events.iter().any(|event| matches!(event, asmfiles::UiEvent::Mutated { result: Ok(path), .. } if path.ends_with("new.txt"))));
    assert_eq!(fs::read(root.join("new.txt")).expect("file"), b"x");
    let _ = fs::remove_dir_all(&root);
}
