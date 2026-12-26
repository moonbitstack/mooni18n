///|
/// RFC 4647 locale matching strategies for `negotiate_with`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum NegotiateStrategy {
  Lookup
  BasicFiltering
  ExtendedFiltering
}

///|
pub impl Show for NegotiateStrategy with fn output(self, logger) {
  match self {
    Lookup => logger.write_string("Lookup")
    BasicFiltering => logger.write_string("BasicFiltering")
    ExtendedFiltering => logger.write_string("ExtendedFiltering")
  }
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
    let mut acc : Int32 = 0
    let mut mult : Int32 = 100
    for ch in frac {
      if ch >= '0' && ch <= '9' && mult >= 1 {
        acc = acc + (ch.to_int() - '0'.to_int()) * mult
        mult = mult / 10
      }
    }
    if acc < 0 {
      0
    } else if acc > 1000 {
      1000
    } else {
      acc
    }
  } else {
    1000
  }
}

///|
fn parse_accept_prefs(
  accept_language : String,
) -> Array[(String, Int32, Int32)] {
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
  prefs
}

///|
/// Return the immediate CLDR parent locale without blindly truncating scripts
/// (e.g. `zh-Hant-MO -> zh-Hant-HK -> zh-Hant -> und`, `es-AR -> es-419 -> es -> und`).
pub fn Locale::parent(self : Locale) -> Locale? {
  if self.language == "und" &&
    self.script is None &&
    self.region is None &&
    self.variants.is_empty() &&
    self.unicode_ext.is_empty() &&
    self.transform_ext is None &&
    self.private_use.is_empty() {
    return None
  }
  // Drop extensions first
  if !self.unicode_ext.is_empty() ||
    self.transform_ext is Some(_) ||
    !self.private_use.is_empty() {
    return Some({
      language: self.language,
      script: self.script,
      region: self.region,
      variants: self.variants.copy(),
      unicode_ext: [],
      transform_ext: None,
      private_use: [],
    })
  }
  // Drop trailing variant
  if !self.variants.is_empty() {
    let vars = self.variants[:self.variants.length() - 1].to_owned()
    return Some({
      language: self.language,
      script: self.script,
      region: self.region,
      variants: vars,
      unicode_ext: [],
      transform_ext: None,
      private_use: [],
    })
  }
  // Check explicit CLDR ParentLocales table
  let tag = self.to_tag()
  match cldr_parent_locale(tag) {
    Some(ptag) => {
      let parsed : Locale? = Some(Locale::parse(ptag)) catch { _ => None }
      match parsed {
        Some(p) => return Some(p)
        None => ()
      }
    }
    None => ()
  }
  // Truncate region -> script -> und
  if self.region is Some(_) {
    return Some({
      language: self.language,
      script: self.script,
      region: None,
      variants: [],
      unicode_ext: [],
      transform_ext: None,
      private_use: [],
    })
  }
  if self.script is Some(_) {
    return Some({
      language: self.language,
      script: None,
      region: None,
      variants: [],
      unicode_ext: [],
      transform_ext: None,
      private_use: [],
    })
  }
  Some(Locale::und())
}

///|
/// Return the complete CLDR non-truncating parent fallback chain starting with
/// `self` and terminating at `und` (e.g. `zh-Hant-HK -> zh-Hant -> und`,
/// never falling back from Traditional Chinese to Simplified `zh`).
pub fn Locale::fallback_chain(self : Locale) -> Array[Locale] {
  let chain : Array[Locale] = [self]
  let mut cur = self
  let mut steps = 0
  while steps < 16 {
    match cur.parent() {
      Some(p) => {
        if p == cur {
          break
        }
        chain.push(p)
        cur = p
      }
      None => break
    }
    steps = steps + 1
  }
  chain
}

///|
fn scripts_compatible(a : Locale, b : Locale) -> Bool {
  let ma = a.maximize()
  let mb = b.maximize()
  match (ma.script, mb.script) {
    (Some(sa), Some(sb)) => sa == sb
    _ => true
  }
}

