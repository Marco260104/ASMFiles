use asmfiles::natural_cmp;
use std::cmp::Ordering;

#[test]
fn natural_order_handles_numbers_case_and_zero_width() {
    assert_eq!(natural_cmp("file2.txt", "file10.txt"), Ordering::Less);
    assert_eq!(natural_cmp("File10.txt", "file10.txt"), Ordering::Less);
    assert_eq!(natural_cmp("file0010.txt", "file10.txt"), Ordering::Less);
    assert_eq!(natural_cmp("a", "a"), Ordering::Equal);
}
