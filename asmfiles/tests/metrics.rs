use asmfiles::metrics::percentile;

#[test]
fn percentiles_are_order_independent() {
    let mut values = vec![5, 1, 4, 2, 3];
    assert_eq!(percentile(&mut values, 0.50), Some(3));
    assert_eq!(percentile(&mut values, 0.95), Some(5));
}
