///|
/// The six CLDR plural categories: `zero`, `one`, `two`, `few`, `many`, `other`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum PluralCategory {
  Zero
  One
  Two
  Few
  Many
  Other
}

///|
pub impl Show for PluralCategory with fn output(self, logger) {
  logger.write_string(self.as_str())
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
/// Open message catalog contract for custom backends (e.g. VFS, compiled bundles).
/// `lookup` returns a plain message; `lookup_plural` returns a message for one
/// CLDR plural category.
pub(open) trait Catalog {
  fn lookup(Self, Locale, String) -> String?
  fn lookup_plural(Self, Locale, String, PluralCategory) -> String?
  fn lookup_context(Self, Locale, String, String) -> String? = _
  fn lookup_attr(Self, Locale, String, String) -> String? = _
}

///|
impl Catalog with fn lookup_context(self, locale, ctx, key) {
  self.lookup(locale, "\{ctx}\u{0004}\{key}")
}

///|
impl Catalog with fn lookup_attr(self, locale, key, attr) {
  self.lookup(locale, "\{key}.\{attr}")
}

///|
/// In-memory catalog backed by a map of messages and a map of plural forms.
/// Lookups try the full locale tag first and then the bare language.
///
/// Also walks the CLDR parent fallback chain before returning `None`.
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
/// Store a context-qualified message (`"<ctx>\u{0004}<key>"`) under the
/// locale's full tag.
pub fn MapCatalog::insert_context(
  self : MapCatalog,
  locale : Locale,
  ctx : String,
  key : String,
  msg : String,
) -> Unit {
  self.insert(locale, "\{ctx}\u{0004}\{key}", msg)
}

///|
/// Store an attribute message (`"<key>.<attr>"`) under the locale's full tag.
pub fn MapCatalog::insert_attr(
  self : MapCatalog,
  locale : Locale,
  key : String,
  attr : String,
  msg : String,
) -> Unit {
  self.insert(locale, "\{key}.\{attr}", msg)
}

///|
/// Index lookup shorthand `catalog[(locale, key)]`.
#alias("_[_]")
pub fn MapCatalog::at(self : MapCatalog, pair : (Locale, String)) -> String? {
  Catalog::lookup(self, pair.0, pair.1)
}

///|
pub impl Catalog for MapCatalog with fn lookup(self, locale, key) {
  for loc in locale.fallback_chain() {
    match self.entries.get("\{loc.to_tag()}::\{key}") {
      Some(v) => return Some(v)
      None => ()
    }
  }
  None
}

///|
pub impl Catalog for MapCatalog with fn lookup_plural(self, locale, key, cat) {
  let cstr = cat.as_str()
  for loc in locale.fallback_chain() {
    match self.plurals.get("\{loc.to_tag()}::\{key}::\{cstr}") {
      Some(v) => return Some(v)
      None => ()
    }
  }
  None
}
