// Browser glue for the moon i18n site. Each exported function calls the
// library and returns a small JSON document the page renders. All locale,
// plural and catalog work happens inside mooni18n; this layer only frames
// input and output.

///|
fn jstr(s : String) -> String {
  let out = StringBuilder()
  out.write_char('"')
  for ch in s {
    if ch == '"' {
      out.write_string("\\\"")
    } else if ch == '\\' {
      out.write_string("\\\\")
    } else if ch == '\n' {
      out.write_string("\\n")
    } else if ch == '\r' {
      out.write_string("\\r")
    } else if ch == '\t' {
      out.write_string("\\t")
    } else if ch.to_int() < 0x20 {
      let code = ch.to_int()
      let hex : Array[Char] = [
        '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e',
        'f',
      ]
      out.write_string("\\u00")
      out.write_char(hex[code / 16])
      out.write_char(hex[code % 16])
    } else {
      out.write_char(ch)
    }
  }
  out.write_char('"')
  out.to_string()
}

///|
fn parse_locale(tag : String) -> @mooni18n.Locale? {
  Some(@mooni18n.Locale::parse(tag)) catch {
    _ => None
  }
}

///|
fn split_list(text : String) -> Array[String] {
  let parts : Array[String] = []
  let cur = StringBuilder()
  for ch in text {
    if ch == ',' || ch == '\n' || ch == '\r' || ch == ';' {
      let item = cur.to_string().trim().to_owned()
      if item != "" {
        parts.push(item)
      }
      cur.reset()
    } else {
      cur.write_char(ch)
    }
  }
  let tail = cur.to_string().trim().to_owned()
  if tail != "" {
    parts.push(tail)
  }
  parts
}

///|
fn parse_q_milli(raw : String) -> Int32 {
  let t = raw.trim().to_owned()
  if t == "1" || t == "1.0" || t == "1.00" || t == "1.000" {
    return 1000
  }
  if t == "0" || t == "0.0" {
    return 0
  }
  if t.has_prefix("0.") {
    let mut val : Int32 = 0
    let mut mult : Int32 = 100
    for ch in t[2:].to_owned() {
      if ch >= '0' && ch <= '9' && mult >= 1 {
        val = val + (ch.to_int() - '0'.to_int()) * mult
        mult = mult / 10
      }
    }
    if val < 0 {
      0
    } else if val > 1000 {
      1000
    } else {
      val
    }
  } else {
    1000
  }
}

///|
fn milli_text(m : Int32) -> String {
  let whole = m / 1000
  let frac = m % 1000
  if frac == 0 {
    return whole.to_string()
  }
  let digits = frac.to_string()
  let padded = if digits.length() == 1 {
    "00" + digits
  } else if digits.length() == 2 {
    "0" + digits
  } else {
    digits
  }
  let mut end = padded.length()
  while end > 0 && padded[end - 1] == '0' {
    end = end - 1
  }
  whole.to_string() + "." + padded[:end].to_owned()
}

///|
fn pref_entry(raw : String) -> (String, Int32) {
  let segs : Array[String] = []
  for s in raw.split(";") {
    segs.push(s.trim().to_owned())
  }
  let tag = if segs.length() > 0 { segs[0] } else { "" }
  let mut q : Int32 = 1000
  for i = 1; i < segs.length(); i = i + 1 {
    if segs[i].has_prefix("q=") {
      q = parse_q_milli(segs[i][2:].to_owned())
    }
  }
  (tag, q)
}

