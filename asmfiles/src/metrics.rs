use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{Duration, Instant};

static ALLOCATED: AtomicU64 = AtomicU64::new(0);
static ALLOCATIONS: AtomicU64 = AtomicU64::new(0);
static COPIES: AtomicU64 = AtomicU64::new(0);
static WORKER_EVENTS: AtomicU64 = AtomicU64::new(0);
static FS_TRAVERSALS: AtomicU64 = AtomicU64::new(0);
static GUI_FRAMES: AtomicU64 = AtomicU64::new(0);
static GUI_FRAME_TOTAL_US: AtomicU64 = AtomicU64::new(0);
static GUI_FRAME_LAST_US: AtomicU64 = AtomicU64::new(0);
static GUI_FRAME_MAX_US: AtomicU64 = AtomicU64::new(0);

/// Counting allocator used by the optional `--bench` harness; no unsafe code in feature modules.
pub struct CountingAllocator;

unsafe impl GlobalAlloc for CountingAllocator {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        ALLOCATIONS.fetch_add(1, Ordering::Relaxed);
        ALLOCATED.fetch_add(layout.size() as u64, Ordering::Relaxed);
        unsafe { System.alloc(layout) }
    }

    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        unsafe { System.dealloc(ptr, layout) }
    }

    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, new_size: usize) -> *mut u8 {
        ALLOCATED.fetch_add(new_size.saturating_sub(layout.size()) as u64, Ordering::Relaxed);
        unsafe { System.realloc(ptr, layout, new_size) }
    }
}

pub fn allocated_bytes() -> u64 {
    ALLOCATED.load(Ordering::Relaxed)
}

pub fn allocation_count() -> u64 {
    ALLOCATIONS.load(Ordering::Relaxed)
}

pub fn add_copied(bytes: u64) {
    COPIES.fetch_add(bytes, Ordering::Relaxed);
}

pub fn copied_bytes() -> u64 {
    COPIES.load(Ordering::Relaxed)
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct EventCounters {
    pub worker_events: u64,
    pub fs_traversals: u64,
    pub gui_frames: u64,
    pub gui_frame_total_us: u64,
    pub gui_frame_last_us: u64,
    pub gui_frame_max_us: u64,
}

pub fn record_worker_event() { WORKER_EVENTS.fetch_add(1, Ordering::Relaxed); }
pub fn record_fs_traversal() { FS_TRAVERSALS.fetch_add(1, Ordering::Relaxed); }

pub fn record_gui_frame(elapsed: Duration) {
    let micros = elapsed.as_micros().min(u64::MAX as u128) as u64;
    GUI_FRAMES.fetch_add(1, Ordering::Relaxed);
    GUI_FRAME_TOTAL_US.fetch_add(micros, Ordering::Relaxed);
    GUI_FRAME_LAST_US.store(micros, Ordering::Relaxed);
    GUI_FRAME_MAX_US.fetch_max(micros, Ordering::Relaxed);
}

pub fn event_counters() -> EventCounters {
    EventCounters { worker_events: WORKER_EVENTS.load(Ordering::Relaxed), fs_traversals: FS_TRAVERSALS.load(Ordering::Relaxed), gui_frames: GUI_FRAMES.load(Ordering::Relaxed), gui_frame_total_us: GUI_FRAME_TOTAL_US.load(Ordering::Relaxed), gui_frame_last_us: GUI_FRAME_LAST_US.load(Ordering::Relaxed), gui_frame_max_us: GUI_FRAME_MAX_US.load(Ordering::Relaxed) }
}

pub fn percentile(samples: &mut [u64], percentile: f64) -> Option<u64> {
    if samples.is_empty() {
        return None;
    }
    samples.sort_unstable();
    let index = (((samples.len().saturating_sub(1)) as f64) * percentile).round() as usize;
    samples.get(index).copied()
}

pub fn elapsed_micros(start: Instant) -> u64 {
    start.elapsed().as_micros().min(u64::MAX as u128) as u64
}

pub const fn benchmark_warmup() -> usize {
    1
}

pub const fn benchmark_runs() -> usize {
    3
}

pub fn timed<T>(operation: impl FnOnce() -> T) -> (T, Duration) {
    let start = Instant::now();
    let value = operation();
    (value, start.elapsed())
}
