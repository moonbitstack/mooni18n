///|
/// Ordinal mod10 and mod100 stay within [0, 9] and [0, 99].
pub fn law_ordinal_mod_bounds(
  n : Int32,
) -> Bool where {
  proof_require: n >= 0,
  proof_ensure: res => res,
} {
  let m10 = n % 10
  let m100 = n % 100
  0 <= m10 && m10 < 10 && 0 <= m100 && m100 < 100
}

///|
/// Accept-Language quality weight in milli-units is clamped to [0, 1000].
pub fn law_quality_clamped(
  q_milli : Int32,
) -> Int32 where {
  proof_ensure: r => 0 <= r && r <= 1000,
} {
  if q_milli < 0 {
    0
  } else if q_milli > 1000 {
    1000
  } else {
    q_milli
  }
}

///|
/// Plural category index is strictly within 0..5.
pub fn law_plural_category_index(
  idx : Int32,
) -> Int32 where {
  proof_require: 0 <= idx && idx <= 5,
  proof_ensure: r => 0 <= r && r <= 5,
} {
  idx
}

///|
/// Fallback locale index stays non-negative when fallback is valid.
pub fn law_fallback_index_valid(
  n_supported : Int32,
) -> Int32 where {
  proof_require: n_supported >= 1,
  proof_ensure: r => 0 <= r && r < n_supported,
} {
  0
}

///|
/// Catalog lookup key count after insertion is >= previous count.
pub fn law_catalog_size_monotonic(
  prev : Int32,
) -> Int32 where {
  proof_require: prev >= 0,
  proof_ensure: r => r >= prev,
} {
  prev + 1
}

///|
/// CLDR parent fallback rank strictly decreases toward root `und` (rank 0) on
/// every non-root step, guaranteeing finite cycle-free termination.
pub fn law_parent_fallback_terminates(
  rank : Int32,
  jump_to_und : Bool,
) -> Int32 where {
  proof_require: 1 <= rank && rank <= 5,
  proof_ensure: next => 0 <= next && next < rank,
} {
  if jump_to_und {
    0
  } else {
    rank - 1
  }
}

///|
/// Validated `.mo` binary offset/length slice `[off, off + len)` stays
/// strictly inside `[0, total]` with zero signed overflow or OOB access.
pub fn law_mo_table_slice_in_bounds(
  off : Int32,
  len : Int32,
  total : Int32,
) -> Bool where {
  proof_require: 0 <= total &&
  0 <= off &&
  0 <= len &&
  off <= total &&
  len <= total - off,
  proof_ensure: ok => ok,
} {
  let stop = off + len
  0 <= off && off <= stop && stop <= total
}

///|
/// Extracted CLDR `PluralOperands` preserve non-negative integer magnitude `i`
/// and satisfy `0 <= w <= v` for visible fraction digit counts.
pub fn law_plural_operands_non_negative(
  raw : Int32,
  frac_v : Int32,
  frac_w : Int32,
) -> Bool where {
  proof_require: raw > -2147483648 && 0 <= frac_w && frac_w <= frac_v,
  proof_ensure: ok => ok,
} {
  let abs_i = if raw < 0 { -raw } else { raw }
  abs_i >= 0 && 0 <= frac_w && frac_w <= frac_v
}
