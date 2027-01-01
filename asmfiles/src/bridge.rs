use std::path::PathBuf;
use std::sync::{Arc, mpsc::{self, Receiver, Sender}};
use std::thread;

use crate::{CancellationToken, Entry, FsError, FsResult, Mutator, Preview, Previewer, Reader, SearchOptions};

/// Render-thread-safe request envelope. No filesystem call is performed by the sender.
#[derive(Debug)]
pub enum UiRequest {
    List { path: PathBuf, request_id: u64 },
    Preview { path: PathBuf, request_id: u64 },
    Search { root: PathBuf, query: String, options: SearchOptions, cancel: CancellationToken, request_id: u64 },
    Mutate { operation: MutationRequest },
}

#[derive(Debug)]
pub enum MutationRequest {
    CreateFile { parent: PathBuf, name: String, bytes: Vec<u8> },
    CreateDir { parent: PathBuf, name: String },
    Rename { source: PathBuf, destination: PathBuf },
    Duplicate { source: PathBuf, destination: PathBuf },
    Trash { source: PathBuf, trash_dir: PathBuf },
}

#[derive(Debug)]
pub enum UiEvent {
    Listed { path: PathBuf, request_id: u64, result: FsResult<Vec<Entry>> },
    Previewed { path: PathBuf, request_id: u64, result: FsResult<Preview> },
    Found { request_id: u64, result: FsResult<Vec<Entry>> },
    Mutated { operation: &'static str, result: FsResult<PathBuf> },
    Failed(String),
}

type WakeCallback = Arc<dyn Fn() + Send + Sync>;
type SharedWake = Arc<std::sync::Mutex<Option<WakeCallback>>>;

pub struct Worker {
    requests: Sender<UiRequest>,
    events: Receiver<UiEvent>,
    wake: SharedWake,
}

impl Worker {
    pub fn spawn() -> Self {
        let (request_tx, request_rx) = mpsc::channel::<UiRequest>();
        let (event_tx, event_rx) = mpsc::channel::<UiEvent>();
        let waker: SharedWake = Arc::new(std::sync::Mutex::new(None));
        let worker_waker = Arc::clone(&waker);
        thread::Builder::new().name("asmfiles-io".to_owned()).spawn(move || worker_loop(request_rx, event_tx, worker_waker)).expect("spawn io worker");
        Self { requests: request_tx, events: event_rx, wake: waker }
    }

    /// Installs an event-driven wake callback so the render loop need not poll.
    pub fn install_waker(&self, waker: impl Fn() + Send + Sync + 'static) {
        if let Ok(mut guard) = self.wake.lock() { *guard = Some(Arc::new(waker)); }
    }

    pub fn send(&self, request: UiRequest) -> bool {
        self.requests.send(request).is_ok()
    }

    pub fn try_recv(&self) -> Option<UiEvent> {
        self.events.try_recv().ok()
    }
}

fn worker_loop(requests: Receiver<UiRequest>, events: Sender<UiEvent>, wake: SharedWake) {
    while let Ok(request) = requests.recv() {
        let event = match request {
            UiRequest::List { path, request_id } => {
                crate::metrics::record_fs_traversal();
                let result = Reader::default().collect(&path, &CancellationToken::new());
                crate::metrics::record_worker_event();
                UiEvent::Listed { path, request_id, result }
            }
            UiRequest::Preview { path, request_id } => {
                let result = Previewer.inspect(&path, 64 * 1024);
                crate::metrics::record_worker_event();
                UiEvent::Previewed { path, request_id, result }
            }
            UiRequest::Search { root, query, options, cancel, request_id } => {
                let result = crate::search::search(&root, &query, &options, &cancel);
                crate::metrics::record_worker_event();
                UiEvent::Found { request_id, result }
            }
            UiRequest::Mutate { operation } => {
                let (name, result) = match operation {
                    MutationRequest::CreateFile { parent, name, bytes } => ("create-file", Mutator::create_file(&parent, &name, &bytes)),
                    MutationRequest::CreateDir { parent, name } => ("create-dir", Mutator::create_dir(&parent, &name)),
                    MutationRequest::Rename { source, destination } => ("rename", Mutator::rename(&source, &destination).map(|_| destination)),
                    MutationRequest::Duplicate { source, destination } => ("duplicate", Mutator::duplicate(&source, &destination).map(|_| destination)),
                    MutationRequest::Trash { source, trash_dir } => ("trash", Mutator::trash(&source, &trash_dir)),
                };
                crate::metrics::record_worker_event();
                UiEvent::Mutated { operation: name, result }
            }
        };
        if events.send(event).is_err() { break; }
        if let Some(callback) = wake.lock().ok().and_then(|guard| guard.clone()) { callback(); }
    }
}

/// A headless dispatcher makes the same commands testable without opening a window.
pub struct HeadlessBus {
    pub worker: Worker,
}

impl Default for HeadlessBus {
    fn default() -> Self { Self::new() }
}

impl HeadlessBus {
    pub fn new() -> Self { Self { worker: Worker::spawn() } }
    pub fn submit(&self, request: UiRequest) { let _ = self.worker.send(request); }
    pub fn receive(&self) -> Vec<UiEvent> {
        let mut events = Vec::new();
        while let Some(event) = self.worker.try_recv() { events.push(event); }
        events
    }
    pub fn wait_for_list(&self, request_id: u64) -> FsResult<Vec<Entry>> {
        for _ in 0..1000 { let event = self.worker.events.recv_timeout(std::time::Duration::from_millis(10)); if let Ok(UiEvent::Listed { request_id: id, result, .. }) = event && id == request_id { return result; } }
        Err(FsError::Transaction("worker list response timed out".to_owned()))
    }
}

