///|
/// CLDR cardinal plural category for integer `n`. Rules cover Arabic, Czech,
/// Welsh, German, English, French, Polish, Russian, and the East Asian
/// languages; unknown languages use the one/other rule.
pub fn cardinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  let v = if n < 0 { -n } else { n }
  match locale.language {
    "zh" | "ja" | "ko" => Other
    "en" | "de" => if v == 1 { One } else { Other }
    "fr" => if v == 0 || v == 1 { One } else { Other }
    "ru" => {
      let m10 = v % 10
      let m100 = v % 100
      if m10 == 1 && m100 != 11 {
        One
      } else if m10 >= 2 && m10 <= 4 && !(m100 >= 12 && m100 <= 14) {
        Few
      } else {
        Many
      }
    }
    "pl" => {
      let m10 = v % 10
      let m100 = v % 100
      if v == 1 {
        One
      } else if m10 >= 2 && m10 <= 4 && !(m100 >= 12 && m100 <= 14) {
        Few
      } else {
        Many
      }
    }
    "ar" => {
      let m100 = v % 100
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
    }
    "cs" => if v == 1 { One } else if v >= 2 && v <= 4 { Few } else { Other }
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
/// CLDR ordinal plural category for integer `n`. Rules cover English and
/// French; other languages return `other`.
pub fn ordinal(locale : @spec.Locale, n : Int32) -> @spec.PluralCategory {
  let v = if n < 0 { -n } else { n }
  match locale.language {
    "en" => {
      let m10 = v % 10
      let m100 = v % 100
      if m10 == 1 && m100 != 11 {
        One
      } else if m10 == 2 && m100 != 12 {
        Two
      } else if m10 == 3 && m100 != 13 {
        Few
      } else {
        Other
      }
    }
    "fr" => if v == 1 { One } else { Other }
    _ => Other
  }
}
