///|
fn is_romance_many(op : PluralOperands) -> Bool {
  (op.e == 0 && op.i != 0L && op.i % 1000000L == 0L && op.v == 0) ||
  op.e < 0 ||
  op.e > 5
}

///|
/// CLDR v46 cardinal plural category for full 7-operand `PluralOperands`.
/// Distinguishes visible trailing zeros (e.g. English `"1"` -> `One` vs
/// `"1.0"` with `v = 1` -> `Other`) and compact exponents (e.g. French
/// `"1e6"` -> `Many`).
pub fn cardinal_operands(
  locale : @spec.Locale,
  op : PluralOperands,
) -> @spec.PluralCategory {
  let i = op.i
  let v = op.v
  let f = op.f
  let t = op.t
  let m10 = i % 10L
  let m100 = i % 100L
  let exact_int = f == 0L
  match locale.language {
    "zh"
    | "ja"
    | "ko"
    | "vi"
    | "th"
    | "id"
    | "ms"
    | "tr"
    | "my"
    | "km"
    | "lo" => Other
    "en" | "de" | "nl" | "sv" | "fi" | "et" | "gl" | "ur" | "sw" =>
      if i == 1L && v == 0 {
        One
      } else {
        Other
      }
    "da" =>
      if (i == 1L && exact_int) || (t != 0L && (i == 0L || i == 1L)) {
        One
      } else {
        Other
      }
    "no" | "nb" | "nn" | "hu" | "el" | "bg" | "eu" | "af" =>
      if i == 1L && exact_int {
        One
      } else {
        Other
      }
    "it" | "ca" =>
      if i == 1L && v == 0 {
        One
      } else if is_romance_many(op) {
        Many
      } else {
        Other
      }
    "es" =>
      if i == 1L && exact_int {
        One
      } else if is_romance_many(op) {
        Many
      } else {
        Other
      }
    "pt" =>
      match locale.region {
        Some("PT") =>
          if i == 1L && v == 0 {
            One
          } else if is_romance_many(op) {
            Many
          } else {
            Other
          }
        _ =>
          if i == 0L || i == 1L {
            One
          } else if is_romance_many(op) {
            Many
          } else {
            Other
          }
      }
    "fr" =>
      if i == 0L || i == 1L {
        One
      } else if is_romance_many(op) {
        Many
      } else {
        Other
      }
    "hy" | "hi" | "bn" | "gu" | "mr" | "kn" | "zu" | "am" | "fa" =>
      if i == 0L || (i == 1L && exact_int) {
        One
      } else {
        Other
      }
    "ru" | "uk" =>
      if v != 0 {
        Other
      } else if m10 == 1L && m100 != 11L {
        One
      } else if m10 >= 2L && m10 <= 4L && !(m100 >= 12L && m100 <= 14L) {
        Few
      } else {
        Many
      }
    "be" =>
      if !exact_int {
        Other
      } else if m10 == 1L && m100 != 11L {
        One
      } else if m10 >= 2L && m10 <= 4L && !(m100 >= 12L && m100 <= 14L) {
        Few
      } else {
        Many
      }
    "sr" | "hr" | "bs" => {
      let fm10 = f % 10L
      let fm100 = f % 100L
      if (v == 0 && m10 == 1L && m100 != 11L) || (fm10 == 1L && fm100 != 11L) {
        One
      } else if (
          v == 0 && m10 >= 2L && m10 <= 4L && !(m100 >= 12L && m100 <= 14L)
        ) ||
        (fm10 >= 2L && fm10 <= 4L && !(fm100 >= 12L && fm100 <= 14L)) {
        Few
      } else {
        Other
      }
    }
    "pl" =>
      if v != 0 {
        Other
      } else if i == 1L {
        One
      } else if m10 >= 2L && m10 <= 4L && !(m100 >= 12L && m100 <= 14L) {
        Few
      } else {
        Many
      }
    "cs" | "sk" =>
      if v != 0 {
        Many
      } else if i == 1L {
        One
      } else if i >= 2L && i <= 4L {
        Few
      } else {
        Other
      }
    "sl" =>
      if v != 0 {
        Few
      } else if m100 == 1L {
        One
      } else if m100 == 2L {
        Two
      } else if m100 == 3L || m100 == 4L {
        Few
      } else {
        Other
      }
    "lt" =>
      if f != 0L {
        Many
      } else if m10 == 1L && !(m100 >= 11L && m100 <= 19L) {
        One
      } else if m10 >= 2L && m10 <= 9L && !(m100 >= 11L && m100 <= 19L) {
        Few
      } else {
        Other
      }
    "lv" => {
      let fm10 = f % 10L
      let fm100 = f % 100L
      if (m10 == 0L && exact_int) ||
        (m100 >= 11L && m100 <= 19L && exact_int) ||
        (v == 2 && fm100 >= 11L && fm100 <= 19L) {
        Zero
      } else if (m10 == 1L && m100 != 11L && exact_int) ||
        (v == 2 && fm10 == 1L && fm100 != 11L) ||
        (v != 2 && fm10 == 1L) {
        One
      } else {
        Other
      }
    }
    "ro" =>
      if i == 1L && v == 0 {
        One
      } else if v != 0 ||
        (i == 0L && exact_int) ||
        (exact_int && m100 >= 1L && m100 <= 19L) {
        Few
      } else {
        Other
      }
    "ga" =>
      if !exact_int {
        Other
      } else if i == 1L {
        One
      } else if i == 2L {
        Two
      } else if i >= 3L && i <= 6L {
        Few
      } else if i >= 7L && i <= 10L {
        Many
      } else {
        Other
      }
    "he" | "iw" =>
      if (i == 1L && v == 0) || (i == 0L && v != 0) {
        One
      } else if i == 2L && v == 0 {
        Two
      } else {
        Other
      }
    "ar" =>
      if !exact_int {
        Other
      } else if i == 0L {
        Zero
      } else if i == 1L {
        One
      } else if i == 2L {
        Two
      } else if m100 >= 3L && m100 <= 10L {
        Few
      } else if m100 >= 11L && m100 <= 99L {
        Many
      } else {
        Other
      }
    "cy" =>
      if !exact_int {
        Other
      } else if i == 0L {
        Zero
      } else if i == 1L {
        One
      } else if i == 2L {
        Two
      } else if i == 3L {
        Few
      } else if i == 6L {
        Many
      } else {
        Other
      }
    "is" => {
      let tm10 = t % 10L
      let tm100 = t % 100L
      if (t == 0L && m10 == 1L && m100 != 11L) || (tm10 == 1L && tm100 != 11L) {
        One
      } else {
        Other
      }
    }
    _ => if i == 1L && v == 0 { One } else { Other }
  }
}

