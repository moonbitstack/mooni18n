///|
fn default_numbering_system(locale : @spec.Locale) -> String {
  match locale.numbering_system() {
    Some(nu) => nu
    None =>
      match locale.language {
        "ar" =>
          match locale.region {
            Some("MA") | Some("DZ") | Some("TN") | Some("LY") => "latn"
            _ => "arab"
          }
        "fa" => "arabext"
        _ => "latn"
      }
  }
}

///|
fn separators_for(locale : @spec.Locale, nu : String) -> (String, String, Bool) {
  let indian = match (locale.language, locale.region) {
    ("hi", _)
    | ("bn", _)
    | ("gu", _)
    | ("kn", _)
    | ("ml", _)
    | ("mr", _)
    | ("pa", _)
    | ("ta", _)
    | ("te", _) => true
    ("en", Some("IN")) => true
    _ => false
  }
  if nu == "arab" || nu == "arabext" {
    return ("\u{066c}", "\u{066b}", false)
  }
  match locale.language {
    "de"
    | "es"
    | "it"
    | "pt"
    | "nl"
    | "tr"
    | "vi"
    | "id"
    | "el"
    | "da"
    | "ro" => (".", ",", indian)
    "fr" => ("\u{202f}", ",", indian)
    "ru" | "uk" | "pl" | "cs" | "sk" | "sv" | "fi" | "nb" | "nn" | "no" =>
      ("\u{00a0}", ",", indian)
    _ => (",", ".", indian)
  }
}

