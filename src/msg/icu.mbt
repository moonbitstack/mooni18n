///|
fn normalize_icu_var_name(raw : String) -> String {
  let t = raw.trim().to_owned()
  if t.has_prefix("$") {
    let rest = t[1:].trim().to_owned()
    if rest.length() >= 2 && rest.has_prefix("\"") && rest.has_suffix("\"") {
      rest[1:rest.length() - 1].to_owned()
    } else {
      rest
    }
  } else {
    t
  }
}

///|
fn parse_icu_skeleton(
  kind : String,
  style_raw : String,
) -> (String, Array[(String, String)]) {
  let style = style_raw.trim().to_owned()
  if kind == "number" {
    let opts : Array[(String, String)] = []
    if style == "percent" {
      opts.push(("style", "percent"))
    } else if style == "currency" {
      opts.push(("style", "currency"))
    } else if style == "integer" {
      opts.push(("minimumFractionDigits", "0"))
      opts.push(("maximumFractionDigits", "0"))
    } else if style.has_prefix("::") {
      for tok_v in style[2:].split(" ") {
        let tok = tok_v.trim().to_owned()
        if tok == "" {
          continue
        }
        if tok.has_prefix("currency/") {
          opts.push(("style", "currency"))
          opts.push(("currency", tok[9:].to_owned()))
        } else if tok == "percent" {
          opts.push(("style", "percent"))
        } else if tok == "compact-short" || tok == "compact-long" {
          opts.push(("notation", tok))
        } else if tok == "accounting" {
          opts.push(("currencySign", "accounting"))
        }
      }
    }
    return ("number", opts)
  }
  let opts : Array[(String, String)] = []
  if style != "" {
    opts.push(("style", style))
  }
  (kind, opts)
}

///|
fn parse_icu_branches_ast(
  body : String,
  in_plural : Bool,
) -> (Int32, Array[(String, Array[MsgNode])]) raise @spec.Refused {
  let branches : Array[(String, Array[MsgNode])] = []
  let chars = body.to_array()
  let mut bi = 0
  let mut offset : Int32 = 0
  while bi < chars.length() {
    while bi < chars.length() &&
          (
            chars[bi] == ' ' ||
            chars[bi] == '\n' ||
            chars[bi] == '\r' ||
            chars[bi] == '\t'
          ) {
      bi = bi + 1
    }
    if bi >= chars.length() {
      break
    }
    let kstart = bi
    while bi < chars.length() &&
          chars[bi] != '{' &&
          chars[bi] != ' ' &&
          chars[bi] != '\n' &&
          chars[bi] != '\r' &&
          chars[bi] != '\t' {
      bi = bi + 1
    }
    let key = String::from_array(chars[kstart:bi]).trim().to_owned()
    if in_plural && key.has_prefix("offset:") {
      match parse_int_ascii(key[7:].to_owned()) {
        Some(o) => {
          offset = o
          continue
        }
        None => raise @spec.Refused::ParseError("invalid ICU offset: \{key}")
      }
    }
    while bi < chars.length() &&
          (
            chars[bi] == ' ' ||
            chars[bi] == '\n' ||
            chars[bi] == '\r' ||
            chars[bi] == '\t'
          ) {
      bi = bi + 1
    }
    if bi >= chars.length() || chars[bi] != '{' {
      raise @spec.Refused::ParseError(
        "expected '{' after ICU branch key \{key}",
      )
    }
    let end_idx = find_matching_brace_quoted(chars, bi)
    if end_idx < 0 {
      raise @spec.Refused::ParseError("unclosed ICU branch '\{key}'")
    }
    let sub_src = String::from_array(chars[bi + 1:end_idx])
    let sub_nodes = parse_icu_nodes(sub_src, in_plural)
    branches.push((key, sub_nodes))
    bi = end_idx + 1
  }
  (offset, branches)
}

///|
fn find_matching_brace_quoted(chars : Array[Char], open : Int32) -> Int32 {
  let mut depth : Int32 = 0
  let mut i = open
  let mut quoted = false
  while i < chars.length() {
    let ch = chars[i]
    if quoted {
      if ch == '\'' {
        if i + 1 < chars.length() && chars[i + 1] == '\'' {
          i = i + 2
          continue
        } else {
          quoted = false
          i = i + 1
          continue
        }
      }
      i = i + 1
      continue
    }
    if ch == '\'' && i + 1 < chars.length() {
      let nx = chars[i + 1]
      if nx == '\'' {
        i = i + 2
        continue
      } else if nx == '{' || nx == '}' || nx == '#' {
        quoted = true
        i = i + 2
        continue
      }
    }
    if ch == '{' {
      depth = depth + 1
    } else if ch == '}' {
      depth = depth - 1
      if depth == 0 {
        return i
      }
    }
    i = i + 1
  }
  -1
}

