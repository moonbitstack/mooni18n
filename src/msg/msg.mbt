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
/// Format an ICU MessageFormat-style pattern with `{var}` placeholders and a
/// `{var, plural, ...}` block. Argument spellings `{name}`, `{ $name }`,
/// `{ $"name" }`, and `{$name}` are all replaced; inside the chosen plural
/// branch `#` becomes the count, and `other` is used when the category has no
/// branch of its own. When `count` is omitted, plural blocks are left as is.
pub fn format_icu(
  locale : @spec.Locale,
  pattern : String,
  args : Map[String, String],
  count? : Int32,
) -> String {
  let mut out = pattern
  match count {
    Some(n) => {
      let cat = @plural.cardinal(locale, n).as_str()
      let marker = ", plural, "
      match out.find(marker) {
        Some(m_idx) => {
          let open = out[:m_idx].rev_find("{").unwrap_or(-1)
          if open >= 0 {
            let mut depth : Int32 = 0
            let mut end_idx : Int32 = -1
            let chars = out.to_array()
            for i = open; i < chars.length(); i = i + 1 {
              if chars[i] == '{' {
                depth = depth + 1
              } else if chars[i] == '}' {
                depth = depth - 1
                if depth == 0 {
                  end_idx = i
                  break
                }
              }
            }
            if end_idx > m_idx {
              let body = out[m_idx + marker.length():end_idx].to_owned()
              let mut chosen = ""
              let branches : Array[(String, String)] = []
              let bchars = body.to_array()
              let mut bi = 0
              while bi < bchars.length() {
                while bi < bchars.length() && bchars[bi] == ' ' {
                  bi = bi + 1
                }
                let kstart = bi
                while bi < bchars.length() &&
                      bchars[bi] != '{' &&
                      bchars[bi] != ' ' {
                  bi = bi + 1
                }
                let key = String::from_array(bchars[kstart:bi])
                  .trim()
                  .to_owned()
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
              for br in branches {
                if br.0 == cat {
                  chosen = br.1
                  break
                }
              }
              if chosen == "" {
                for br in branches {
                  if br.0 == "other" {
                    chosen = br.1
                    break
                  }
                }
              }
              chosen = replace_all(chosen, "#", n.to_string())
              let before = out[:open].to_owned()
              let after = out[end_idx + 1:].to_owned()
              out = before + chosen + after
            }
          }
        }
        None => ()
      }
    }
    None => ()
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
    replace_all(replace_all(inner, "\\n", "\n"), "\\\"", "\"")
  } else {
    t
  }
}

///|
/// Parse GNU gettext `.po` catalog text into a `MapCatalog` for `locale`.
/// Comments and blank lines separate entries; `msgid` and `msgstr` may span
/// several quoted continuation lines, and `\n` and `\"` escapes are decoded.
pub fn parse_po(locale : @spec.Locale, po_src : String) -> @spec.MapCatalog {
  let cat = @spec.MapCatalog::new()
  let mut cur_id = ""
  let mut cur_str = ""
  let mut mode = ""
  fn flush() -> Unit {
    if cur_id != "" && cur_str != "" {
      cat.insert(locale, cur_id, cur_str)
    }
    cur_id = ""
    cur_str = ""
    mode = ""
  }
  for raw_line in po_src.split("\n") {
    let line = raw_line.trim().to_owned()
    if line == "" || line.has_prefix("#") {
      flush()
      continue
    }
    if line.has_prefix("msgid ") {
      flush()
      mode = "id"
      cur_id = unquote_po(line[6:].to_owned())
    } else if line.has_prefix("msgstr ") {
      mode = "str"
      cur_str = unquote_po(line[7:].to_owned())
    } else if line.has_prefix("\"") {
      if mode == "id" {
        cur_id = cur_id + unquote_po(line)
      } else if mode == "str" {
        cur_str = cur_str + unquote_po(line)
      }
    }
  }
  flush()
  cat
}

///|
/// Parse Project Fluent `.ftl` `key = value` lines into a `MapCatalog` for
/// `locale`. Comments and lines without `=` are skipped, and surrounding
/// whitespace is trimmed from keys and values.
pub fn parse_ftl(locale : @spec.Locale, ftl_src : String) -> @spec.MapCatalog {
  let cat = @spec.MapCatalog::new()
  for raw_line in ftl_src.split("\n") {
    let line = raw_line.trim().to_owned()
    if line == "" || line.has_prefix("#") {
      continue
    }
    match line.find("=") {
      Some(idx) => {
        let key = line[:idx].trim().to_owned()
        let val = line[idx + 1:].trim().to_owned()
        if key != "" {
          cat.insert(locale, key, val)
        }
      }
      None => ()
    }
  }
  cat
}
