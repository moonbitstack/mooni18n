///|
fn replace_all(s : String, pat : String, with_ : String) -> String {
  if pat == "" {
    return s
  }
  let sb = StringBuilder()
  let mut rest = s[:]
  while rest.find(pat) is Some(idx) {
    sb.write_view(rest[:idx])
    sb.write_string(with_)
    rest = rest[idx + pat.length():]
  }
  sb.write_view(rest)
  sb.to_string()
}

///|
fn parse_int_ascii(s : String) -> Int32? {
  let t = s.trim().to_owned()
  if t == "" {
    return None
  }
  let chars = t.to_array()
  let mut i = 0
  let mut neg = false
  if chars[0] == '-' {
    neg = true
    i = 1
  } else if chars[0] == '+' {
    i = 1
  }
  if i >= chars.length() {
    return None
  }
  let mut acc : Int32 = 0
  while i < chars.length() {
    let c = chars[i]
    if c < '0' || c > '9' {
      return None
    }
    acc = acc * 10 + (c.to_int() - '0'.to_int())
    i = i + 1
  }
  Some(if neg { -acc } else { acc })
}

///|
fn parse_icu_branches(body : String) -> Array[(String, String)] {
  let branches : Array[(String, String)] = []
  let bchars = body.to_array()
  let mut bi = 0
  while bi < bchars.length() {
    while bi < bchars.length() &&
          (bchars[bi] == ' ' || bchars[bi] == '\n' || bchars[bi] == '\t') {
      bi = bi + 1
    }
    let kstart = bi
    while bi < bchars.length() &&
          bchars[bi] != '{' &&
          bchars[bi] != ' ' &&
          bchars[bi] != '\n' &&
          bchars[bi] != '\t' {
      bi = bi + 1
    }
    let key = String::from_array(bchars[kstart:bi]).trim().to_owned()
    while bi < bchars.length() && bchars[bi] != '{' {
      bi = bi + 1
    }
    if bi < bchars.length() && bchars[bi] == '{' {
      bi = bi + 1
      let vstart = bi
      let mut bd = 1
      while bi < bchars.length() && bd > 0 {
        if bchars[bi] == '{' {
          bd = bd + 1
        } else if bchars[bi] == '}' {
          bd = bd - 1
          if bd == 0 {
            break
          }
        }
        bi = bi + 1
      }
      let val = String::from_array(bchars[vstart:bi])
      branches.push((key, val))
      bi = bi + 1
    } else {
      bi = bi + 1
    }
  }
  branches
}

///|
fn find_matching_brace(chars : Array[Char], open : Int32) -> Int32 {
  let mut depth : Int32 = 0
  for i = open; i < chars.length(); i = i + 1 {
    if chars[i] == '{' {
      depth = depth + 1
    } else if chars[i] == '}' {
      depth = depth - 1
      if depth == 0 {
        return i
      }
    }
  }
  -1
}

