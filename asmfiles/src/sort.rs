use std::cmp::Ordering;

use crate::{Entry, EntrySorter};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SortField {
    Name,
    Size,
    Kind,
}

#[derive(Debug, Clone, Copy)]
pub struct NaturalSorter {
    pub field: SortField,
    pub descending: bool,
}

impl EntrySorter for NaturalSorter {
    fn sort(&self, entries: &mut [Entry]) {
        entries.sort_by(|left, right| {
            let base = match self.field {
                SortField::Name => natural_cmp(&left.name, &right.name),
                SortField::Size => left.size.cmp(&right.size),
                SortField::Kind => format!("{:?}", left.kind).cmp(&format!("{:?}", right.kind)),
            };
            if self.descending { base.reverse() } else { base }
        });
    }
}

pub fn natural_cmp(left: &str, right: &str) -> Ordering {
    let mut a = left.as_bytes();
    let mut b = right.as_bytes();
    while !a.is_empty() && !b.is_empty() {
        if a[0].is_ascii_digit() && b[0].is_ascii_digit() {
            let ai = a.iter().take_while(|c| c.is_ascii_digit()).count();
            let bi = b.iter().take_while(|c| c.is_ascii_digit()).count();
            let an = std::str::from_utf8(&a[..ai]).unwrap_or_default().trim_start_matches('0');
            let bn = std::str::from_utf8(&b[..bi]).unwrap_or_default().trim_start_matches('0');
            let by_len = an.len().cmp(&bn.len());
            let order = by_len.then_with(|| an.cmp(bn));
            if order != Ordering::Equal {
                return order;
            }
            a = &a[ai..];
            b = &b[bi..];
        } else {
            let order = a[0].to_ascii_lowercase().cmp(&b[0].to_ascii_lowercase());
            if order != Ordering::Equal {
                return order;
            }
            a = &a[1..];
            b = &b[1..];
        }
    }
    left.cmp(right)
}
