///|
/// Formatting style for `NumberFormat`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum NumberStyle {
  Decimal
  Percent
  Currency(String)
}

///|
/// Number notation mode (`Standard`, `CompactShort`, or `CompactLong`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum Notation {
  Standard
  CompactShort
  CompactLong
}

///|
/// Negative currency presentation (`Standard` `-` vs `Accounting` parentheses).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum CurrencySign {
  Standard
  Accounting
}

///|
/// Currency display representation (`Symbol`, `NarrowSymbol`, or ISO `Code`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum CurrencyDisplay {
  Symbol
  NarrowSymbol
  Code
}

///|
/// CLDR locale-aware number, percent, compact, and ISO 4217 currency formatter.
/// Supports Western and Indian (`12,34,567.89`) grouping, numbering systems
/// (`latn`, `arab`, `arabext`, `deva`, `hanidec`), compact notation (`1.2万`,
/// `1.2M`), and accounting negatives. Implements `@spec.Formatter`.
#derive(Eq, @debug.Debug)
pub struct NumberFormat {
  locale : @spec.Locale
  style : NumberStyle
  notation : Notation
  min_fraction : Int32
  max_fraction : Int32
  use_grouping : Bool
  numbering_system : String
  currency_sign : CurrencySign
  currency_display : CurrencyDisplay
}

///|
/// Create a `NumberFormat` configured for `locale`. Numbering system defaults
/// to `locale.numbering_system()` (the `-u-nu-*` extension) or the locale's
/// CLDR default.
pub fn NumberFormat::new(
  locale : @spec.Locale,
  style~ : NumberStyle = Decimal,
  notation~ : Notation = Standard,
  min_fraction? : Int32,
  max_fraction? : Int32,
  use_grouping~ : Bool = true,
  numbering_system? : String,
  currency_sign~ : CurrencySign = Standard,
  currency_display~ : CurrencyDisplay = Symbol,
) -> NumberFormat {
  let (def_min, def_max) = match style {
    Decimal => (0, 3)
    Percent => (0, 0)
    Currency(code) => {
      let d = currency_minor_digits(@moonucd.upper(code[:]))
      (d, d)
    }
  }
  let min_f = min_fraction.unwrap_or(def_min)
  let max_f_raw = max_fraction.unwrap_or(def_max)
  let max_f = if max_f_raw < min_f { min_f } else { max_f_raw }
  let nu = match numbering_system {
    Some(s) => @moonucd.lower(s[:])
    None => default_numbering_system(locale)
  }
  {
    locale,
    style,
    notation,
    min_fraction: min_f,
    max_fraction: max_f,
    use_grouping,
    numbering_system: nu,
    currency_sign,
    currency_display,
  }
}

///|
fn format_core(
  fmt : NumberFormat,
  neg : Bool,
  int_part : String,
  frac_part : String,
  min_f : Int32,
  max_f : Int32,
  suffix : String,
) -> String {
  let (ri, rf) = round_decimal_parts(int_part, frac_part, min_f, max_f)
  let (gsep, dsep, indian) = separators_for(fmt.locale, fmt.numbering_system)
  let grouped = if fmt.use_grouping && suffix == "" {
    group_integer(ri, gsep, indian)
  } else {
    ri
  }
  let num_ascii = if rf == "" { grouped } else { grouped + dsep + rf }
  let body = map_digits(num_ascii, fmt.numbering_system) + suffix
  match fmt.style {
    Decimal => if neg { "-" + body } else { body }
    Percent => {
      let pct = if fmt.numbering_system == "arab" {
        body + "\u{066a}"
      } else {
        match fmt.locale.language {
          "de" | "fr" | "ru" | "uk" | "pl" | "cs" | "sv" | "fi" =>
            body + "\u{00a0}%"
          _ => body + "%"
        }
      }
      if neg {
        "-" + pct
      } else {
        pct
      }
    }
    Currency(raw_code) => {
      let code = @moonucd.upper(raw_code[:])
      let sym = match fmt.currency_display {
        Code => code
        NarrowSymbol => currency_symbol(fmt.locale, code, true)
        Symbol => currency_symbol(fmt.locale, code, false)
      }
      let pos_str = match fmt.locale.language {
        "de"
        | "fr"
        | "es"
        | "it"
        | "pt"
        | "ru"
        | "uk"
        | "pl"
        | "cs"
        | "sv"
        | "fi"
        | "ar" => body + "\u{00a0}" + sym
        _ => sym + body
      }
      if !neg {
        pos_str
      } else {
        match fmt.currency_sign {
          Accounting =>
            match fmt.locale.language {
              "de" | "hi" | "ar" => "-" + pos_str
              _ => "(" + pos_str + ")"
            }
          Standard => "-" + pos_str
        }
      }
    }
  }
}