///|
fn resolve_icu_once(
  locale : @spec.Locale,
  text : String,
  args : Map[String, String],
  count : Int32?,
) -> (String, Bool) {
  let chars = text.to_array()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' {
      let end_idx = find_matching_brace(chars, i)
      if end_idx > i {
        let inner = String::from_array(chars[i + 1:end_idx])
        match inner.find(",") {
          Some(c1) => {
            let var_name = inner[:c1].trim().to_owned()
            let after1 = inner[c1 + 1:].to_owned()
            match after1.find(",") {
              Some(c2) => {
                let kind = after1[:c2].trim().to_owned()
                let body = after1[c2 + 1:].to_owned()
                if kind == "select" {
                  let branches = parse_icu_branches(body)
                  let sel = args.get(var_name).unwrap_or("")
                  let mut chosen = ""
                  let mut found = false
                  for br in branches {
                    if br.0 == sel {
                      chosen = br.1
                      found = true
                      break
                    }
                  }
                  if !found {
                    for br in branches {
                      if br.0 == "other" {
                        chosen = br.1
                        break
                      }
                    }
                  }
                  let before = text[:i].to_owned()
                  let after = text[end_idx + 1:].to_owned()
                  return (before + chosen + after, true)
                } else if kind == "plural" || kind == "selectordinal" {
                  let n_opt : Int32? = match count {
                    Some(c) => Some(c)
                    None =>
                      match args.get(var_name) {
                        Some(v) => parse_int_ascii(v)
                        None => None
                      }
                  }
                  match n_opt {
                    Some(n) => {
                      let branches = parse_icu_branches(body)
                      let exact_key = "=" + n.to_string()
                      let cat = if kind == "selectordinal" {
                        @plural.ordinal(locale, n).as_str()
                      } else {
                        @plural.cardinal(locale, n).as_str()
                      }
                      let mut chosen = ""
                      let mut found = false
                      for br in branches {
                        if br.0 == exact_key {
                          chosen = br.1
                          found = true
                          break
                        }
                      }
                      if !found {
                        for br in branches {
                          if br.0 == cat {
                            chosen = br.1
                            found = true
                            break
                          }
                        }
                      }
                      if !found {
                        for br in branches {
                          if br.0 == "other" {
                            chosen = br.1
                            break
                          }
                        }
                      }
                      chosen = replace_all(chosen, "#", n.to_string())
                      let before = text[:i].to_owned()
                      let after = text[end_idx + 1:].to_owned()
                      return (before + chosen + after, true)
                    }
                    None => ()
                  }
                }
              }
              None => ()
            }
          }
          None => ()
        }
      }
    }
    i = i + 1
  }
  (text, false)
}

///|
/// Format an ICU MessageFormat pattern with `{var}` placeholders and one or
/// more `{var, plural, ...}`, `{var, selectordinal, ...}`, or
/// `{var, select, ...}` blocks (including exact `=N` branches). Argument
/// spellings `{name}`, `{ $name }`, `{ $"name" }`, and `{$name}` are all
/// replaced; inside the chosen plural/ordinal branch `#` becomes the count,
/// and `other` is used when the category has no branch of its own.
pub fn format_icu(
  locale : @spec.Locale,
  pattern : String,
  args : Map[String, String],
  count? : Int32,
) -> String {
  let mut out = pattern
  let mut guard_steps = 0
  while guard_steps < 32 {
    let (next, changed) = resolve_icu_once(locale, out, args, count)
    out = next
    if !changed {
      break
    }
    guard_steps = guard_steps + 1
  }
  for k, v in args {
    out = replace_all(out, "{\{k}}", v)
    out = replace_all(out, "{ $\"\{k}\" }", v)
    out = replace_all(out, "{ $\{k} }", v)
    out = replace_all(out, "{$\{k}}", v)
  }
  out
}

///|
fn unquote_po(s : String) -> String {
  let t = s.trim().to_owned()
  if t.length() >= 2 && t.has_prefix("\"") && t.has_suffix("\"") {
    let inner = t[1:t.length() - 1].to_owned()
    replace_all(
      replace_all(replace_all(inner, "\\n", "\n"), "\\t", "\t"),
      "\\\"",
      "\"",
    )
  } else {
    t
  }
}

