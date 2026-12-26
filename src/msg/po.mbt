///|
fn unquote_po(s : String) -> String {
  let t = s.trim().to_owned()
  if t.length() >= 2 && t.has_prefix("\"") && t.has_suffix("\"") {
    let inner = t[1:t.length() - 1].to_owned()
    replace_all(
      replace_all(
        replace_all(replace_all(inner, "\\n", "\n"), "\\t", "\t"),
        "\\\"",
        "\"",
      ),
      "\\\\",
      "\\",
    )
  } else {
    t
  }
}

///|
/// Full GNU gettext `.po` catalog supporting header `Plural-Forms` C-expression
/// evaluation, `msgctxt`, indexed `msgstr[0..k]` plurals, and `#, fuzzy` filtering.
pub struct PoCatalog {
  locale : @spec.Locale
  entries : Map[String, String]
  plurals : Map[String, Array[String]]
  nplurals : Int32
  plural_expr : PoPluralExpr?
}

///|
/// Parse GNU gettext `.po` source into a `PoCatalog` including header
/// `Plural-Forms` expression evaluation. Entries marked `#, fuzzy` are skipped
/// unless `include_fuzzy=true`.
pub fn PoCatalog::parse(
  locale : @spec.Locale,
  po_src : StringView,
  include_fuzzy~ : Bool = false,
) -> PoCatalog {
  let entries : Map[String, String] = Map([])
  let plurals : Map[String, Array[String]] = Map([])
  let mut nplurals : Int32 = @plural.plural_categories(locale).length()
  let mut plural_expr : PoPluralExpr? = None
  let mut cur_ctx = ""
  let mut has_ctx = false
  let mut cur_id = ""
  let mut has_id = false
  let mut cur_str = ""
  let mut cur_plurals : Array[(Int32, String)] = []
  let mut mode = ""
  let mut cur_pidx : Int32 = -1
  let mut is_fuzzy = false
  fn flush() -> Unit {
    if has_id {
      if cur_id == "" && !has_ctx {
        if extract_plural_forms_from_header(cur_str) is Some((np, pe)) {
          nplurals = np
          plural_expr = Some(pe)
        }
      } else if !is_fuzzy || include_fuzzy {
        let key = if has_ctx { cur_ctx + "\u{0004}" + cur_id } else { cur_id }
        if cur_str != "" {
          entries[key] = cur_str
        }
        if !cur_plurals.is_empty() {
          let mut max_i : Int32 = -1
          for pair in cur_plurals {
            if pair.0 > max_i {
              max_i = pair.0
            }
          }
          if max_i >= 0 {
            let forms : Array[String] = Array::make(max_i + 1, "")
            for pair in cur_plurals {
              if pair.0 >= 0 && pair.0 < forms.length() {
                forms[pair.0] = pair.1
              }
            }
            if !entries.contains(key) && forms[0] != "" {
              entries[key] = forms[0]
            }
            plurals[key] = forms
          }
        }
      }
    }
    cur_ctx = ""
    has_ctx = false
    cur_id = ""
    has_id = false
    cur_str = ""
    cur_plurals = []
    mode = ""
    cur_pidx = -1
    is_fuzzy = false
  }
  for raw_line in po_src.to_owned().split("\n") {
    let line = raw_line.trim().to_owned()
    if line == "" {
      flush()
      continue
    }
    if line.has_prefix("#,") {
      if line.contains("fuzzy") {
        is_fuzzy = true
      }
      continue
    }
    if line.has_prefix("#") {
      if has_id {
        flush()
      }
      continue
    }
    if line.has_prefix("msgctxt ") {
      if has_id {
        flush()
      }
      mode = "ctx"
      has_ctx = true
      cur_ctx = unquote_po(line[8:].to_owned())
    } else if line.has_prefix("msgid ") {
      if has_id {
        flush()
      }
      mode = "id"
      has_id = true
      cur_id = unquote_po(line[6:].to_owned())
    } else if line.has_prefix("msgid_plural ") {
      mode = "plural_id"
    } else if line.has_prefix("msgstr[") {
      if line.find("]") is Some(rb) {
        let idx = parse_int_ascii(line[7:rb].to_owned()).unwrap_or(0)
        mode = "pstr"
        cur_pidx = idx
        cur_plurals.push((idx, unquote_po(line[rb + 1:].trim().to_owned())))
      }
    } else if line.has_prefix("msgstr ") {
      mode = "str"
      cur_str = unquote_po(line[7:].to_owned())
    } else if line.has_prefix("\"") {
      let piece = unquote_po(line)
      if mode == "ctx" {
        cur_ctx = cur_ctx + piece
      } else if mode == "id" {
        cur_id = cur_id + piece
      } else if mode == "str" {
        cur_str = cur_str + piece
      } else if mode == "pstr" && !cur_plurals.is_empty() {
        let last = cur_plurals.length() - 1
        let (idx, prev) = cur_plurals[last]
        if idx == cur_pidx {
          cur_plurals[last] = (idx, prev + piece)
        }
      }
    }
  }
  flush()
  { locale, entries, plurals, nplurals, plural_expr, }
}