///|
/// Format a 64-bit integer according to this `NumberFormat`.
pub fn NumberFormat::format_int(self : NumberFormat, n : Int64) -> String {
  self.format_decimal(n.to_string()[:])
}

///|
/// Format an IEEE-754 `Double` according to this `NumberFormat`.
pub fn NumberFormat::format_double(self : NumberFormat, x : Double) -> String {
  let neg = x < 0.0
  let abs_raw = if neg { -x } else { x }
  let scaled = match self.style {
    Percent => abs_raw * 100.0
    _ => abs_raw
  }
  match self.notation {
    CompactShort | CompactLong => {
      let (cv, suffix) = compact_scale(
        self.locale,
        scaled,
        self.notation == CompactLong,
      )
      let c_max = if suffix == "" {
        self.max_fraction
      } else if cv < 10.0 {
        1
      } else {
        0
      }
      let (ip, fp) = double_to_decimal_parts(cv, c_max + 2)
      format_core(self, neg, ip, fp, 0, c_max, suffix)
    }
    Standard => {
      let prec = if self.max_fraction + 2 > 6 {
        self.max_fraction + 2
      } else {
        6
      }
      let (ip, fp) = double_to_decimal_parts(scaled, prec)
      format_core(self, neg, ip, fp, self.min_fraction, self.max_fraction, "")
    }
  }
}

///|
/// Format an exact decimal string (e.g. `"1234567.89"`) without binary float drift.
pub fn NumberFormat::format_decimal(
  self : NumberFormat,
  text : StringView,
) -> String {
  let s = text.trim().to_owned()
  if s == "" {
    return ""
  }
  match self.notation {
    CompactShort | CompactLong => {
      let op = @plural.PluralOperands::parse(s[:]) catch { _ => return s }
      return self.format_double(if s.has_prefix("-") { -op.n } else { op.n })
    }
    Standard => ()
  }
  let neg = s.has_prefix("-")
  let body = if neg || s.has_prefix("+") { s[1:].to_owned() } else { s }
  let (raw_i, raw_f) = match body.find(".") {
    Some(dot) => (body[:dot].to_owned(), body[dot + 1:].to_owned())
    None => (body, "")
  }
  match self.style {
    Percent => {
      let shifted_i = if raw_f.length() >= 2 {
        raw_i + raw_f[:2].to_owned()
      } else if raw_f.length() == 1 {
        raw_i + raw_f + "0"
      } else {
        raw_i + "00"
      }
      let shifted_f = if raw_f.length() > 2 { raw_f[2:].to_owned() } else { "" }
      format_core(
        self,
        neg,
        shifted_i,
        shifted_f,
        self.min_fraction,
        self.max_fraction,
        "",
      )
    }
    _ =>
      format_core(
        self,
        neg,
        raw_i,
        raw_f,
        self.min_fraction,
        self.max_fraction,
        "",
      )
  }
}

///|
fn parse_opt_i32(opts : Map[String, String], key : String) -> Int32? {
  match opts.get(key) {
    Some(s) => @spec.MsgValue::Str(s).as_int32()
    None => None
  }
}

///|
pub impl @spec.Formatter for NumberFormat with fn format(
  self,
  locale,
  value,
  options,
) {
  let style : NumberStyle = match options.get("style") {
    Some("percent") => Percent
    Some("currency") => Currency(options.get("currency").unwrap_or("USD"))
    _ =>
      match options.get("currency") {
        Some(c) => Currency(c)
        None => self.style
      }
  }
  let notation : Notation = match options.get("notation") {
    Some("compact") | Some("compact-short") => CompactShort
    Some("compact-long") => CompactLong
    _ => self.notation
  }
  let csign : CurrencySign = match options.get("currencySign") {
    Some("accounting") => Accounting
    _ => self.currency_sign
  }
  let nf = NumberFormat::new(
    locale,
    style~,
    notation~,
    min_fraction?=parse_opt_i32(options, "minimumFractionDigits"),
    max_fraction?=parse_opt_i32(options, "maximumFractionDigits"),
    use_grouping=self.use_grouping,
    numbering_system?=options.get("numberingSystem"),
    currency_sign=csign,
    currency_display=self.currency_display,
  )
  match value {
    Int(n) => nf.format_int(n)
    Float(x) => nf.format_double(x)
    Decimal(d) => nf.format_decimal(d[:])
    Str(s) => nf.format_decimal(s[:])
    _ => value.to_plain_string(locale)
  }
}