///|
fn parse_icu_nodes(
  pattern : String,
  in_plural : Bool,
) -> Array[MsgNode] raise @spec.Refused {
  let nodes : Array[MsgNode] = []
  let buf = StringBuilder()
  let chars = pattern.to_array()
  let mut i = 0
  fn flush_lit() -> Unit {
    let s = buf.to_string()
    if s != "" {
      nodes.push(Lit(s))
      buf.reset()
    }
  }
  while i < chars.length() {
    let ch = chars[i]
    if ch == '\'' {
      if i + 1 < chars.length() {
        let nx = chars[i + 1]
        if nx == '\'' {
          buf.write_char('\'')
          i = i + 2
          continue
        } else if nx == '{' || nx == '}' || (in_plural && nx == '#') {
          i = i + 1
          while i < chars.length() {
            if chars[i] == '\'' {
              if i + 1 < chars.length() && chars[i + 1] == '\'' {
                buf.write_char('\'')
                i = i + 2
              } else {
                i = i + 1
                break
              }
            } else {
              buf.write_char(chars[i])
              i = i + 1
            }
          }
          continue
        }
      }
      buf.write_char('\'')
      i = i + 1
    } else if in_plural && ch == '#' {
      flush_lit()
      nodes.push(Pound)
      i = i + 1
    } else if ch == '{' {
      let end_idx = find_matching_brace_quoted(chars, i)
      if end_idx < 0 {
        raise @spec.Refused::ParseError("unclosed '{' in ICU pattern")
      }
      flush_lit()
      let raw = String::from_array(chars[i:end_idx + 1])
      let inner = String::from_array(chars[i + 1:end_idx])
      match inner.find(",") {
        None => {
          let name = normalize_icu_var_name(inner)
          nodes.push(Var(name, raw))
        }
        Some(c1) => {
          let var_name = normalize_icu_var_name(inner[:c1].to_owned())
          let after1 = inner[c1 + 1:].to_owned()
          match after1.find(",") {
            None => {
              let kind = after1.trim().to_owned()
              let (fname, opts) = parse_icu_skeleton(kind, "")
              nodes.push(Format(var_name, fname, opts, raw))
            }
            Some(c2) => {
              let kind = after1[:c2].trim().to_owned()
              let body = after1[c2 + 1:].to_owned()
              if kind == "select" {
                let (_off, branches) = parse_icu_branches_ast(body, false)
                nodes.push(Select(var_name, branches, raw))
              } else if kind == "plural" || kind == "selectordinal" {
                let (off, branches) = parse_icu_branches_ast(body, true)
                nodes.push(
                  Plural(var_name, kind == "selectordinal", off, branches, raw),
                )
              } else {
                let (fname, opts) = parse_icu_skeleton(kind, body)
                nodes.push(Format(var_name, fname, opts, raw))
              }
            }
          }
        }
      }
      i = end_idx + 1
    } else if ch == '}' {
      raise @spec.Refused::ParseError("unmatched '}' in ICU pattern")
    } else {
      buf.write_char(ch)
      i = i + 1
    }
  }
  flush_lit()
  nodes
}

///|
/// Compile an ICU MessageFormat 1.0 pattern once into a reusable
/// `CompiledMessage`. Supports `{var}`, `select`, `plural`, `selectordinal`,
/// `offset:N`, `=N` exact branches, `#`, `''` apostrophe escaping, and inline
/// `{val, number, percent|currency|::skeleton}` formatters.
pub fn CompiledMessage::compile_icu(
  pattern : StringView,
) -> CompiledMessage raise @spec.Refused {
  let nodes = parse_icu_nodes(pattern.to_owned(), false)
  { kind: Icu(nodes), }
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
  let val_args : Map[String, @spec.MsgValue] = Map([])
  for k, v in args {
    val_args[k] = Str(v)
  }
  let compiled_opt : CompiledMessage? = Some(
    CompiledMessage::compile_icu(pattern[:]),
  ) catch {
    _ => None
  }
  match compiled_opt {
    Some(cm) =>
      match cm.kind {
        Icu(nodes) => {
          let parts : Array[@spec.MsgPart] = []
          eval_icu_nodes(
            nodes,
            locale,
            val_args,
            count,
            None,
            None,
            32,
            0,
            parts,
          )
          @spec.MsgPart::render_plain(parts[:], bidi_isolate=false)
        }
        Mf2(_) => pattern
      }
    None => {
      let mut out = pattern
      for k, v in args {
        out = replace_all(out, "{\{k}}", v)
        out = replace_all(out, "{ $\"\{k}\" }", v)
        out = replace_all(out, "{ $\{k} }", v)
        out = replace_all(out, "{$\{k}}", v)
      }
      out
    }
  }
}

///|
/// Format an ICU MessageFormat 1.0 pattern with strongly typed `MsgValue`
/// arguments, optional custom `FormatterRegistry`, and optional UAX #9 BiDi
/// isolation.
pub fn format_icu_values(
  locale : @spec.Locale,
  pattern : StringView,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
  bidi_isolate~ : Bool = false,
) -> String raise @spec.Refused {
  let cm = CompiledMessage::compile_icu(pattern)
  cm.format(locale, args, registry?, bidi_isolate~)
}

///|
/// Format an ICU MessageFormat 1.0 pattern into structured `MsgPart` segments.
pub fn format_icu_parts(
  locale : @spec.Locale,
  pattern : StringView,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
) -> Array[@spec.MsgPart] raise @spec.Refused {
  let cm = CompiledMessage::compile_icu(pattern)
  cm.format_parts(locale, args, registry?)
}
