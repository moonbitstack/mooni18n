///|
/// CLDR v46 plural range resolution combining the `start` and `end` plural
/// categories of a numeric interval (e.g. `"1–2 days"` -> `Other` in English,
/// `"0–1"` -> `One` in French, `"1–1"` -> `Few` in Slovenian).
pub fn plural_range(
  locale : @spec.Locale,
  start : @spec.PluralCategory,
  end : @spec.PluralCategory,
) -> @spec.PluralCategory {
  match cldr_plural_range_override(locale.language, start, end) {
    Some(cat) => cat
    None => end
  }
}

///|
/// Resolve the CLDR plural category for a numeric range `[start, end]` given
/// two `PluralOperands` values.
pub fn plural_range_operands(
  locale : @spec.Locale,
  start : PluralOperands,
  end : PluralOperands,
) -> @spec.PluralCategory {
  plural_range(
    locale,
    cardinal_operands(locale, start),
    cardinal_operands(locale, end),
  )
}
