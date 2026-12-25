///|
/// CLDR v46 cardinal plural category for integer `n`. Covers East/Southeast Asian,
/// Germanic, Romance, Celtic, Baltic, Slavic, Semitic, and Indo-Aryan rule families;
/// unknown languages default to the English `one`/`other` rule.
pub fn cardinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  let v = if n < 0 { -n } else { n }
  let m10 = v % 10
  let m100 = v % 100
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
    "en"
    | "de"
    | "nl"
    | "sv"
    | "da"
    | "no"
    | "nb"
    | "nn"
    | "fi"
    | "et"
    | "hu"
    | "it"
    | "es"
    | "ca"
    | "el"
    | "bg"
    | "eu"
    | "af" => if v == 1 { One } else { Other }
    "pt" =>
      match locale.region {
        Some("PT") => if v == 1 { One } else { Other }
        _ => if v == 0 || v == 1 { One } else { Other }
      }
    "fr" | "hy" | "hi" | "bn" | "gu" | "mr" | "kn" | "zu" | "am" | "fa" =>
      if v == 0 || v == 1 {
        One
      } else {
        Other
      }
    "ru" | "uk" | "be" =>
      if m10 == 1 && m100 != 11 {
        One
      } else if m10 >= 2 && m10 <= 4 && !(m100 >= 12 && m100 <= 14) {
        Few
      } else {
        Many
      }
    "sr" | "hr" | "bs" =>
      if m10 == 1 && m100 != 11 {
        One
      } else if m10 >= 2 && m10 <= 4 && !(m100 >= 12 && m100 <= 14) {
        Few
      } else {
        Other
      }
    "pl" =>
      if v == 1 {
        One
      } else if m10 >= 2 && m10 <= 4 && !(m100 >= 12 && m100 <= 14) {
        Few
      } else {
        Many
      }
    "cs" | "sk" =>
      if v == 1 {
        One
      } else if v >= 2 && v <= 4 {
        Few
      } else {
        Other
      }
    "sl" =>
      if m100 == 1 {
        One
      } else if m100 == 2 {
        Two
      } else if m100 == 3 || m100 == 4 {
        Few
      } else {
        Other
      }
    "lt" =>
      if m10 == 1 && !(m100 >= 11 && m100 <= 19) {
        One
      } else if m10 >= 2 && m10 <= 9 && !(m100 >= 11 && m100 <= 19) {
        Few
      } else {
        Other
      }
    "lv" =>
      if m10 == 0 || (m100 >= 11 && m100 <= 19) {
        Zero
      } else if m10 == 1 && m100 != 11 {
        One
      } else {
        Other
      }
    "ro" =>
      if v == 1 {
        One
      } else if v == 0 || (m100 >= 1 && m100 <= 19) {
        Few
      } else {
        Other
      }
    "ga" =>
      if v == 1 {
        One
      } else if v == 2 {
        Two
      } else if v >= 3 && v <= 6 {
        Few
      } else if v >= 7 && v <= 10 {
        Many
      } else {
        Other
      }
    "he" | "iw" => if v == 1 { One } else if v == 2 { Two } else { Other }
    "ar" =>
      if v == 0 {
        Zero
      } else if v == 1 {
        One
      } else if v == 2 {
        Two
      } else if m100 >= 3 && m100 <= 10 {
        Few
      } else if m100 >= 11 && m100 <= 99 {
        Many
      } else {
        Other
      }
    "cy" =>
      if v == 0 {
        Zero
      } else if v == 1 {
        One
      } else if v == 2 {
        Two
      } else if v == 3 {
        Few
      } else if v == 6 {
        Many
      } else {
        Other
      }
    _ => if v == 1 { One } else { Other }
  }
}

///|
/// CLDR v46 ordinal plural category for integer `n`. Covers English, French,
/// Swedish, Italian, Catalan, Ukrainian, Welsh, Irish, Malay, Romanian,
/// Filipino, Armenian, and Vietnamese; other languages return `other`.
pub fn ordinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  let v = if n < 0 { -n } else { n }
  let m10 = v % 10
  let m100 = v % 100
  match locale.language {
    "en" =>
      if m10 == 1 && m100 != 11 {
        One
      } else if m10 == 2 && m100 != 12 {
        Two
      } else if m10 == 3 && m100 != 13 {
        Few
      } else {
        Other
      }
    "fr" | "ga" | "ms" | "ro" | "fil" | "hy" | "vi" =>
      if v == 1 {
        One
      } else {
        Other
      }
    "sv" =>
      if (m10 == 1 || m10 == 2) && m100 != 11 && m100 != 12 {
        One
      } else {
        Other
      }
    "it" | "sc" =>
      if v == 11 || v == 8 || v == 80 || v == 800 {
        Many
      } else {
        Other
      }
    "ca" =>
      if v == 1 || v == 3 {
        One
      } else if v == 2 {
        Two
      } else if v == 4 {
        Few
      } else {
        Other
      }
    "uk" => if m10 == 3 && m100 != 13 { Few } else { Other }
    "cy" =>
      if v == 0 || v == 7 || v == 8 || v == 9 {
        Zero
      } else if v == 1 {
        One
      } else if v == 2 {
        Two
      } else if v == 3 || v == 4 {
        Few
      } else if v == 5 || v == 6 {
        Many
      } else {
        Other
      }
    _ => Other
  }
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