///|
fn lookup_one(want : Locale, supported : ArrayView[Locale]) -> Locale? {
  let want_canon = want.canonicalize()
  let want_tag = want_canon.to_tag()
  // 1. Exact canonical tag match
  for sup in supported {
    if sup.canonicalize().to_tag() == want_tag {
      return Some(sup)
    }
  }
  // 2. CLDR non-truncating parent chain match (excluding root `und`)
  for anc in want_canon.fallback_chain() {
    if anc.language == "und" {
      continue
    }
    let atag = anc.to_tag()
    for sup in supported {
      if sup.canonicalize().to_tag() == atag {
        return Some(sup)
      }
    }
  }
  // 3. Language + maximized script match (handles zh-CN -> zh-Hans, zh-Hant-HK -> zh-Hant-TW)
  let want_max = want_canon.maximize()
  for sup in supported {
    let sup_max = sup.maximize()
    if sup_max.language == want_max.language &&
      sup_max.script == want_max.script {
      return Some(sup)
    }
  }
  // 4. Bare language fallback ONLY when scripts do not conflict
  for sup in supported {
    if sup.canonicalize().language == want_canon.language &&
      scripts_compatible(want_canon, sup) {
      return Some(sup)
    }
  }
  None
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
  let prefs = parse_accept_prefs(accept_language)
  for pref in prefs {
    if pref.0 == "*" {
      return supported[0]
    }
    let parsed_opt : Locale? = Some(Locale::parse(pref.0)) catch { _ => None }
    match parsed_opt {
      Some(want) =>
        match lookup_one(want, supported) {
          Some(hit) => return hit
          None => ()
        }
      None => ()
    }
  }
  fallback
}

///|
fn split_lower_subtags(s : String) -> Array[String] {
  let out : Array[String] = []
  for p in s.split("-") {
    for sub in p.to_owned().split("_") {
      let tok = @moonucd.lower(sub.trim())
      if tok != "" {
        out.push(tok)
      }
    }
  }
  out
}

///|
fn basic_filter_match(range : String, tag : String) -> Bool {
  let r = @moonucd.lower(range.trim())
  if r == "*" {
    return true
  }
  let t = @moonucd.lower(tag[:])
  t == r || t.has_prefix(r + "-")
}

///|
/// RFC 4647 §3.3.2 extended language range matching.
fn extended_filter_match(range : String, tag : String) -> Bool {
  let r_subs = split_lower_subtags(range)
  let t_subs = split_lower_subtags(tag)
  if r_subs.is_empty() || t_subs.is_empty() {
    return false
  }
  if r_subs[0] != "*" && r_subs[0] != t_subs[0] {
    return false
  }
  let mut ri = 1
  let mut ti = 1
  while ri < r_subs.length() {
    if r_subs[ri] == "*" {
      ri = ri + 1
      continue
    }
    if ti >= t_subs.length() {
      return false
    }
    if r_subs[ri] == t_subs[ti] {
      ri = ri + 1
      ti = ti + 1
    } else if t_subs[ti].length() == 1 {
      // RFC 4647 §3.3.2 step 3C: single-letter subtag blocks skipping
      return false
    } else {
      ti = ti + 1
    }
  }
  true
}

///|
/// Negotiate locales using one of the three RFC 4647 strategies (`Lookup`,
/// `BasicFiltering`, or `ExtendedFiltering`). `Lookup` returns a single best
/// match (or `[fallback]`); filtering modes return all matching supported
/// locales ordered by `Accept-Language` `q`-weight without duplicates.
pub fn negotiate_with(
  accept_language : String,
  supported : ArrayView[Locale],
  fallback : Locale,
  strategy~ : NegotiateStrategy = Lookup,
) -> Array[Locale] {
  match strategy {
    Lookup => [negotiate_locale(accept_language, supported, fallback)]
    BasicFiltering | ExtendedFiltering => {
      if supported.length() == 0 {
        return []
      }
      let prefs = parse_accept_prefs(accept_language)
      let out : Array[Locale] = []
      let seen : Map[String, Bool] = Map([])
      for pref in prefs {
        for sup in supported {
          let tag = sup.to_tag()
          if seen.contains(tag) {
            continue
          }
          let matched = match strategy {
            BasicFiltering => basic_filter_match(pref.0, tag)
            ExtendedFiltering => extended_filter_match(pref.0, tag)
            Lookup => false
          }
          if matched {
            seen[tag] = true
            out.push(sup)
          }
        }
      }
      out
    }
  }
}
