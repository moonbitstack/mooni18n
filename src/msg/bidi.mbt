///|
fn replace_all(s : String, pat : String, with_ : String) -> String {
  if pat == "" {
    return s
  }
  let sb = StringBuilder()
  let mut rest = s[:]
  while rest.find(pat) is Some(idx) {
    sb.write_view(rest[:idx])
    sb.write_string(with_)
    rest = rest[idx + pat.length():]
  }
  sb.write_view(rest)
  sb.to_string()
}

///|
fn parse_int_ascii(s : String) -> Int32? {
  let t = s.trim().to_owned()
  if t == "" {
    return None
  }
  let chars = t.to_array()
  let mut i = 0
  let mut neg = false
  if chars[0] == '-' {
    neg = true
    i = 1
  } else if chars[0] == '+' {
    i = 1
  }
  if i >= chars.length() {
    return None
  }
  let mut acc : Int32 = 0
  while i < chars.length() {
    let c = chars[i]
    if c < '0' || c > '9' {
      return None
    }
    acc = acc * 10 + (c.to_int() - '0'.to_int())
    i = i + 1
  }
  Some(if neg { -acc } else { acc })
}

///|
fn find_matching_brace(chars : Array[Char], open : Int32) -> Int32 {
  let mut depth : Int32 = 0
  for i = open; i < chars.length(); i = i + 1 {
    if chars[i] == '{' {
      depth = depth + 1
    } else if chars[i] == '}' {
      depth = depth - 1
      if depth == 0 {
        return i
      }
    }
  }
  -1
}

///|
/// Wrap `text` in UAX #9 First Strong Isolate `FSI` (`U+2068`) … `PDI` (`U+2069`)
/// to prevent BiDi reordering bleed across interpolated placeholders.
pub fn bidi_isolate_str(text : StringView) -> String {
  "\u{2068}" + text.to_owned() + "\u{2069}"
}

///|
/// Return `true` when `locale` uses a right-to-left writing direction.
pub fn locale_is_rtl(locale : @spec.Locale) -> Bool {
  match locale.script {
    Some("Arab") | Some("Hebr") | Some("Syrc") | Some("Thaa") | Some("Nkoo") =>
      return true
    Some(_) => return false
    None => ()
  }
  match locale.language {
    "ar"
    | "he"
    | "iw"
    | "fa"
    | "ur"
    | "yi"
    | "ji"
    | "ps"
    | "sd"
    | "ug"
    | "dv"
    | "ckb"
    | "syr" => true
    _ => false
  }
}

///|
fn has_opposite_bidi(locale : @spec.Locale, text : StringView) -> Bool {
  let rtl = locale_is_rtl(locale)
  for ch in text {
    match @moonucd.bidi(ch) {
      L => if rtl { return true }
      R | AL => if !rtl { return true }
      _ => ()
    }
  }
  false
}

///|
/// Build a `FormatterRegistry` pre-populated with CLDR `:number`, `:integer`,
/// `:currency`, `:percent`, `:list`, `:reltime`, and `:string` formatters.
pub fn default_registry() -> @spec.FormatterRegistry {
  let reg = @spec.FormatterRegistry::new()
  let und = @spec.Locale::und()
  reg.register_typed("number", @fmt.NumberFormat::new(und))
  reg.register_typed(
    "integer",
    @fmt.NumberFormat::new(und, min_fraction=0, max_fraction=0),
  )
  reg.register_typed("percent", @fmt.NumberFormat::new(und, style=Percent))
  reg.register_typed(
    "currency",
    @fmt.NumberFormat::new(und, style=Currency("USD")),
  )
  reg.register_typed("list", @fmt.ListFormat::new(und))
  reg.register_typed("reltime", @fmt.RelativeTimeFormat::new(und))
  reg.register_typed("display", @fmt.DisplayNames::new(und, Language))
  reg.register("string", fn(s) { s })
  reg
}

///|
fn apply_format_fn(
  locale : @spec.Locale,
  func : String,
  value : @spec.MsgValue,
  options : Map[String, String],
  registry : @spec.FormatterRegistry?,
) -> String {
  let eff_locale = match options.get("u:locale") {
    Some(tag) => @spec.Locale::parse(tag) catch { _ => locale }
    None => locale
  }
  if registry is Some(r) {
    if r.format_value(func, eff_locale, value, options) is Some(out) {
      return out
    }
  }
  default_registry()
  .format_value(func, eff_locale, value, options)
  .unwrap_or(value.to_plain_string(eff_locale))
}