///|
/// CLDR v46 cardinal plural category for an exact decimal or compact string
/// (e.g. `"1"` -> `One`, `"1.0"` -> `Other`, `"1e6"` -> `Many` in French).
pub fn cardinal_decimal(
  locale : @spec.Locale,
  num : StringView,
) -> @spec.PluralCategory raise @spec.Refused {
  cardinal_operands(locale, PluralOperands::parse(num))
}

///|
/// CLDR v46 cardinal plural category for integer `n`. Covers East/Southeast Asian,
/// Germanic, Romance, Celtic, Baltic, Slavic, Semitic, and Indo-Aryan rule families;
/// unknown languages default to the English `one`/`other` rule.
pub fn cardinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  cardinal_operands(locale, PluralOperands::from_int(n))
}

///|
/// CLDR v46 ordinal plural category for full 7-operand `PluralOperands`.
pub fn ordinal_operands(
  locale : @spec.Locale,
  op : PluralOperands,
) -> @spec.PluralCategory {
  if op.f != 0L {
    return Other
  }
  let v = op.i
  let m10 = v % 10L
  let m100 = v % 100L
  match locale.language {
    "en" =>
      if m10 == 1L && m100 != 11L {
        One
      } else if m10 == 2L && m100 != 12L {
        Two
      } else if m10 == 3L && m100 != 13L {
        Few
      } else {
        Other
      }
    "fr" | "ga" | "ms" | "ro" | "fil" | "hy" | "vi" =>
      if v == 1L {
        One
      } else {
        Other
      }
    "sv" =>
      if (m10 == 1L || m10 == 2L) && m100 != 11L && m100 != 12L {
        One
      } else {
        Other
      }
    "it" | "sc" =>
      if v == 11L || v == 8L || v == 80L || v == 800L {
        Many
      } else {
        Other
      }
    "ca" =>
      if v == 1L || v == 3L {
        One
      } else if v == 2L {
        Two
      } else if v == 4L {
        Few
      } else {
        Other
      }
    "uk" => if m10 == 3L && m100 != 13L { Few } else { Other }
    "cy" =>
      if v == 0L || v == 7L || v == 8L || v == 9L {
        Zero
      } else if v == 1L {
        One
      } else if v == 2L {
        Two
      } else if v == 3L || v == 4L {
        Few
      } else if v == 5L || v == 6L {
        Many
      } else {
        Other
      }
    _ => Other
  }
}

///|
/// CLDR v46 ordinal plural category for integer `n`. Covers English, French,
/// Swedish, Italian, Catalan, Ukrainian, Welsh, Irish, Malay, Romanian,
/// Filipino, Armenian, and Vietnamese; other languages return `other`.
pub fn ordinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  ordinal_operands(locale, PluralOperands::from_int(n))
}

///|
/// Ordered CLDR cardinal categories used to map GNU gettext `msgstr[0..k]`
/// plural forms for `locale`.
pub fn plural_categories(locale : @spec.Locale) -> Array[@spec.PluralCategory] {
  match locale.language {
    "zh"
    | "ja"
    | "ko"
    | "vi"
    | "th"
    | "id"
    | "ms"
    | "tr"
    | "my"
    | "km"
    | "lo" => [Other]
    "ru" | "uk" | "be" | "pl" => [One, Few, Many]
    "sr" | "hr" | "bs" | "cs" | "sk" | "lt" | "ro" => [One, Few, Other]
    "sl" => [One, Two, Few, Other]
    "lv" => [Zero, One, Other]
    "he" | "iw" => [One, Two, Other]
    "ga" => [One, Two, Few, Many, Other]
    "ar" | "cy" => [Zero, One, Two, Few, Many, Other]
    _ => [One, Other]
  }
}