///|
/// Negotiate a locale from an `Accept-Language` header, supported tags, and a
/// fallback tag. Returns the selected tag plus each preference and whether the
/// fallback was used.
#export_name("browser_negotiate")
pub fn browser_negotiate(
  accept_language : String,
  supported_csv : String,
  fallback_tag : String,
) -> String {
  let fallback = match parse_locale(fallback_tag) {
    Some(loc) => loc
    None =>
      return "{\"ok\":false,\"error\":" +
        jstr("Invalid fallback locale: " + fallback_tag) +
        "}"
  }
  let supported : Array[@mooni18n.Locale] = []
  let supported_json = StringBuilder()
  supported_json.write_char('[')
  let mut sup_first = true
  for raw in split_list(supported_csv) {
    if !sup_first {
      supported_json.write_char(',')
    }
    sup_first = false
    match parse_locale(raw) {
      Some(loc) => {
        supported.push(loc)
        supported_json.write_string(
          "{\"raw\":" +
          jstr(raw) +
          ",\"tag\":" +
          jstr(loc.to_tag()) +
          ",\"ok\":true}",
        )
      }
      None =>
        supported_json.write_string(
          "{\"raw\":" + jstr(raw) + ",\"tag\":\"\",\"ok\":false}",
        )
    }
  }
  supported_json.write_char(']')
  let selected = @mooni18n.negotiate_locale(
    accept_language,
    supported[:],
    fallback,
  )
  let raw_items : Array[(String, String, Int32, Int32)] = []
  let mut seq : Int32 = 0
  for raw_item in accept_language.split(",") {
    let item = raw_item.trim().to_owned()
    if item == "" {
      continue
    }
    let (tag, q) = pref_entry(item)
    raw_items.push((item, tag, q, seq))
    seq = seq + 1
  }
  raw_items.sort_by(fn(a, b) {
    if a.2 != b.2 {
      b.2.compare(a.2)
    } else {
      a.3.compare(b.3)
    }
  })
  let prefs_json = StringBuilder()
  prefs_json.write_char('[')
  let mut first = true
  for item in raw_items {
    if !first {
      prefs_json.write_char(',')
    }
    first = false
    let item_tag = item.1
    let (q_text, q) = (milli_text(item.2), item.2)
    let active = q > 0
    let matched = if active {
      @mooni18n.negotiate_locale(item_tag, supported[:], fallback)
    } else {
      fallback
    }
    let matched_tag = matched.to_tag()
    let matched_any = if !active || supported.length() == 0 {
      false
    } else if item_tag == "*" {
      true
    } else {
      match parse_locale(item_tag) {
        Some(pref_loc) => pref_loc.language == matched.language
        None => false
      }
    }
    let state = if !active {
      "dropped"
    } else if matched_any {
      if matched_tag == selected.to_tag() {
        "selected"
      } else {
        "served"
      }
    } else {
      "fallback"
    }
    prefs_json.write_string(
      "{\"raw\":" +
      jstr(item_tag) +
      ",\"q\":" +
      jstr(q_text) +
      ",\"weight\":" +
      item.2.to_string() +
      ",\"state\":" +
      jstr(state) +
      ",\"matched\":" +
      jstr(if active { matched_tag } else { "" }) +
      "}",
    )
  }
  prefs_json.write_char(']')
  "{\"ok\":true,\"selected\":" +
  jstr(selected.to_tag()) +
  ",\"selectedLanguage\":" +
  jstr(selected.language) +
  ",\"fallback\":" +
  jstr(fallback.to_tag()) +
  ",\"usedFallback\":" +
  (if selected.to_tag() == fallback.to_tag() { "true" } else { "false" }) +
  ",\"supported\":" +
  supported_json.to_string() +
  ",\"prefs\":" +
  prefs_json.to_string() +
  "}"
}

