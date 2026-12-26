///|
/// CLDR UTS #35 Part 3 seven plural operands `(n, i, v, w, f, t, e)` preserving
/// visible trailing zeros (`"1.0"` has `v = 1`, `w = 0`) and compact/scientific
/// exponents (`"1e6"` or `"1c6"` has `e = 6`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) struct PluralOperands {
  n : Double
  i : Int64
  v : Int32
  w : Int32
  f : Int64
  t : Int64
  e : Int32
}

///|
/// Return the compact decimal exponent (`c` alias for `e` in CLDR v38+).
pub fn PluralOperands::c(self : PluralOperands) -> Int32 {
  self.e
}

///|
/// Construct `PluralOperands` from a 32-bit signed integer.
pub fn PluralOperands::from_int(raw : Int32) -> PluralOperands {
  PluralOperands::from_int64(raw.to_int64())
}

///|
/// Construct `PluralOperands` from a 64-bit signed integer.
pub fn PluralOperands::from_int64(raw : Int64) -> PluralOperands {
  let abs_i = if raw < 0L {
    if raw == -9223372036854775808L {
      9223372036854775807L
    } else {
      -raw
    }
  } else {
    raw
  }
  { n: abs_i.to_double(), i: abs_i, v: 0, w: 0, f: 0L, t: 0L, e: 0, }
}

///|
/// Construct `PluralOperands` from an IEEE-754 `Double`. For exact trailing-zero
/// precision (e.g. `"1.0"`), prefer `PluralOperands::parse`.
pub fn PluralOperands::from_double(raw : Double) -> PluralOperands {
  let abs_x = if raw < 0.0 { -raw } else { raw }
  let s = abs_x.to_string()
  PluralOperands::parse(s[:]) catch {
    _ => { n: abs_x, i: abs_x.to_int64(), v: 0, w: 0, f: 0L, t: 0L, e: 0, }
  }
}

///|
fn parse_digits_i64(digits : String) -> Int64 {
  let mut acc : Int64 = 0L
  for ch in digits {
    if ch >= '0' && ch <= '9' {
      let d = (ch.to_int() - '0'.to_int()).to_int64()
      if acc <= 900000000000000000L {
        acc = acc * 10L + d
      }
    }
  }
  acc
}

///|
fn parse_exp_i32(s : String) -> Int32 raise @spec.Refused {
  if s == "" {
    raise @spec.Refused::ParseError("empty exponent in plural operand")
  }
  let chars = s.to_array()
  let mut idx = 0
  let mut neg = false
  if chars[0] == '-' {
    neg = true
    idx = 1
  } else if chars[0] == '+' {
    idx = 1
  }
  if idx >= chars.length() {
    raise @spec.Refused::ParseError("empty exponent digits: \{s}")
  }
  let mut acc : Int32 = 0
  while idx < chars.length() {
    let ch = chars[idx]
    if ch < '0' || ch > '9' {
      raise @spec.Refused::ParseError("invalid exponent digit in \{s}")
    }
    if acc < 1000000 {
      acc = acc * 10 + (ch.to_int() - '0'.to_int())
    }
    idx = idx + 1
  }
  if neg {
    -acc
  } else {
    acc
  }
}

///|
fn compute_double_value(int_str : String, frac_str : String) -> Double {
  let mut whole = 0.0
  for ch in int_str {
    whole = whole * 10.0 + (ch.to_int() - '0'.to_int()).to_double()
  }
  if frac_str == "" {
    return whole
  }
  let mut frac = 0.0
  let mut scale = 0.1
  for ch in frac_str {
    frac = frac + (ch.to_int() - '0'.to_int()).to_double() * scale
    scale = scale * 0.1
  }
  whole + frac
}

