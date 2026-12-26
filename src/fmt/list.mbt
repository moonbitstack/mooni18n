///|
/// Conjunction type for `ListFormat` (`And`, `Or`, or `Unit`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum ListType {
  And
  Or
  Unit
}

///|
/// Width style for `ListFormat` (`Long`, `Short`, or `Narrow`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum ListStyle {
  Long
  Short
  Narrow
}

///|
/// CLDR locale-aware list conjunction/disjunction/unit formatter matching
/// ECMA-402 `Intl.ListFormat`. Implements `@spec.Formatter`.
#derive(Eq, @debug.Debug)
pub struct ListFormat {
  locale : @spec.Locale
  kind : ListType
  style : ListStyle
}

///|
/// Create a `ListFormat` for `locale` with optional `kind` (`And` default) and
/// `style` (`Long` default).
pub fn ListFormat::new(
  locale : @spec.Locale,
  kind~ : ListType = And,
  style~ : ListStyle = Long,
) -> ListFormat {
  { locale, kind, style, }
}

///|
fn list_patterns(
  lang : String,
  kind : ListType,
  style : ListStyle,
) -> (String, String, String) {
  // Returns (pair_sep, mid_sep, end_sep)
  match kind {
    And =>
      match lang {
        "zh" => ("和", "、", "和")
        "ja" => ("、", "、", "、")
        "ar" => (" و", " و", " و")
        "fr" => (" et ", ", ", " et ")
        "de" => (" und ", ", ", " und ")
        "es" => (" y ", ", ", " y ")
        "ru" | "uk" => (" и ", ", ", " и ")
        "ko" => (" 및 ", ", ", " 및 ")
        _ =>
          match style {
            Short => (" & ", ", ", ", & ")
            Narrow => (", ", ", ", ", ")
            Long => (" and ", ", ", ", and ")
          }
      }
    Or =>
      match lang {
        "zh" => ("或", "、", "或")
        "ja" => ("または", "、", "、または")
        "ar" => (" أو ", " أو ", " أو ")
        "fr" => (" ou ", ", ", " ou ")
        "de" => (" oder ", ", ", " oder ")
        "es" => (" o ", ", ", " o ")
        "ru" | "uk" => (" или ", ", ", " или ")
        "ko" => (" 또는 ", ", ", " 또는 ")
        _ => (" or ", ", ", ", or ")
      }
    Unit =>
      match lang {
        "zh" => ("", "", "")
        "ja" => (" ", " ", " ")
        "ar" => (" و", "، و", "، و")
        _ =>
          match style {
            Narrow => (" ", " ", " ")
            _ => (", ", ", ", ", ")
          }
      }
  }
}

///|
/// Format an array of items into a localized list string.
pub fn ListFormat::format_items(
  self : ListFormat,
  items : ArrayView[String],
) -> String {
  let n = items.length()
  if n == 0 {
    return ""
  }
  if n == 1 {
    return items[0]
  }
  let (pair_sep, mid_sep, end_sep) = list_patterns(
    self.locale.language,
    self.kind,
    self.style,
  )
  if n == 2 {
    return items[0] + pair_sep + items[1]
  }
  let sb = StringBuilder()
  for i = 0; i < n; i = i + 1 {
    if i > 0 {
      if i == n - 1 {
        sb.write_string(end_sep)
      } else {
        sb.write_string(mid_sep)
      }
    }
    sb.write_string(items[i])
  }
  sb.to_string()
}

///|
pub impl @spec.Formatter for ListFormat with fn format(
  self,
  locale,
  value,
  options,
) {
  let kind : ListType = match options.get("type") {
    Some("disjunction") | Some("or") => Or
    Some("unit") => Unit
    Some("conjunction") | Some("and") => And
    _ => self.kind
  }
  let style : ListStyle = match options.get("style") {
    Some("short") => Short
    Some("narrow") => Narrow
    Some("long") => Long
    _ => self.style
  }
  let lf = ListFormat::new(locale, kind~, style~)
  match value {
    List(arr) => {
      let strs : Array[String] = []
      for item in arr {
        strs.push(item.to_plain_string(locale))
      }
      lf.format_items(strs[:])
    }
    _ => value.to_plain_string(locale)
  }
}

///|
/// Category of names resolved by `DisplayNames`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum DisplayNameKind {
  Language
  Region
  Script
  Currency
}

///|
/// CLDR localized display names for language, region, script, and ISO 4217
/// currency codes (matching ECMA-402 `Intl.DisplayNames`). Implements
/// `@spec.Formatter`.
#derive(Eq, @debug.Debug)
pub struct DisplayNames {
  locale : @spec.Locale
  kind : DisplayNameKind
}

///|
/// Create a `DisplayNames` resolver for `locale` and `kind`.
pub fn DisplayNames::new(
  locale : @spec.Locale,
  kind : DisplayNameKind,
) -> DisplayNames {
  { locale, kind, }
}

///|
/// Resolve the localized display name for `code`, or return `None` if unknown.
pub fn DisplayNames::of(self : DisplayNames, code : StringView) -> String? {
  let lang = self.locale.language
  let raw = code.trim().to_owned()
  match self.kind {
    Language => display_lang_name(lang, @moonucd.lower(raw[:]))
    Region => display_region_name(lang, @moonucd.upper(raw[:]))
    Script => {
      let chars = @moonucd.lower(raw[:]).to_array()
      if chars.length() == 4 {
        chars[0] = @moonucd.simple_title(chars[0])
        display_script_name(lang, String::from_array(chars))
      } else {
        None
      }
    }
    Currency => display_currency_name(lang, @moonucd.upper(raw[:]))
  }
}

///|
pub impl @spec.Formatter for DisplayNames with fn format(
  self,
  locale,
  value,
  options,
) {
  let kind : DisplayNameKind = match options.get("type") {
    Some("language") => Language
    Some("region") => Region
    Some("script") => Script
    Some("currency") => Currency
    _ => self.kind
  }
  let dn = DisplayNames::new(locale, kind)
  let raw = value.to_plain_string(locale)
  dn.of(raw[:]).unwrap_or(raw)
}
