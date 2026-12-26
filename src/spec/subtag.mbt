///|
/// Look up a Unicode `-u-` extension value by its two-letter key (e.g. `"ca"`).
pub fn Locale::unicode_ext_get(self : Locale, key : String) -> String? {
  let k = @moonucd.lower(key[:])
  for pair in self.unicode_ext {
    if pair.0 == k {
      return Some(pair.1)
    }
  }
  None
}

///|
/// Return the `-u-ca-*` calendar extension value if present.
pub fn Locale::calendar(self : Locale) -> String? {
  self.unicode_ext_get("ca")
}

///|
/// Return the `-u-nu-*` numbering system extension value if present.
pub fn Locale::numbering_system(self : Locale) -> String? {
  self.unicode_ext_get("nu")
}

///|
/// Return the `-u-hc-*` hour cycle extension value if present.
pub fn Locale::hour_cycle(self : Locale) -> String? {
  self.unicode_ext_get("hc")
}

///|
/// Return the `-u-co-*` collation extension value if present.
pub fn Locale::collation(self : Locale) -> String? {
  self.unicode_ext_get("co")
}

///|
/// Return the `-t-*` transform extension body if present.
pub fn Locale::transform(self : Locale) -> String? {
  self.transform_ext
}

///|
/// Return the `-x-*` private-use subtags.
pub fn Locale::private_subtags(self : Locale) -> ArrayView[String] {
  self.private_use[:]
}

///|
/// Apply CLDR language and territory alias replacements (`iw -> he`, `in -> id`,
/// `ji -> yi`, `BU -> MM`, `UK -> GB`, etc.) and sort variants canonically.
pub fn Locale::canonicalize(self : Locale) -> Locale {
  let (lang, extra_script) = match cldr_lang_alias(self.language) {
    Some((new_lang, sc)) => (new_lang, sc)
    None => (self.language, None)
  }
  let script = match self.script {
    Some(s) => Some(s)
    None => extra_script
  }
  let region = match self.region {
    Some(r) => Some(cldr_region_alias(r).unwrap_or(r))
    None => None
  }
  let vars = self.variants.copy()
  vars.sort()
  let uext = self.unicode_ext.copy()
  uext.sort_by(fn(a, b) {
    let kc = a.0.compare(b.0)
    if kc != 0 {
      kc
    } else {
      a.1.compare(b.1)
    }
  })
  {
    language: lang,
    script,
    region,
    variants: vars,
    unicode_ext: uext,
    transform_ext: self.transform_ext,
    private_use: self.private_use.copy(),
  }
}

///|
/// Expand missing language, script, or region subtags via CLDR `LikelySubtags`
/// (UTS #35 Add Likely Subtags, e.g. `zh` -> `zh-Hans-CN`, `zh-TW` -> `zh-Hant-TW`).
pub fn Locale::maximize(self : Locale) -> Locale {
  let c = self.canonicalize()
  if c.language != "und" && c.script is Some(_) && c.region is Some(_) {
    return c
  }
  let candidates : Array[String] = []
  if c.script is Some(s) && c.region is Some(r) {
    candidates.push("\{c.language}-\{s}-\{r}")
  }
  if c.script is Some(s) {
    candidates.push("\{c.language}-\{s}")
  }
  if c.region is Some(r) {
    candidates.push("\{c.language}-\{r}")
  }
  candidates.push(c.language)
  if c.script is Some(s) {
    candidates.push("und-\{s}")
  }
  if c.region is Some(r) {
    candidates.push("und-\{r}")
  }
  candidates.push("und")
  for key in candidates {
    if cldr_likely_subtags(key) is Some((ml, ms, mr)) {
      return {
        language: if c.language == "und" {
          ml
        } else {
          c.language
        },
        script: Some(c.script.unwrap_or(ms)),
        region: Some(c.region.unwrap_or(mr)),
        variants: c.variants,
        unicode_ext: c.unicode_ext,
        transform_ext: c.transform_ext,
        private_use: c.private_use,
      }
    }
  }
  c
}

///|
fn bare_locale(lang : String, script : String?, region : String?) -> Locale {
  {
    language: lang,
    script,
    region,
    variants: [],
    unicode_ext: [],
    transform_ext: None,
    private_use: [],
  }
}

///|
/// Strip redundant script or region subtags via CLDR `LikelySubtags`
/// (UTS #35 Remove Likely Subtags, e.g. `zh-Hans-CN` -> `zh`, `zh-Hant-TW` -> `zh-TW`).
pub fn Locale::minimize(self : Locale) -> Locale {
  let max = self.maximize()
  let max_core = bare_locale(max.language, max.script, max.region)
  let base_lang = bare_locale(max.language, None, None)
  let chosen = if base_lang.maximize() == max_core {
    base_lang
  } else {
    let with_region = bare_locale(max.language, None, max.region)
    if with_region.maximize() == max_core {
      with_region
    } else {
      let with_script = bare_locale(max.language, max.script, None)
      if with_script.maximize() == max_core {
        with_script
      } else {
        max_core
      }
    }
  }
  {
    language: chosen.language,
    script: chosen.script,
    region: chosen.region,
    variants: max.variants,
    unicode_ext: max.unicode_ext,
    transform_ext: max.transform_ext,
    private_use: max.private_use,
  }
}
