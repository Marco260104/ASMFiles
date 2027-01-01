use std::fs;
use std::path::Path;

use crate::navigation::{ExplorerState, Tab};
use crate::{FsError, FsResult, Mutator};

/// Small line-based persistence avoids external serialization dependencies and keeps layout records bounded.
pub fn encode(state: &ExplorerState) -> String {
    let mut output = String::from("asmfiles-session-v1\n");
    for tab in &state.tabs {
        output.push_str("TAB ");
        output.push_str(&tab.path.to_string_lossy().replace('\n', " "));
        output.push('\n');
    }
    output.push_str("ACTIVE ");
    output.push_str(&state.active.to_string());
    output.push('\n');
    output.push_str("SPLIT ");
    output.push_str(if state.split { "1" } else { "0" });
    output.push('\n');
    output
}

pub fn decode(input: &str) -> FsResult<ExplorerState> {
    let mut lines = input.lines();
    if lines.next() != Some("asmfiles-session-v1") {
        return Err(FsError::CorruptPayload { path: Path::new("session").to_path_buf(), reason: "unknown session header".to_owned() });
    }
    let mut tabs = Vec::new();
    let mut active = 0usize;
    let mut split = false;
    for line in lines {
        if let Some(path) = line.strip_prefix("TAB ") {
            tabs.push(Tab::new(path.to_owned().into()));
        } else if let Some(value) = line.strip_prefix("ACTIVE ") {
            active = value.parse().map_err(|_| FsError::CorruptPayload { path: "session".into(), reason: "invalid active tab".to_owned() })?;
        } else if let Some(value) = line.strip_prefix("SPLIT ") {
            split = value == "1";
        }
    }
    if tabs.is_empty() {
        return Err(FsError::CorruptPayload { path: "session".into(), reason: "no tabs".to_owned() });
    }
    active = active.min(tabs.len() - 1);
    Ok(ExplorerState { tabs, active, split })
}

pub fn persist(state: &ExplorerState, destination: &Path) -> FsResult<()> {
    Mutator::atomic_write(destination, encode(state).as_bytes())?;
    Ok(())
}

pub fn restore(source: &Path) -> FsResult<ExplorerState> {
    let contents = fs::read_to_string(source).map_err(|e| FsError::from_io(source, e))?;
    decode(&contents)
}
