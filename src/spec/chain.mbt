///|
/// Multi-layer fallback catalog combining ordered `&Catalog` layers (e.g.
/// tenant override -> regional bundle -> base bundle) along CLDR parent chains.
pub struct CatalogChain {
  layers : Array[&Catalog]
  fallbacks : Array[Locale]
}

///|
/// Create an empty `CatalogChain`.
pub fn CatalogChain::new() -> CatalogChain {
  { layers: [], fallbacks: [], }
}

///|
/// Create a `CatalogChain` from an ordered array of catalog layers.
pub fn CatalogChain::from_layers(
  layers : Array[&Catalog],
  fallbacks~ : Array[Locale] = [],
) -> CatalogChain {
  { layers: layers.copy(), fallbacks: fallbacks.copy(), }
}

///|
/// Append a lower-priority layer to the end of the chain.
pub fn CatalogChain::push_layer(self : CatalogChain, layer : &Catalog) -> Unit {
  self.layers.push(layer)
}

///|
/// Append a terminal fallback locale tried after `locale.fallback_chain()`
/// misses across all layers (e.g. `en` after `zh-Hant-HK -> zh-Hant -> und`).
pub fn CatalogChain::push_fallback(
  self : CatalogChain,
  locale : Locale,
) -> Unit {
  self.fallbacks.push(locale)
}

///|
/// Number of catalog layers currently in the chain.
pub fn CatalogChain::len(self : CatalogChain) -> Int32 {
  self.layers.length()
}

///|
/// Index lookup shorthand `chain[(locale, key)]`.
#alias("_[_]")
pub fn CatalogChain::at(
  self : CatalogChain,
  pair : (Locale, String),
) -> String? {
  Catalog::lookup(self, pair.0, pair.1)
}

///|
pub impl Catalog for CatalogChain with fn lookup(self, locale, key) {
  let chain = locale.fallback_chain()
  for layer in self.layers {
    for loc in chain {
      match layer.lookup(loc, key) {
        Some(v) => return Some(v)
        None => ()
      }
    }
  }
  for fb in self.fallbacks {
    let fb_chain = fb.fallback_chain()
    for layer in self.layers {
      for loc in fb_chain {
        match layer.lookup(loc, key) {
          Some(v) => return Some(v)
          None => ()
        }
      }
    }
  }
  None
}

///|
pub impl Catalog for CatalogChain with fn lookup_plural(self, locale, key, cat) {
  let chain = locale.fallback_chain()
  for layer in self.layers {
    for loc in chain {
      match layer.lookup_plural(loc, key, cat) {
        Some(v) => return Some(v)
        None => ()
      }
    }
  }
  for fb in self.fallbacks {
    let fb_chain = fb.fallback_chain()
    for layer in self.layers {
      for loc in fb_chain {
        match layer.lookup_plural(loc, key, cat) {
          Some(v) => return Some(v)
          None => ()
        }
      }
    }
  }
  None
}

///|
/// Multi-domain message bundle isolating namespaces (analogous to gettext
/// `dgettext` domains) while implementing `Catalog` for its default domain.
pub struct Bundle {
  default_domain : String
  domains : Map[String, &Catalog]
}

///|
/// Create an empty multi-domain `Bundle` with `default_domain` (defaults to
/// `"messages"`).
pub fn Bundle::new(default_domain~ : String = "messages") -> Bundle {
  { default_domain, domains: Map([]), }
}

///|
/// Register or replace a catalog under `domain`.
pub fn Bundle::register_domain(
  self : Bundle,
  domain : String,
  catalog : &Catalog,
) -> Unit {
  self.domains[domain] = catalog
}

///|
/// Return the catalog registered under `domain`, if any.
pub fn Bundle::domain(self : Bundle, domain : String) -> &Catalog? {
  self.domains.get(domain)
}

///|
/// Look up a plain message inside a specific `domain`.
pub fn Bundle::lookup_domain(
  self : Bundle,
  domain : String,
  locale : Locale,
  key : String,
) -> String? {
  match self.domains.get(domain) {
    Some(cat) => cat.lookup(locale, key)
    None => None
  }
}

///|
/// Look up a plural message inside a specific `domain`.
pub fn Bundle::lookup_domain_plural(
  self : Bundle,
  domain : String,
  locale : Locale,
  key : String,
  cat : PluralCategory,
) -> String? {
  match self.domains.get(domain) {
    Some(c) => c.lookup_plural(locale, key, cat)
    None => None
  }
}

///|
/// Index lookup shorthand `bundle[(domain, locale, key)]`.
#alias("_[_]")
pub fn Bundle::at(self : Bundle, triple : (String, Locale, String)) -> String? {
  self.lookup_domain(triple.0, triple.1, triple.2)
}

///|
pub impl Catalog for Bundle with fn lookup(self, locale, key) {
  self.lookup_domain(self.default_domain, locale, key)
}

///|
pub impl Catalog for Bundle with fn lookup_plural(self, locale, key, cat) {
  self.lookup_domain_plural(self.default_domain, locale, key, cat)
}
