use std::collections::{HashMap, VecDeque};
use std::path::PathBuf;
use std::sync::Mutex;
use std::time::{Duration, Instant};

use crate::Entry;

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct CacheStats {
    pub entries: usize,
    pub hits: u64,
    pub misses: u64,
    pub evictions: u64,
}

/// Bounded LRU+TTL metadata cache. Values are metadata only, never source file contents.
#[derive(Debug)]
pub struct EntryCache {
    capacity: usize,
    ttl: Duration,
    inner: Mutex<Inner>,
}

#[derive(Debug)]
struct Inner {
    values: HashMap<PathBuf, Slot>,
    order: VecDeque<PathBuf>,
    stats: CacheStats,
}

#[derive(Debug)]
struct Slot {
    entries: Vec<Entry>,
    inserted: Instant,
    snapshot: Option<crate::identity::DirectorySnapshot>,
}

impl EntryCache {
    pub fn new(capacity: usize, ttl: Duration) -> Self {
        Self { capacity: capacity.max(1), ttl, inner: Mutex::new(Inner { values: HashMap::new(), order: VecDeque::new(), stats: CacheStats::default() }) }
    }

    pub fn get(&self, path: &PathBuf) -> Option<Vec<Entry>> {
        let mut inner = self.inner.lock().unwrap_or_else(|p| p.into_inner());
        let expired = inner.values.get(path).is_some_and(|slot| slot.inserted.elapsed() > self.ttl);
        if expired {
            inner.values.remove(path);
            inner.stats.misses += 1;
            return None;
        }
        let stale = inner.values.get(path).is_some_and(|slot| slot.snapshot.as_ref().is_some_and(|old| crate::identity::snapshot(path).is_ok_and(|fresh| fresh != *old)));
        if stale {
            inner.values.remove(path);
            inner.order.retain(|item| item != path);
            inner.stats.misses += 1;
            return None;
        }
        if inner.values.contains_key(path) {
            // The directory's OS metadata is the freshness predicate; invalidate before marking a hit.
            let fresh = inner.values.get(path).and_then(|slot| slot.snapshot.as_ref()).is_none_or(|old| crate::identity::snapshot(path).is_ok_and(|current| current == *old));
            if !fresh {
                inner.values.remove(path);
                inner.order.retain(|item| item != path);
                inner.stats.misses += 1;
                return None;
            }
            inner.stats.hits += 1;
            let value = inner.values.get(path).map(|slot| slot.entries.clone()).unwrap_or_default();
            inner.order.retain(|item| item != path);
            inner.order.push_back(path.clone());
            return Some(value);
        }
        inner.stats.misses += 1;
        None
    }

    pub fn put(&self, path: PathBuf, entries: Vec<Entry>) {
        let mut inner = self.inner.lock().unwrap_or_else(|p| p.into_inner());
        if inner.values.contains_key(&path) {
            inner.order.retain(|item| item != &path);
        }
        inner.order.push_back(path.clone());
        let snapshot = crate::identity::snapshot(&path).ok();
        inner.values.insert(path, Slot { entries, inserted: Instant::now(), snapshot });
        while inner.values.len() > self.capacity {
            if let Some(oldest) = inner.order.pop_front() {
                inner.values.remove(&oldest);
                inner.stats.evictions += 1;
            } else {
                break;
            }
        }
    }

    pub fn invalidate(&self, path: &PathBuf) {
        let mut inner = self.inner.lock().unwrap_or_else(|p| p.into_inner());
        inner.values.remove(path);
        inner.order.retain(|item| item != path);
    }

    pub fn clear(&self) {
        let mut inner = self.inner.lock().unwrap_or_else(|p| p.into_inner());
        inner.values.clear();
        inner.order.clear();
    }

    pub fn stats(&self) -> CacheStats {
        let inner = self.inner.lock().unwrap_or_else(|p| p.into_inner());
        CacheStats { entries: inner.values.len(), ..inner.stats }
    }

    pub fn hit_ratio(&self) -> Option<f64> {
        let stats = self.stats();
        let lookups = stats.hits + stats.misses;
        if lookups == 0 { None } else { Some(stats.hits as f64 / lookups as f64) }
    }
}
