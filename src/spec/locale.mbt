///|
/// Errors raised while parsing a locale tag or resolving a catalog entry.
#derive(Eq, @debug.Debug)
pub(all) suberror Refused {
  InvalidLocale(String)
  ParseError(String)
  MissingKey(String)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    InvalidLocale(m) => logger.write_string("Refused::InvalidLocale(\{m})")
    ParseError(m) => logger.write_string("Refused::ParseError(\{m})")
    MissingKey(m) => logger.write_string("Refused::MissingKey(\{m})")
  }
}

///|
/// A canonical BCP 47 language tag split into language, optional script and
/// region, and variants.
///
/// Also carries Unicode `-u-`, transform `-t-`, and private-use `-x-` extensions.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) struct Locale {
  language : String
  script : String?
  region : String?
  variants : Array[String]
  unicode_ext : Array[(String, String)]
  transform_ext : String?
  private_use : Array[String]
}

///|
pub impl Show for Locale with fn output(self, logger) {
  logger.write_string(self.to_tag())
}

///|
fn is_alpha(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  for ch in s {
    if !((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z')) {
      return false
    }
  }
  true
}

///|
fn is_alnum(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  for ch in s {
    let ok = (ch >= 'a' && ch <= 'z') ||
      (ch >= 'A' && ch <= 'Z') ||
      (ch >= '0' && ch <= '9')
    if !ok {
      return false
    }
  }
  true
}

///|
fn is_digits(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  for ch in s {
    if ch < '0' || ch > '9' {
      return false
    }
  }
  true
}

///|
/// Return the root undetermined locale (`"und"`).
pub fn Locale::und() -> Locale {
  {
    language: "und",
    script: None,
    region: None,
    variants: [],
    unicode_ext: [],
    transform_ext: None,
    private_use: [],
  }
}

///|
fn parse_unicode_ext(
  parts : Array[String],
  start : Int32,
) -> (Array[(String, String)], Int32) raise Refused {
  let out : Array[(String, String)] = []
  let mut idx = start
  while idx < parts.length() && parts[idx].length() > 1 {
    let tok = @moonucd.lower(parts[idx][:])
    if !is_alnum(tok) {
      raise Refused::InvalidLocale("invalid unicode extension subtag: \{tok}")
    }
    if tok.length() == 2 {
      idx = idx + 1
      let vals : Array[String] = []
      while idx < parts.length() && parts[idx].length() >= 3 {
        let v = @moonucd.lower(parts[idx][:])
        if !is_alnum(v) {
          raise Refused::InvalidLocale("invalid unicode extension value: \{v}")
        }
        vals.push(v)
        idx = idx + 1
      }
      out.push((tok, if vals.is_empty() { "true" } else { vals.join("-") }))
    } else {
      out.push(("", tok))
      idx = idx + 1
    }
  }
  if out.is_empty() {
    raise Refused::InvalidLocale("empty -u- extension")
  }
  out.sort_by(fn(a, b) {
    let kc = a.0.compare(b.0)
    if kc != 0 {
      kc
    } else {
      a.1.compare(b.1)
    }
  })
  (out, idx)
}

///|
/// Parse and canonicalise a BCP 47 tag (e.g. "zh-hans-cn" -> "zh-Hans-CN").
/// Underscore separators are accepted; an empty or malformed tag raises
/// `Refused::InvalidLocale`.
pub fn Locale::parse(tag : String) -> Locale raise Refused {
  let clean = tag.trim().to_owned()
  if clean == "" {
    raise Refused::InvalidLocale("empty locale tag")
  }
  let parts : Array[String] = []
  for p in clean.split("-") {
    for sub in p.to_owned().split("_") {
      let tok = sub.to_owned()
      if tok == "" {
        raise Refused::InvalidLocale("empty subtag in \{tag}")
      }
      parts.push(tok)
    }
  }
  let lang = @moonucd.lower(parts[0][:])
  if !is_alpha(lang) || lang.length() < 2 || lang.length() > 3 {
    raise Refused::InvalidLocale("invalid primary language: \{parts[0]}")
  }
  let mut idx = 1
  let mut script : String? = None
  if idx < parts.length() && parts[idx].length() == 4 && is_alpha(parts[idx]) {
    let s_chars = @moonucd.lower(parts[idx][:]).to_array()
    s_chars[0] = @moonucd.simple_title(s_chars[0])
    script = Some(String::from_array(s_chars))
    idx = idx + 1
  }
  let mut region : String? = None
  if idx < parts.length() &&
    (
      (parts[idx].length() == 2 && is_alpha(parts[idx])) ||
      (parts[idx].length() == 3 && is_digits(parts[idx]))
    ) {
    region = Some(@moonucd.upper(parts[idx][:]))
    idx = idx + 1
  }
  let variants : Array[String] = []
  while idx < parts.length() && parts[idx].length() > 1 {
    let v = @moonucd.lower(parts[idx][:])
    if !is_alnum(v) {
      raise Refused::InvalidLocale("invalid variant subtag: \{parts[idx]}")
    }
    variants.push(v)
    idx = idx + 1
  }
  let (unicode_ext, transform_ext, private_use) = parse_extensions(
    parts, idx, tag,
  )
  {
    language: lang,
    script,
    region,
    variants,
    unicode_ext,
    transform_ext,
    private_use,
  }
}

///|
fn parse_extensions(
  parts : Array[String],
  start : Int32,
  tag : String,
) -> (Array[(String, String)], String?, Array[String]) raise Refused {
  let mut idx = start
  let mut unicode_ext : Array[(String, String)] = []
  let mut transform_ext : String? = None
  let private_use : Array[String] = []
  let mut seen_u = false
  let mut seen_t = false
  while idx < parts.length() {
    let sig = @moonucd.lower(parts[idx][:])
    if sig.length() != 1 || !is_alnum(sig) {
      raise Refused::InvalidLocale("unexpected subtag: \{parts[idx]}")
    }
    idx = idx + 1
    if sig == "u" {
      if seen_u {
        raise Refused::InvalidLocale("duplicate -u- extension in \{tag}")
      }
      seen_u = true
      let (u_pairs, next_idx) = parse_unicode_ext(parts, idx)
      unicode_ext = u_pairs
      idx = next_idx
    } else if sig == "t" {
      if seen_t {
        raise Refused::InvalidLocale("duplicate -t- extension in \{tag}")
      }
      seen_t = true
      let t_parts : Array[String] = []
      while idx < parts.length() && parts[idx].length() > 1 {
        let tp = @moonucd.lower(parts[idx][:])
        if !is_alnum(tp) {
          raise Refused::InvalidLocale("invalid -t- subtag: \{parts[idx]}")
        }
        t_parts.push(tp)
        idx = idx + 1
      }
      if t_parts.is_empty() {
        raise Refused::InvalidLocale("empty -t- extension in \{tag}")
      }
      transform_ext = Some(t_parts.join("-"))
    } else if sig == "x" {
      if idx >= parts.length() {
        raise Refused::InvalidLocale("empty -x- private-use in \{tag}")
      }
      while idx < parts.length() {
        let px = @moonucd.lower(parts[idx][:])
        if !is_alnum(px) {
          raise Refused::InvalidLocale("invalid -x- subtag: \{parts[idx]}")
        }
        private_use.push(px)
        idx = idx + 1
      }
    } else {
      let mut any = false
      while idx < parts.length() && parts[idx].length() > 1 {
        if !is_alnum(parts[idx]) {
          raise Refused::InvalidLocale(
            "invalid extension subtag: \{parts[idx]}",
          )
        }
        any = true
        idx = idx + 1
      }
      if !any {
        raise Refused::InvalidLocale("empty -\{sig}- extension in \{tag}")
      }
    }
  }
  (unicode_ext, transform_ext, private_use)
}

///|
/// Write the locale back as a canonical BCP 47 tag.
pub fn Locale::to_tag(self : Locale) -> String {
  let sb = StringBuilder()
  sb.write_string(self.language)
  if self.script is Some(s) {
    sb.write_char('-')
    sb.write_string(s)
  }
  if self.region is Some(r) {
    sb.write_char('-')
    sb.write_string(r)
  }
  for v in self.variants {
    sb.write_char('-')
    sb.write_string(v)
  }
  if self.transform_ext is Some(t) {
    sb.write_string("-t-")
    sb.write_string(t)
  }
  if !self.unicode_ext.is_empty() {
    sb.write_string("-u")
    for pair in self.unicode_ext {
      sb.write_char('-')
      if pair.0 == "" {
        sb.write_string(pair.1)
      } else {
        sb.write_string(pair.0)
        if pair.1 != "true" && pair.1 != "" {
          sb.write_char('-')
          sb.write_string(pair.1)
        }
      }
    }
  }
  if !self.private_use.is_empty() {
    sb.write_string("-x")
    for px in self.private_use {
      sb.write_char('-')
      sb.write_string(px)
    }
  }
  sb.to_string()
}
