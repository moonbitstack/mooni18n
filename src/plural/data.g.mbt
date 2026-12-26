// Generated CLDR v46 compact plural range and category tables.

///|
fn cldr_plural_range_override(
  lang : String,
  start : @spec.PluralCategory,
  end : @spec.PluralCategory,
) -> @spec.PluralCategory? {
  match lang {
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
    | "lo" => Some(Other)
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
    | "el"
    | "hu"
    | "it"
    | "es"
    | "ca"
    | "eu"
    | "af"
    | "bg"
    | "pt" =>
      match (start, end) {
        (One, One) | (One, Other) | (Other, One) | (Other, Other) => Some(Other)
        (One, Many) | (Other, Many) | (Many, Many) => Some(Many)
        _ => None
      }
    "fr" =>
      match (start, end) {
        (One, One) => Some(One)
        (One, Other) | (Other, One) | (Other, Other) => Some(Other)
        (One, Many) | (Other, Many) | (Many, Many) => Some(Many)
        _ => None
      }
    "he" | "iw" =>
      match (start, end) {
        (One, One) | (One, Two) | (One, Other) | (Two, Two) | (Two, Other) =>
          Some(Other)
        _ => None
      }
    "ar" =>
      match (start, end) {
        (Zero, Zero) => Some(Other)
        (Zero, One) | (Zero, Two) => Some(Zero)
        (One, One) | (One, Two) | (Two, Two) => Some(Other)
        _ => None
      }
    "sl" =>
      match (start, end) {
        (One, One) => Some(Few)
        _ => None
      }
    "pl" | "cs" | "sk" | "ro" =>
      match (start, end) {
        (One, One) => Some(Other)
        _ => None
      }
    "ru" | "uk" | "be" =>
      match (start, end) {
        (One, One) => Some(One)
        _ => None
      }
    _ =>
      match (start, end) {
        (One, One) | (One, Other) | (Other, One) => Some(Other)
        _ => None
      }
  }
}
