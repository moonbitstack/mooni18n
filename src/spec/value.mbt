///|
/// Open contract for domain objects that can format themselves for a `Locale`
/// inside a `MsgValue::Custom` slot.
pub(open) trait Formattable {
  fn format_value(Self, Locale) -> String
}

///|
/// Strongly typed message interpolation value replacing raw `String`-only
/// argument maps across ICU MF1, ICU MF2, and Project Fluent engines.
pub(all) enum MsgValue {
  Str(String)
  Int(Int64)
  Float(Double)
  Decimal(String)
  Bool(Bool)
  EpochNs(Int64)
  List(Array[MsgValue])
  Custom(&Formattable)
}

///|
/// Render a `MsgValue` into its default plain string representation for `locale`.
pub fn MsgValue::to_plain_string(self : MsgValue, locale : Locale) -> String {
  match self {
    Str(s) => s
    Int(n) => n.to_string()
    Float(x) => x.to_string()
    Decimal(d) => d
    Bool(b) => if b { "true" } else { "false" }
    EpochNs(ns) => ns.to_string()
    List(items) => {
      let parts : Array[String] = []
      for item in items {
        parts.push(item.to_plain_string(locale))
      }
      parts.join(", ")
    }
    Custom(obj) => obj.format_value(locale)
  }
}

///|
/// Extract an exact `Int32` when this value is an integer or decimal integer string.
pub fn MsgValue::as_int32(self : MsgValue) -> Int32? {
  match self {
    Int(n) => Some(n.to_int())
    Float(x) => Some(x.to_int())
    Decimal(s) | Str(s) => parse_i32_ascii(s)
    _ => None
  }
}

///|
/// Extract a decimal numeric string representation for plural and number formatters.
pub fn MsgValue::as_decimal_str(self : MsgValue) -> String? {
  match self {
    Int(n) => Some(n.to_string())
    Float(x) => Some(x.to_string())
    Decimal(s) => Some(s)
    Str(s) => {
      let t = s.trim().to_owned()
      if is_numeric_str(t) {
        Some(t)
      } else {
        None
      }
    }
    _ => None
  }
}

///|
fn parse_i32_ascii(s : String) -> Int32? {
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
fn is_numeric_str(s : String) -> Bool {
  if s == "" {
    return false
  }
  let chars = s.to_array()
  let mut i = 0
  if chars[0] == '+' || chars[0] == '-' {
    i = 1
  }
  let mut digits = 0
  let mut seen_dot = false
  let mut seen_exp = false
  while i < chars.length() {
    let c = chars[i]
    if c >= '0' && c <= '9' {
      digits = digits + 1
    } else if c == '.' && !seen_dot && !seen_exp {
      seen_dot = true
    } else if (c == 'e' || c == 'E' || c == 'c' || c == 'C') &&
      !seen_exp &&
      digits > 0 {
      seen_exp = true
      if i + 1 < chars.length() && (chars[i + 1] == '+' || chars[i + 1] == '-') {
        i = i + 1
      }
    } else {
      return false
    }
    i = i + 1
  }
  digits > 0
}

///|
/// Structured rich-UI message segment allowing zero-XSS mounting into GUI and
/// web components (`Text`, BiDi-isolated interpolation, or markup open/close).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum MsgPart {
  Text(String)
  Isolated(String)
  MarkupOpen(name~ : String, options~ : Array[(String, String)])
  MarkupClose(name~ : String)
}

///|
/// Flatten structured `MsgPart` segments into a plain string, optionally
/// wrapping `Isolated` segments in UAX #9 `FSI` (`U+2068`)…`PDI` (`U+2069`).
pub fn MsgPart::render_plain(
  parts : ArrayView[MsgPart],
  bidi_isolate~ : Bool = false,
) -> String {
  let sb = StringBuilder()
  for part in parts {
    match part {
      Text(s) => sb.write_string(s)
      Isolated(s) =>
        if bidi_isolate {
          sb.write_char('\u{2068}')
          sb.write_string(s)
          sb.write_char('\u{2069}')
        } else {
          sb.write_string(s)
        }
      MarkupOpen(..) | MarkupClose(..) => ()
    }
  }
  sb.to_string()
}

///|
/// Open contract for locale-aware typed value formatters (numbers, currencies,
/// lists, relative times, dates, or custom application formatters).
pub(open) trait Formatter {
  fn format(Self, Locale, MsgValue, Map[String, String]) -> String
}

///|
/// Registry for custom inline message formatters (e.g. currency, date).
/// Formatters take the raw argument string and return the rendered string.
pub struct FormatterRegistry {
  formatters : Map[String, (String) -> String]
  typed : Map[String, &Formatter]
}

///|
/// Create an empty formatter registry.
pub fn FormatterRegistry::new() -> FormatterRegistry {
  { formatters: Map([]), typed: Map([]), }
}

///|
/// Register `f` under `name`, replacing any formatter already registered
/// with that name.
pub fn FormatterRegistry::register(
  self : FormatterRegistry,
  name : String,
  f : (String) -> String,
) -> Unit {
  self.formatters[name] = f
}

///|
/// Register a typed `Formatter` implementation under `name` for ICU MF1/MF2
/// and Fluent function calls.
pub fn FormatterRegistry::register_typed(
  self : FormatterRegistry,
  name : String,
  f : &Formatter,
) -> Unit {
  self.typed[name] = f
}

///|
/// Apply the formatter registered under `name` to `arg`, or return `None`
/// when no such formatter exists.
pub fn FormatterRegistry::apply(
  self : FormatterRegistry,
  name : String,
  arg : String,
) -> String? {
  self.formatters.get(name).map(fn(f) { f(arg) })
}

///|
/// Format a typed `MsgValue` through the named `Formatter` (falling back to a
/// string formatter registered via `register`), or return `None` if absent.
pub fn FormatterRegistry::format_value(
  self : FormatterRegistry,
  name : String,
  locale : Locale,
  value : MsgValue,
  options : Map[String, String],
) -> String? {
  match self.typed.get(name) {
    Some(f) => Some(f.format(locale, value, options))
    None =>
      self.formatters.get(name).map(fn(f) { f(value.to_plain_string(locale)) })
  }
}
