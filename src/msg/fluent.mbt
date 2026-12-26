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
      if trimmed.find("=") is Some(idx) {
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
    }
    if indented && cur_key != "" {
      cur_lines.push(trimmed)
      continue
    }
    if trimmed.find("=") is Some(idx) {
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
  }
  flush_ftl()
  cat
}

///|
fn eval_ftl_pattern(
  locale : @spec.Locale,
  catalog : &@spec.Catalog,
  pattern : String,
  args : Map[String, @spec.MsgValue],
  count : Int32?,
  registry : @spec.FormatterRegistry?,
  isolate_mode : Int32,
  max_depth : Int32,
  visiting : Array[String],
) -> String {
  if visiting.length() > max_depth {
    return pattern
  }
  let sb = StringBuilder()
  let chars = pattern.to_array()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' {
      let end_idx = find_matching_brace(chars, i)
      if end_idx > i {
        let inner = String::from_array(chars[i + 1:end_idx]).trim().to_owned()
        sb.write_string(
          eval_ftl_placeable(
            locale, catalog, inner, args, count, registry, isolate_mode, max_depth,
            visiting,
          ),
        )
        i = end_idx + 1
        continue
      }
    }
    sb.write_char(chars[i])
    i = i + 1
  }
  sb.to_string()
}

///|
fn eval_ftl_placeable(
  locale : @spec.Locale,
  catalog : &@spec.Catalog,
  inner : String,
  args : Map[String, @spec.MsgValue],
  count : Int32?,
  registry : @spec.FormatterRegistry?,
  isolate_mode : Int32,
  max_depth : Int32,
  visiting : Array[String],
) -> String {
  if inner.contains("->") {
    let chosen = eval_ftl_selector(locale, inner, args, count)
    return eval_ftl_pattern(
      locale, catalog, chosen, args, count, registry, isolate_mode, max_depth, visiting,
    )
  }
  if inner.has_prefix("-") {
    let (term_key, term_args) = match inner.find("(") {
      Some(lp) if inner.has_suffix(")") => {
        let name = inner[:lp].trim().to_owned()
        let (_pos, named) = parse_ftl_call_args(
          inner[lp + 1:inner.length() - 1].to_owned(),
          args,
        )
        (name, named)
      }
      _ => (inner, Map([]))
    }
    if visiting.contains(term_key) || visiting.length() >= max_depth {
      return "{ " + term_key + " }"
    }
    return match catalog.lookup(locale, term_key) {
      Some(term_pat) => {
        let next_vis = visiting.copy()
        next_vis.push(term_key)
        eval_ftl_pattern(
          locale,
          catalog,
          term_pat,
          term_args,
          None,
          registry,
          0,
          max_depth,
          next_vis,
        )
      }
      None => "{ " + inner + " }"
    }
  }
  if inner.has_prefix("$") {
    let vname = inner[1:].trim().to_owned()
    return match args.get(vname) {
      Some(v) => maybe_isolate(locale, v.to_plain_string(locale), isolate_mode)
      None => "{ $" + vname + " }"
    }
  }
  if inner.length() >= 2 && inner.has_prefix("\"") && inner.has_suffix("\"") {
    return inner[1:inner.length() - 1].to_owned()
  }
  if inner.find("(") is Some(lp) && inner.has_suffix(")") {
    let fname = @moonucd.lower(inner[:lp].trim())
    let (pos, named) = parse_ftl_call_args(
      inner[lp + 1:inner.length() - 1].to_owned(),
      args,
    )
    let first_val : @spec.MsgValue = if !pos.is_empty() {
      pos[0]
    } else {
      Str("")
    }
    let str_opts : Map[String, String] = Map([])
    for k, v in named {
      str_opts[k] = v.to_plain_string(locale)
    }
    let out = apply_format_fn(locale, fname, first_val, str_opts, registry)
    return maybe_isolate(locale, out, isolate_mode)
  }
  if !visiting.contains(inner) && visiting.length() < max_depth {
    if catalog.lookup(locale, inner) is Some(ref_pat) {
      let next_vis = visiting.copy()
      next_vis.push(inner)
      return eval_ftl_pattern(
        locale, catalog, ref_pat, args, count, registry, isolate_mode, max_depth,
        next_vis,
      )
    }
  }
  match args.get(inner) {
    Some(v) => maybe_isolate(locale, v.to_plain_string(locale), isolate_mode)
    None => "{" + inner + "}"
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
  let pat = match catalog.lookup(locale, key) {
    Some(p) => p
    None => return key
  }
  let val_args : Map[String, @spec.MsgValue] = Map([])
  for k, v in args {
    val_args[k] = Str(v)
  }
  if count is Some(n) && !val_args.contains("count") {
    val_args["count"] = Int(n.to_int64())
  }
  eval_ftl_pattern(locale, catalog, pat, val_args, count, None, 1, 16, [key])
}

///|
/// Format a Project Fluent message with strongly typed `MsgValue` arguments,
/// parameterized terms `-brand(case: "accusative")`, cycle protection, and
/// default UAX #9 `FSI`…`PDI` bidi isolation (`bidi_isolate=true`).
pub fn format_ftl_values(
  locale : @spec.Locale,
  catalog : &@spec.Catalog,
  key : String,
  args : Map[String, @spec.MsgValue],
  bidi_isolate~ : Bool = true,
  max_depth~ : Int32 = 16,
  registry? : @spec.FormatterRegistry,
) -> String {
  let pat = match catalog.lookup(locale, key) {
    Some(p) => p
    None => return key
  }
  eval_ftl_pattern(
    locale,
    catalog,
    pat,
    args,
    None,
    registry,
    if bidi_isolate {
      2
    } else {
      0
    },
    max_depth,
    [key],
  )
}

///|
/// Look up and format a Project Fluent attribute `key.attr` (e.g. button
/// `.label`, `.aria-label`, `.tooltip`) with default `FSI`…`PDI` bidi isolation.
pub fn format_ftl_attr(
  locale : @spec.Locale,
  catalog : &@spec.Catalog,
  key : String,
  attr : String,
  args : Map[String, @spec.MsgValue],
  bidi_isolate~ : Bool = true,
  max_depth~ : Int32 = 16,
  registry? : @spec.FormatterRegistry,
) -> String? {
  let pat = match catalog.lookup_attr(locale, key, attr) {
    Some(p) => p
    None => return None
  }
  Some(
    eval_ftl_pattern(
      locale,
      catalog,
      pat,
      args,
      None,
      registry,
      if bidi_isolate {
        2
      } else {
        0
      },
      max_depth,
      ["\{key}.\{attr}"],
    ),
  )
}