///|
/// Cardinal and ordinal categories for an integer count in one locale, with a
/// small table of the first thirteen counts for the category board.
#export_name("browser_plural")
pub fn browser_plural(locale_tag : String, count : Int32) -> String {
  let loc = match parse_locale(locale_tag) {
    Some(l) => l
    None =>
      return "{\"ok\":false,\"error\":" +
        jstr("Invalid locale: " + locale_tag) +
        "}"
  }
  let card = @mooni18n.cardinal(loc, count)
  let ord = @mooni18n.ordinal(loc, count)
  let categories = [
    @mooni18n.PluralCategory::Zero,
    @mooni18n.PluralCategory::One,
    @mooni18n.PluralCategory::Two,
    @mooni18n.PluralCategory::Few,
    @mooni18n.PluralCategory::Many,
    @mooni18n.PluralCategory::Other,
  ]
  let cats = StringBuilder()
  cats.write_char('[')
  let mut first = true
  for c in categories {
    if !first {
      cats.write_char(',')
    }
    first = false
    cats.write_string(
      "{\"name\":" +
      jstr(c.as_str()) +
      ",\"active\":" +
      (if c == card { "true" } else { "false" }) +
      "}",
    )
  }
  cats.write_char(']')
  let table = StringBuilder()
  table.write_char('[')
  for i = 0; i < 13; i = i + 1 {
    if i > 0 {
      table.write_char(',')
    }
    table.write_string(
      "{\"n\":" +
      i.to_string() +
      ",\"category\":" +
      jstr(@mooni18n.cardinal(loc, i).as_str()) +
      "}",
    )
  }
  table.write_char(']')
  "{\"ok\":true,\"locale\":" +
  jstr(loc.to_tag()) +
  ",\"count\":" +
  count.to_string() +
  ",\"cardinal\":" +
  jstr(card.as_str()) +
  ",\"ordinal\":" +
  jstr(ord.as_str()) +
  ",\"categories\":" +
  cats.to_string() +
  ",\"table\":" +
  table.to_string() +
  "}"
}

///|
/// Format an ICU pattern with `{name}` and an optional plural count.
#export_name("browser_format")
pub fn browser_format(
  locale_tag : String,
  pattern : String,
  count : Int32,
  name : String,
) -> String {
  let loc = match parse_locale(locale_tag) {
    Some(l) => l
    None =>
      return "{\"ok\":false,\"error\":" +
        jstr("Invalid locale: " + locale_tag) +
        "}"
  }
  let args : Map[String, String] = Map([("name", name)])
  let pattern_has_plural = pattern.find(", plural,") is Some(_)
  let output = if pattern_has_plural {
    @mooni18n.format_icu(loc, pattern, args, count~)
  } else {
    @mooni18n.format_icu(loc, pattern, args)
  }
  "{\"ok\":true,\"output\":" +
  jstr(output) +
  ",\"cardinal\":" +
  jstr(@mooni18n.cardinal(loc, count).as_str()) +
  "}"
}

///|
/// Parse a `.po` or `.ftl` catalog, look up one key, and format the entry
/// through ICU placeholders and the plural count.
#export_name("browser_catalog")
pub fn browser_catalog(
  locale_tag : String,
  kind : String,
  source : String,
  key : String,
  count : Int32,
  name : String,
) -> String {
  let loc = match parse_locale(locale_tag) {
    Some(l) => l
    None =>
      return "{\"ok\":false,\"error\":" +
        jstr("Invalid locale: " + locale_tag) +
        "}"
  }
  let cat = if kind == "ftl" {
    @mooni18n.parse_ftl(loc, source)
  } else {
    @mooni18n.parse_po(loc, source)
  }
  let entry = @mooni18n.Catalog::lookup(cat, loc, key)
  let args : Map[String, String] = Map([("name", name)])
  match entry {
    Some(text) => {
      // Fluent variables use `{ $name }`, which format_icu already replaces.
      let has_plural = text.find(", plural,") is Some(_)
      let formatted = if has_plural {
        @mooni18n.format_icu(loc, text, args, count~)
      } else {
        @mooni18n.format_icu(loc, text, args)
      }
      "{\"ok\":true,\"found\":true,\"entry\":" +
      jstr(text) +
      ",\"formatted\":" +
      jstr(formatted) +
      ",\"cardinal\":" +
      jstr(@mooni18n.cardinal(loc, count).as_str()) +
      "}"
    }
    None =>
      "{\"ok\":true,\"found\":false,\"entry\":\"\",\"formatted\":\"\",\"cardinal\":" +
      jstr(@mooni18n.cardinal(loc, count).as_str()) +
      "}"
  }
}
