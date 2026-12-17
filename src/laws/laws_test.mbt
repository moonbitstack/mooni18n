///|
test "laws hold at boundary inputs" {
  assert_eq(@laws.law_ordinal_mod_bounds(0), true)
  assert_eq(@laws.law_ordinal_mod_bounds(99), true)
  assert_eq(@laws.law_quality_clamped(-5), 0)
  assert_eq(@laws.law_quality_clamped(500), 500)
  assert_eq(@laws.law_quality_clamped(1001), 1000)
  assert_eq(@laws.law_plural_category_index(0), 0)
  assert_eq(@laws.law_plural_category_index(5), 5)
  assert_eq(@laws.law_fallback_index_valid(1), 0)
  assert_eq(@laws.law_fallback_index_valid(4), 0)
  assert_eq(@laws.law_catalog_size_monotonic(0), 1)
  assert_eq(@laws.law_catalog_size_monotonic(7), 8)
}