///|
/// Return the plural slot index `0..nplurals-1` for count `n`, using the
/// parsed `Plural-Forms` C expression if present or CLDR fallback otherwise.
pub fn PoCatalog::plural_index(self : PoCatalog, n : Int64) -> Int32 {
  match self.plural_expr {
    Some(expr) => {
      let idx = expr.eval(n)
      if idx >= 0 && idx < self.nplurals {
        idx
      } else {
        0
      }
    }
    None => {
      let cats = @plural.plural_categories(self.locale)
      let cat = @plural.cardinal_operands(
        self.locale,
        @plural.PluralOperands::from_int64(n),
      )
      for i = 0; i < cats.length(); i = i + 1 {
        if cats[i] == cat {
          return i
        }
      }
      0
    }
  }
}

///|
/// Look up a singular message by `msgid`, returning `msgid` when untranslated.
pub fn PoCatalog::gettext(self : PoCatalog, msgid : String) -> String {
  self.entries.get(msgid).unwrap_or(msgid)
}

///|
/// Look up a plural message for count `n` using the catalog's `Plural-Forms`
/// expression.
pub fn PoCatalog::ngettext(
  self : PoCatalog,
  msgid : String,
  msgid_plural : String,
  n : Int64,
) -> String {
  if self.plurals.get(msgid) is Some(forms) {
    let idx = self.plural_index(n)
    if idx >= 0 && idx < forms.length() && forms[idx] != "" {
      return forms[idx]
    }
    if !forms.is_empty() && forms[0] != "" {
      return forms[0]
    }
  }
  if n == 1L {
    msgid
  } else {
    msgid_plural
  }
}

///|
/// Look up a context-qualified message (`msgctxt` + `msgid`).
pub fn PoCatalog::pgettext(
  self : PoCatalog,
  ctx : String,
  msgid : String,
) -> String {
  self.entries.get("\{ctx}\u{0004}\{msgid}").unwrap_or(msgid)
}

///|
/// Look up a context-qualified plural message for count `n`.
pub fn PoCatalog::npgettext(
  self : PoCatalog,
  ctx : String,
  msgid : String,
  msgid_plural : String,
  n : Int64,
) -> String {
  self.ngettext("\{ctx}\u{0004}\{msgid}", msgid_plural, n)
}

///|
pub impl @spec.Catalog for PoCatalog with fn lookup(self, _locale, key) {
  self.entries.get(key)
}

///|
pub impl @spec.Catalog for PoCatalog with fn lookup_plural(
  self,
  locale,
  key,
  cat,
) {
  if self.plurals.get(key) is Some(forms) {
    let cats = @plural.plural_categories(locale)
    for i = 0; i < cats.length(); i = i + 1 {
      if cats[i] == cat && i < forms.length() && forms[i] != "" {
        return Some(forms[i])
      }
    }
  }
  None
}

///|
/// Parse GNU gettext `.po` catalog text into a `MapCatalog` for `locale`.
/// Supports `msgctxt`, `msgid`, `msgid_plural`, `msgstr`, indexed plural
/// `msgstr[N]` (mapped through `@plural.plural_categories(locale)`), multiline
/// quoted continuations, and `\n`/`\t`/`\"` escapes. Context-qualified keys
/// are stored as `"<msgctxt>\u{0004}<msgid>"`.
pub fn parse_po(locale : @spec.Locale, po_src : String) -> @spec.MapCatalog {
  let po = PoCatalog::parse(locale, po_src[:], include_fuzzy=true)
  let cat = @spec.MapCatalog::new()
  let cats = @plural.plural_categories(locale)
  for k, v in po.entries {
    cat.insert(locale, k, v)
  }
  for k, forms in po.plurals {
    for idx = 0; idx < forms.length(); idx = idx + 1 {
      let val = forms[idx]
      if val != "" {
        let pcat : @spec.PluralCategory = if idx < cats.length() {
          cats[idx]
        } else {
          Other
        }
        cat.insert_plural(locale, k, pcat, val)
      }
    }
  }
  cat
}

///|
/// Look up a context-qualified message (`msgctxt` + `msgid`) in any `Catalog`,
/// returning `msgid` when absent.
pub fn pgettext(
  catalog : &@spec.Catalog,
  locale : @spec.Locale,
  ctx : String,
  msgid : String,
) -> String {
  catalog.lookup_context(locale, ctx, msgid).unwrap_or(msgid)
}

///|
/// Look up a context-qualified plural message in any `Catalog` for count `n`,
/// falling back to `msgid` / `msgid_plural`.
pub fn npgettext(
  catalog : &@spec.Catalog,
  locale : @spec.Locale,
  ctx : String,
  msgid : String,
  msgid_plural : String,
  n : Int32,
) -> String {
  let key = "\{ctx}\u{0004}\{msgid}"
  match catalog.lookup_plural(locale, key, @plural.cardinal(locale, n)) {
    Some(v) => v
    None => if n == 1 { msgid } else { msgid_plural }
  }
}

///|
/// Look up a message inside a named domain of a `@spec.Bundle` (`gettext`
/// `dgettext` semantics), returning `msgid` when absent.
pub fn dgettext(
  bundle : @spec.Bundle,
  domain : String,
  locale : @spec.Locale,
  msgid : String,
) -> String {
  bundle.lookup_domain(domain, locale, msgid).unwrap_or(msgid)
}
