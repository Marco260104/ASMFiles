use asmfiles::{CancellationToken, FsError, PathGuard, normalize_user_path};
use std::path::Path;

#[test]
fn rejects_traversal_names_and_normalizes_parent() {
    assert!(matches!(PathGuard::validate_name(".."), Err(FsError::InvalidName(_))));
    let path = normalize_user_path(Path::new("a/b/../c")).expect("path");
    assert!(path.ends_with(Path::new("c")));
}

#[test]
fn cancellation_is_cooperative() {
    let token = CancellationToken::new();
    assert!(token.check().is_ok());
    token.cancel();
    assert!(matches!(token.check(), Err(FsError::Cancelled)));
}