///|
fn map_digits(s : String, nu : String) -> String {
  if nu == "latn" || nu == "" {
    return s
  }
  let base : Int32? = match nu {
    "arab" => Some(0x0660)
    "arabext" => Some(0x06f0)
    "deva" => Some(0x0966)
    "beng" => Some(0x09e6)
    "thai" => Some(0x0e50)
    _ => None
  }
  let hanidec : Array[Char] = [
    '〇', '一', '二', '三', '四', '五', '六', '七', '八', '九',
  ]
  let sb = StringBuilder()
  for ch in s {
    if ch >= '0' && ch <= '9' {
      let d = ch.to_int() - '0'.to_int()
      if nu == "hanidec" {
        sb.write_char(hanidec[d])
      } else {
        match base {
          Some(b) => sb.write_char(Int32::to_char(b + d).unwrap_or(ch))
          None => sb.write_char(ch)
        }
      }
    } else {
      sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
fn group_integer(int_digits : String, sep : String, indian : Bool) -> String {
  let chars = int_digits.to_array()
  let n = chars.length()
  if n <= 3 {
    return int_digits
  }
  let parts : Array[String] = []
  let mut end = n
  let mut group_size = 3
  while end > 0 {
    let start = if end > group_size { end - group_size } else { 0 }
    parts.push(String::from_array(chars[start:end]))
    end = start
    if indian {
      group_size = 2
    }
  }
  parts.rev_in_place()
  parts.join(sep)
}

///|
fn round_decimal_parts(
  int_str : String,
  frac_str : String,
  min_f : Int32,
  max_f : Int32,
) -> (String, String) {
  let digits : Array[Int32] = []
  for ch in int_str {
    if ch >= '0' && ch <= '9' {
      digits.push(ch.to_int() - '0'.to_int())
    }
  }
  if digits.is_empty() {
    digits.push(0)
  }
  let int_len = digits.length()
  let fdigits : Array[Int32] = []
  for ch in frac_str {
    if ch >= '0' && ch <= '9' {
      fdigits.push(ch.to_int() - '0'.to_int())
    }
  }
  let keep = if max_f < 0 { 0 } else { max_f }
  let all : Array[Int32] = []
  for d in digits {
    all.push(d)
  }
  for i = 0; i < keep; i = i + 1 {
    all.push(if i < fdigits.length() { fdigits[i] } else { 0 })
  }
  let mut carry = if keep < fdigits.length() && fdigits[keep] >= 5 {
    1
  } else {
    0
  }
  let mut idx = all.length() - 1
  while carry > 0 && idx >= 0 {
    let sum = all[idx] + carry
    all[idx] = sum % 10
    carry = sum / 10
    idx = idx - 1
  }
  let out_int = StringBuilder()
  if carry > 0 {
    out_int.write_char('1')
  }
  for i = 0; i < int_len; i = i + 1 {
    out_int.write_char(Int32::to_char('0'.to_int() + all[i]).unwrap())
  }
  let mut trim_end = all.length()
  while trim_end > int_len + min_f && all[trim_end - 1] == 0 {
    trim_end = trim_end - 1
  }
  let out_frac = StringBuilder()
  for i = int_len; i < trim_end; i = i + 1 {
    out_frac.write_char(Int32::to_char('0'.to_int() + all[i]).unwrap())
  }
  let ichars = out_int.to_string().to_array()
  let mut nz = 0
  while nz + 1 < ichars.length() && ichars[nz] == '0' {
    nz = nz + 1
  }
  (String::from_array(ichars[nz:]), out_frac.to_string())
}

///|
fn compact_scale(
  locale : @spec.Locale,
  abs_val : Double,
  long_form : Bool,
) -> (Double, String) {
  let lang = locale.language
  if lang == "zh" || lang == "ja" {
    let trad = lang == "zh" &&
      (
        locale.script == Some("Hant") ||
        locale.region == Some("TW") ||
        locale.region == Some("HK") ||
        locale.region == Some("MO")
      )
    if abs_val >= 1000000000000.0 {
      return (abs_val / 1000000000000.0, "兆")
    } else if abs_val >= 100000000.0 {
      return (
        abs_val / 100000000.0,
        if lang == "ja" || trad {
          "億"
        } else {
          "亿"
        },
      )
    } else if abs_val >= 10000.0 {
      return (abs_val / 10000.0, if trad { "萬" } else { "万" })
    }
    return (abs_val, "")
  }
  if lang == "hi" {
    if abs_val >= 10000000.0 {
      return (abs_val / 10000000.0, "\u{00a0}करोड़")
    } else if abs_val >= 100000.0 {
      return (abs_val / 100000.0, "\u{00a0}लाख")
    } else if abs_val >= 1000.0 {
      return (abs_val / 1000.0, "\u{00a0}हज़ार")
    }
    return (abs_val, "")
  }
  if lang == "de" {
    if abs_val >= 1000000000.0 {
      return (
        abs_val / 1000000000.0,
        if long_form {
          " Milliarden"
        } else {
          "\u{00a0}Mrd."
        },
      )
    } else if abs_val >= 1000000.0 {
      return (
        abs_val / 1000000.0,
        if long_form {
          " Millionen"
        } else {
          "\u{00a0}Mio."
        },
      )
    }
    return (abs_val, "")
  }
  if lang == "fr" {
    if abs_val >= 1000000000.0 {
      return (
        abs_val / 1000000000.0,
        if long_form {
          " milliards"
        } else {
          "\u{00a0}Md"
        },
      )
    } else if abs_val >= 1000000.0 {
      return (
        abs_val / 1000000.0,
        if long_form {
          " millions"
        } else {
          "\u{00a0}M"
        },
      )
    } else if abs_val >= 1000.0 {
      return (abs_val / 1000.0, if long_form { " mille" } else { "\u{00a0}k" })
    }
    return (abs_val, "")
  }
  if lang == "ar" {
    if abs_val >= 1000000000.0 {
      return (abs_val / 1000000000.0, "\u{00a0}مليار")
    } else if abs_val >= 1000000.0 {
      return (abs_val / 1000000.0, "\u{00a0}مليون")
    } else if abs_val >= 1000.0 {
      return (abs_val / 1000.0, "\u{00a0}ألف")
    }
    return (abs_val, "")
  }
  if abs_val >= 1000000000000.0 {
    (abs_val / 1000000000000.0, if long_form { " trillion" } else { "T" })
  } else if abs_val >= 1000000000.0 {
    (abs_val / 1000000000.0, if long_form { " billion" } else { "B" })
  } else if abs_val >= 1000000.0 {
    (abs_val / 1000000.0, if long_form { " million" } else { "M" })
  } else if abs_val >= 1000.0 {
    (abs_val / 1000.0, if long_form { " thousand" } else { "K" })
  } else {
    (abs_val, "")
  }
}

///|
fn double_to_decimal_parts(
  abs_val : Double,
  precision : Int32,
) -> (String, String) {
  let mut scale = 1.0
  for _i = 0; _i < precision; _i = _i + 1 {
    scale = scale * 10.0
  }
  let s = (abs_val * scale + 0.5).floor().to_int64().to_string()
  if precision <= 0 {
    return (s, "")
  }
  let chars = s.to_array()
  if chars.length() <= precision {
    let sb = StringBuilder()
    for _i = 0; _i < precision - chars.length(); _i = _i + 1 {
      sb.write_char('0')
    }
    sb.write_string(s)
    ("0", sb.to_string())
  } else {
    let split = chars.length() - precision
    (String::from_array(chars[:split]), String::from_array(chars[split:]))
  }
}
