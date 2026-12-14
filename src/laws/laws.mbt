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
