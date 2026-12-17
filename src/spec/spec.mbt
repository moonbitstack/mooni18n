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
/// The six CLDR plural categories: `zero`, `one`, `two`, `few`, `many`, `other`.
#derive(Eq, @debug.Debug)
pub(all) enum PluralCategory {
  Zero
  One
  Two
  Few
  Many
  Other
}

///|
/// Lower-case CLDR name of the category, from `"zero"` through `"other"`.
pub fn PluralCategory::as_str(self : PluralCategory) -> String {
  match self {
    Zero => "zero"
    One => "one"
    Two => "two"
    Few => "few"
    Many => "many"
    Other => "other"
  }
}

///|
/// A canonical BCP 47 language tag split into language, optional script and
/// region, and variants.
#derive(Eq, @debug.Debug)
pub(all) struct Locale {
  language : String
  script : String?
  region : String?
  variants : Array[String]
}

///|
fn is_alpha(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  for ch in s {
    let ok = (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z')
    if !ok {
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
      (parts[idx].length() == 3 && is_alnum(parts[idx]))
    ) {
    region = Some(@moonucd.upper(parts[idx][:]))
    idx = idx + 1
  }
  let variants : Array[String] = []
  while idx < parts.length() {
    variants.push(@moonucd.lower(parts[idx][:]))
    idx = idx + 1
  }
  { language: lang, script, region, variants, }
}

///|
/// Write the locale back as a canonical BCP 47 tag.
pub fn Locale::to_tag(self : Locale) -> String {
  let sb = StringBuilder()
  sb.write_string(self.language)
  match self.script {
    Some(s) => {
      sb.write_char('-')
      sb.write_string(s)
    }
    None => ()
  }
  match self.region {
    Some(r) => {
      sb.write_char('-')
      sb.write_string(r)
    }
    None => ()
  }
  for v in self.variants {
    sb.write_char('-')
    sb.write_string(v)
  }
  sb.to_string()
}

///|
fn parse_q_milli(s : String) -> Int32 {
  let t = s.trim().to_owned()
  if t == "1" || t == "1.0" || t == "1.00" || t == "1.000" {
    return 1000
  }
  if t == "0" || t == "0.0" {
    return 0
  }
  if t.has_prefix("0.") {
    let frac = t[2:].to_owned()
    let mut val : Int32 = 0
    let mut mult : Int32 = 100
    for ch in frac {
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
/// RFC 9110 `Accept-Language` negotiation with q-weights and prefix fallback.
/// Preferences with `q=0` are ignored, `*` selects the first supported locale,
/// and matching tries the exact tag, then language and script, then language
/// before returning `fallback`.
pub fn negotiate_locale(
  accept_language : String,
  supported : ArrayView[Locale],
  fallback : Locale,
) -> Locale {
  if supported.length() == 0 {
    return fallback
  }
  let prefs : Array[(String, Int32, Int32)] = []
  let mut seq : Int32 = 0
  for raw_item in accept_language.split(",") {
    let item = raw_item.trim().to_owned()
    if item == "" {
      continue
    }
    let segs : Array[String] = []
    for s in item.split(";") {
      segs.push(s.trim().to_owned())
    }
    let tag = segs[0]
    let mut q : Int32 = 1000
    for i = 1; i < segs.length(); i = i + 1 {
      if segs[i].has_prefix("q=") {
        q = parse_q_milli(segs[i][2:].to_owned())
      }
    }
    if q > 0 {
      prefs.push((tag, q, seq))
      seq = seq + 1
    }
  }
  prefs.sort_by(fn(a, b) {
    if a.1 != b.1 {
      b.1.compare(a.1)
    } else {
      a.2.compare(b.2)
    }
  })
  for pref in prefs {
    if pref.0 == "*" {
      return supported[0]
    }
    let parsed_opt : Locale? = Some(Locale::parse(pref.0)) catch { _ => None }
    match parsed_opt {
      Some(want) => {
        let want_tag = want.to_tag()
        for sup in supported {
          if sup.to_tag() == want_tag {
            return sup
          }
        }
        for sup in supported {
          if sup.language == want.language && sup.script == want.script {
            return sup
          }
        }
        for sup in supported {
          if sup.language == want.language {
            return sup
          }
        }
      }
      None => ()
    }
  }
  fallback
}

///|
/// Open message catalog contract for custom backends (e.g. VFS, compiled bundles).
/// `lookup` returns a plain message; `lookup_plural` returns a message for one
/// CLDR plural category.
pub(open) trait Catalog {
  fn lookup(Self, Locale, String) -> String?
  fn lookup_plural(Self, Locale, String, PluralCategory) -> String?
}

///|
/// In-memory catalog backed by a map of messages and a map of plural forms.
/// Lookups try the full locale tag first and then the bare language.
pub struct MapCatalog {
  entries : Map[String, String]
  plurals : Map[String, String]
}

///|
/// Create an empty catalog.
pub fn MapCatalog::new() -> MapCatalog {
  { entries: Map([]), plurals: Map([]), }
}

///|
/// Store a plain message for `key` under the locale's full tag.
pub fn MapCatalog::insert(
  self : MapCatalog,
  locale : Locale,
  key : String,
  msg : String,
) -> Unit {
  self.entries["\{locale.to_tag()}::\{key}"] = msg
}

///|
/// Store a plural message for `key` and one plural category under the
/// locale's full tag.
pub fn MapCatalog::insert_plural(
  self : MapCatalog,
  locale : Locale,
  key : String,
  cat : PluralCategory,
  msg : String,
) -> Unit {
  self.plurals["\{locale.to_tag()}::\{key}::\{cat.as_str()}"] = msg
}

///|
pub impl Catalog for MapCatalog with fn lookup(self, locale, key) {
  let exact = "\{locale.to_tag()}::\{key}"
  match self.entries.get(exact) {
    Some(v) => Some(v)
    None => self.entries.get("\{locale.language}::\{key}")
  }
}

///|
pub impl Catalog for MapCatalog with fn lookup_plural(self, locale, key, cat) {
  let exact = "\{locale.to_tag()}::\{key}::\{cat.as_str()}"
  match self.plurals.get(exact) {
    Some(v) => Some(v)
    None => self.plurals.get("\{locale.language}::\{key}::\{cat.as_str()}")
  }
}

///|
/// Registry for custom inline message formatters (e.g. currency, date).
/// Formatters take the raw argument string and return the rendered string.
pub struct FormatterRegistry {
  formatters : Map[String, (String) -> String]
}

///|
/// Create an empty formatter registry.
pub fn FormatterRegistry::new() -> FormatterRegistry {
  { formatters: Map([]), }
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
/// Apply the formatter registered under `name` to `arg`, or return `None`
/// when no such formatter exists.
pub fn FormatterRegistry::apply(
  self : FormatterRegistry,
  name : String,
  arg : String,
) -> String? {
  self.formatters.get(name).map(fn(f) { f(arg) })
}