///|
/// Parse an exact decimal or compact/scientific string (e.g. `"1"`, `"1.0"`,
/// `"-2.50"`, `"1e6"`, `"1.2c6"`) into lossless CLDR `PluralOperands`.
pub fn PluralOperands::parse(
  text : StringView,
) -> PluralOperands raise @spec.Refused {
  let trimmed = text.trim().to_owned()
  if trimmed == "" {
    raise @spec.Refused::ParseError("empty plural operand")
  }
  let raw = if trimmed.has_prefix("+") || trimmed.has_prefix("-") {
    trimmed[1:].to_owned()
  } else {
    trimmed
  }
  if raw == "" {
    raise @spec.Refused::ParseError("sign without digits: \{trimmed}")
  }
  // Split optional exponent (`e`, `E`, `c`, `C`)
  let mut exp_pos = -1
  let raw_chars = raw.to_array()
  for idx = 0; idx < raw_chars.length(); idx = idx + 1 {
    let c = raw_chars[idx]
    if c == 'e' || c == 'E' || c == 'c' || c == 'C' {
      exp_pos = idx
      break
    }
  }
  let (mantissa, exp_val) = if exp_pos >= 0 {
    let m = raw[:exp_pos].to_owned()
    let e = parse_exp_i32(raw[exp_pos + 1:].to_owned())
    (m, e)
  } else {
    (raw, 0)
  }
  // Split integer and fractional parts
  let mut dot_pos = -1
  let m_chars = mantissa.to_array()
  for idx = 0; idx < m_chars.length(); idx = idx + 1 {
    let c = m_chars[idx]
    if c == '.' {
      if dot_pos >= 0 {
        raise @spec.Refused::ParseError("multiple decimal points: \{trimmed}")
      }
      dot_pos = idx
    } else if c < '0' || c > '9' {
      raise @spec.Refused::ParseError(
        "invalid digit in plural operand: \{trimmed}",
      )
    }
  }
  let raw_int = if dot_pos >= 0 {
    mantissa[:dot_pos].to_owned()
  } else {
    mantissa
  }
  let raw_frac = if dot_pos >= 0 {
    mantissa[dot_pos + 1:].to_owned()
  } else {
    ""
  }
  if raw_int == "" && raw_frac == "" {
    raise @spec.Refused::ParseError("no digits in plural operand: \{trimmed}")
  }
  // Apply positive exponent shift right per CLDR UTS #35 §5.1.1
  let (shifted_int, shifted_frac) = if exp_val > 0 {
    let f_len = raw_frac.length()
    if exp_val >= f_len {
      let zeros = StringBuilder()
      zeros.write_string(raw_int)
      zeros.write_string(raw_frac)
      let pad = if exp_val - f_len > 18 { 18 } else { exp_val - f_len }
      for _k = 0; _k < pad; _k = _k + 1 {
        zeros.write_char('0')
      }
      (zeros.to_string(), "")
    } else {
      (raw_int + raw_frac[:exp_val].to_owned(), raw_frac[exp_val:].to_owned())
    }
  } else if exp_val < 0 {
    let shift = -exp_val
    let i_len = raw_int.length()
    if shift >= i_len {
      let zeros = StringBuilder()
      let pad = if shift - i_len > 18 { 18 } else { shift - i_len }
      for _k = 0; _k < pad; _k = _k + 1 {
        zeros.write_char('0')
      }
      zeros.write_string(raw_int)
      zeros.write_string(raw_frac)
      ("0", zeros.to_string())
    } else {
      (
        raw_int[:i_len - shift].to_owned(),
        raw_int[i_len - shift:].to_owned() + raw_frac,
      )
    }
  } else {
    (if raw_int == "" { "0" } else { raw_int }, raw_frac)
  }
  // Strip leading zeros on integer part for clean parsing
  let mut nz = 0
  let si_chars = shifted_int.to_array()
  while nz + 1 < si_chars.length() && si_chars[nz] == '0' {
    nz = nz + 1
  }
  let clean_int = if si_chars.is_empty() {
    "0"
  } else {
    String::from_array(si_chars[nz:])
  }
  let v = shifted_frac.length()
  let sf_chars = shifted_frac.to_array()
  let mut trim_end = sf_chars.length()
  while trim_end > 0 && sf_chars[trim_end - 1] == '0' {
    trim_end = trim_end - 1
  }
  let trim_frac = if trim_end == 0 {
    ""
  } else {
    String::from_array(sf_chars[:trim_end])
  }
  let w = trim_frac.length()
  let i_val = parse_digits_i64(clean_int)
  let f_val = parse_digits_i64(shifted_frac)
  let t_val = parse_digits_i64(trim_frac)
  let n_val = compute_double_value(clean_int, shifted_frac)
  { n: n_val, i: i_val, v, w, f: f_val, t: t_val, e: exp_val, }
}