///|
/// Parse GNU gettext `.po` catalog text into a `MapCatalog` for `locale`.
/// Supports `msgctxt`, `msgid`, `msgid_plural`, `msgstr`, indexed plural
/// `msgstr[N]` (mapped through `@plural.plural_categories(locale)`), multiline
/// quoted continuations, and `\n`/`\t`/`\"` escapes. Context-qualified keys
/// are stored as `"<msgctxt>\u{0004}<msgid>"`.
pub fn parse_po(locale : @spec.Locale, po_src : String) -> @spec.MapCatalog {
  let cat = @spec.MapCatalog::new()
  let cats = @plural.plural_categories(locale)
  let mut cur_ctx = ""
  let mut has_ctx = false
  let mut cur_id = ""
  let mut cur_str = ""
  let mut cur_plurals : Array[(Int32, String)] = []
  let mut mode = ""
  let mut cur_pidx : Int32 = -1
  fn flush() -> Unit {
    if cur_id != "" {
      let key = if has_ctx { cur_ctx + "\u{0004}" + cur_id } else { cur_id }
      if cur_str != "" {
        cat.insert(locale, key, cur_str)
      }
      if !cur_plurals.is_empty() {
        for pair in cur_plurals {
          let (idx, val) = pair
          if val != "" {
            if idx == 0 && cur_str == "" {
              cat.insert(locale, key, val)
            }
            let pcat : @spec.PluralCategory = if idx >= 0 && idx < cats.length() {
              cats[idx]
            } else {
              Other
            }
            cat.insert_plural(locale, key, pcat, val)
          }
        }
      }
    }
    cur_ctx = ""
    has_ctx = false
    cur_id = ""
    cur_str = ""
    cur_plurals = []
    mode = ""
    cur_pidx = -1
  }
  for raw_line in po_src.split("\n") {
    let line = raw_line.trim().to_owned()
    if line == "" || line.has_prefix("#") {
      flush()
      continue
    }
    if line.has_prefix("msgctxt ") {
      flush()
      mode = "ctx"
      has_ctx = true
      cur_ctx = unquote_po(line[8:].to_owned())
    } else if line.has_prefix("msgid ") {
      if cur_id != "" || cur_str != "" || !cur_plurals.is_empty() {
        flush()
      }
      mode = "id"
      cur_id = unquote_po(line[6:].to_owned())
    } else if line.has_prefix("msgid_plural ") {
      mode = "plural_id"
    } else if line.has_prefix("msgstr[") {
      match line.find("]") {
        Some(rb) => {
          let idx_str = line[7:rb].to_owned()
          let idx = parse_int_ascii(idx_str).unwrap_or(0)
          let rest = line[rb + 1:].trim().to_owned()
          mode = "pstr"
          cur_pidx = idx
          cur_plurals.push((idx, unquote_po(rest)))
        }
        None => ()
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
  cat
}

///|
/// Parse Project Fluent `.ftl` entries into a `MapCatalog` for `locale`.
/// Supports messages (`id = value`), terms (`-term = value`), attributes
/// (`.attr = value`, stored under `"id.attr"`), and indented multiline
/// continuations (including `{ $var -> ... }` selector blocks).
pub fn parse_ftl(locale : @spec.Locale, ftl_src : String) -> @spec.MapCatalog {
  let cat = @spec.MapCatalog::new()
  let mut cur_msg = ""
  let mut cur_key = ""
  let mut cur_lines : Array[String] = []
  fn flush_ftl() -> Unit {
    if cur_key != "" {
      let joined = cur_lines.join("\n").trim().to_owned()
      if joined != "" {
        cat.insert(locale, cur_key, joined)
      }
    }
    cur_key = ""
    cur_lines = []
  }
  for raw_line_view in ftl_src.split("\n") {
    let raw_line = raw_line_view.to_owned()
    let trimmed = raw_line.trim().to_owned()
    if trimmed == "" {
      flush_ftl()
      cur_msg = ""
      continue
    }
    if trimmed.has_prefix("#") {
      continue
    }
    let indented = raw_line.has_prefix(" ") || raw_line.has_prefix("\t")
    if indented && cur_msg != "" && trimmed.has_prefix(".") {
      match trimmed.find("=") {
        Some(idx) => {
          flush_ftl()
          let attr_name = trimmed[1:idx].trim().to_owned()
          let val = trimmed[idx + 1:].trim().to_owned()
          if attr_name != "" {
            cur_key = cur_msg + "." + attr_name
            if val != "" {
              cur_lines.push(val)
            }
          }
          continue
        }
        None => ()
      }
    }
    if indented && cur_key != "" {
      cur_lines.push(trimmed)
      continue
    }
    match trimmed.find("=") {
      Some(idx) => {
        flush_ftl()
        let key = trimmed[:idx].trim().to_owned()
        let val = trimmed[idx + 1:].trim().to_owned()
        if key != "" {
          cur_msg = key
          cur_key = key
          if val != "" {
            cur_lines.push(val)
          }
        }
      }
      None => ()
    }
  }
  flush_ftl()
  cat
}

///|
fn eval_ftl_selector(
  locale : @spec.Locale,
  body : String,
  args : Map[String, String],
  count : Int32?,
) -> String {
  match body.find("->") {
    None => body
    Some(arrow) => {
      let sel_raw = body[:arrow].trim().to_owned()
      let sel_name = if sel_raw.has_prefix("$") {
        sel_raw[1:].trim().to_owned()
      } else {
        sel_raw
      }
      let variants_src = body[arrow + 2:].to_owned()
      let variants : Array[(String, String, Bool)] = []
      let mut cur_k = ""
      let mut cur_def = false
      let mut cur_v : Array[String] = []
      fn push_var() -> Unit {
        if cur_k != "" {
          variants.push((cur_k, cur_v.join(" ").trim().to_owned(), cur_def))
        }
        cur_k = ""
        cur_def = false
        cur_v = []
      }
      for rv in variants_src.split("\n") {
        let ln = rv.trim().to_owned()
        if ln == "" {
          continue
        }
        let is_def = ln.has_prefix("*[")
        let rest_opt : String? = if is_def {
          Some(ln[2:].to_owned())
        } else if ln.has_prefix("[") {
          Some(ln[1:].to_owned())
        } else {
          None
        }
        match rest_opt {
          Some(rest) =>
            match rest.find("]") {
              Some(rb) => {
                push_var()
                cur_k = rest[:rb].trim().to_owned()
                cur_def = is_def
                let tail = rest[rb + 1:].trim().to_owned()
                if tail != "" {
                  cur_v.push(tail)
                }
              }
              None => cur_v.push(ln)
            }
          None => cur_v.push(ln)
        }
      }
      push_var()
      let raw_val = args.get(sel_name)
      let num_opt : Int32? = match count {
        Some(n) => Some(n)
        None =>
          match raw_val {
            Some(s) => parse_int_ascii(s)
            None => None
          }
      }
      // 1. Exact string / numeric key match
      match raw_val {
        Some(s) =>
          for v in variants {
            if v.0 == s {
              return v.1
            }
          }
        None => ()
      }
      match num_opt {
        Some(n) => {
          let n_str = n.to_string()
          for v in variants {
            if v.0 == n_str {
              return v.1
            }
          }
          let cat = @plural.cardinal(locale, n).as_str()
          for v in variants {
            if v.0 == cat {
              return v.1
            }
          }
        }
        None => ()
      }
      // 3. Default *[key] variant
      for v in variants {
        if v.2 {
          return v.1
        }
      }
      if !variants.is_empty() {
        variants[variants.length() - 1].1
      } else {
        ""
      }
    }
  }
}

///|
/// Format a Project Fluent message looked up from `catalog` by `key`, expanding
/// `{ -term }` term references, `{ $var -> [cat] ... *[other] ... }` select
/// expressions, and `{ $var }` placeables.
pub fn format_ftl(
  locale : @spec.Locale,
  catalog : &@spec.Catalog,
  key : String,
  args : Map[String, String],
  count? : Int32,
) -> String {
  let mut out = match catalog.lookup(locale, key) {
    Some(pat) => pat
    None => return key
  }
  let effective_args = args.copy()
  match count {
    Some(n) =>
      if !effective_args.contains("count") {
        effective_args["count"] = n.to_string()
      }
    None => ()
  }
  // Expand selector blocks `{ ... -> ... }` and term references `{ -term }`
  let mut steps = 0
  while steps < 32 {
    let chars = out.to_array()
    let mut changed = false
    let mut i = 0
    while i < chars.length() {
      if chars[i] == '{' {
        let end_idx = find_matching_brace(chars, i)
        if end_idx > i {
          let inner = String::from_array(chars[i + 1:end_idx]).trim().to_owned()
          if inner.contains("->") {
            let chosen = eval_ftl_selector(locale, inner, effective_args, count)
            out = out[:i].to_owned() + chosen + out[end_idx + 1:].to_owned()
            changed = true
            break
          } else if inner.has_prefix("-") {
            match catalog.lookup(locale, inner) {
              Some(term_val) => {
                out = out[:i].to_owned() +
                  term_val +
                  out[end_idx + 1:].to_owned()
                changed = true
                break
              }
              None => ()
            }
          }
        }
      }
      i = i + 1
    }
    if !changed {
      break
    }
    steps = steps + 1
  }
  for k, v in effective_args {
    out = replace_all(out, "{ $\{k} }", v)
    out = replace_all(out, "{$\{k}}", v)
    out = replace_all(out, "{\{k}}", v)
  }
  out
}
