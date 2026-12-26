///|
priv enum MsgNode {
  Lit(String)
  Var(String, String)
  Format(String, String, Array[(String, String)], String)
  Select(String, Array[(String, Array[MsgNode])], String)
  Plural(String, Bool, Int32, Array[(String, Array[MsgNode])], String)
  Pound
}

///|
/// Pre-compiled message intermediate representation shared across ICU
/// MessageFormat 1.0 and Unicode LDML 45+ ICU MessageFormat 2.0, supporting
/// repeated zero-reparse formatting into plain strings or rich `MsgPart` lists.
struct CompiledMessage {
  kind : CompiledKind
}

///|
priv enum CompiledKind {
  Icu(Array[MsgNode])
  Mf2(Mf2Message)
}

///|
fn find_branch(
  branches : Array[(String, Array[MsgNode])],
  key : String,
) -> Array[MsgNode]? {
  for br in branches {
    if br.0 == key {
      return Some(br.1)
    }
  }
  None
}

///|
fn resolve_plural_operands(
  args : Map[String, @spec.MsgValue],
  name : String,
  count_override : Int32?,
) -> (@plural.PluralOperands, String)? {
  match count_override {
    Some(c) => Some((@plural.PluralOperands::from_int(c), c.to_string()))
    None =>
      match args.get(name) {
        Some(v) =>
          match v.as_decimal_str() {
            Some(ds) =>
              Some((@plural.PluralOperands::parse(ds[:]), ds)) catch {
                _ => None
              }
            None => None
          }
        None => None
      }
  }
}

///|
fn eval_icu_nodes(
  nodes : Array[MsgNode],
  locale : @spec.Locale,
  args : Map[String, @spec.MsgValue],
  count_override : Int32?,
  pound_value : String?,
  registry : @spec.FormatterRegistry?,
  max_depth : Int32,
  depth : Int32,
  parts : Array[@spec.MsgPart],
) -> Unit {
  if depth > max_depth {
    return
  }
  for node in nodes {
    match node {
      Lit(s) => if s != "" { parts.push(Text(s)) }
      Pound =>
        parts.push(
          match pound_value {
            Some(p) => Isolated(p)
            None => Text("#")
          },
        )
      Var(name, raw) =>
        parts.push(
          match args.get(name) {
            Some(v) => Isolated(v.to_plain_string(locale))
            None => Text(raw)
          },
        )
      Format(name, func, opt_pairs, raw) =>
        match args.get(name) {
          Some(v) => {
            let opts : Map[String, String] = Map([])
            for pair in opt_pairs {
              opts[pair.0] = pair.1
            }
            parts.push(
              Isolated(apply_format_fn(locale, func, v, opts, registry)),
            )
          }
          None => parts.push(Text(raw))
        }
      Select(name, branches, _raw) => {
        let sel = args
          .get(name)
          .map(fn(v) { v.to_plain_string(locale) })
          .unwrap_or("")
        let chosen = match find_branch(branches, sel) {
          Some(b) => Some(b)
          None => find_branch(branches, "other")
        }
        if chosen is Some(sub) {
          eval_icu_nodes(
            sub,
            locale,
            args,
            count_override,
            pound_value,
            registry,
            max_depth,
            depth + 1,
            parts,
          )
        }
      }
      Plural(name, is_ord, offset, branches, raw) =>
        match resolve_plural_operands(args, name, count_override) {
          None => parts.push(Text(raw))
          Some((op, raw_num)) => {
            let adj_i = op.i - offset.to_int64()
            let adj_op = if offset != 0 && op.v == 0 {
              @plural.PluralOperands::from_int64(adj_i)
            } else {
              op
            }
            let cat = if is_ord {
              @plural.ordinal_operands(locale, adj_op).as_str()
            } else {
              @plural.cardinal_operands(locale, adj_op).as_str()
            }
            let exact = match find_branch(branches, "=" + raw_num) {
              Some(b) => Some(b)
              None =>
                if op.v == 0 {
                  find_branch(branches, "=" + op.i.to_string())
                } else {
                  None
                }
            }
            let chosen = match exact {
              Some(b) => Some(b)
              None =>
                match find_branch(branches, cat) {
                  Some(b) => Some(b)
                  None => find_branch(branches, "other")
                }
            }
            let p_str = if offset != 0 && op.v == 0 {
              adj_i.to_string()
            } else {
              raw_num
            }
            if chosen is Some(sub) {
              eval_icu_nodes(
                sub,
                locale,
                args,
                count_override,
                Some(p_str),
                registry,
                max_depth,
                depth + 1,
                parts,
              )
            }
          }
        }
    }
  }
}

///|
fn collect_icu_placeholders(
  nodes : Array[MsgNode],
  seen : Map[String, Bool],
  out : Array[String],
) -> Unit {
  for node in nodes {
    match node {
      Lit(_) | Pound => ()
      Var(name, _) | Format(name, _, _, _) =>
        if !seen.contains(name) {
          seen[name] = true
          out.push(name)
        }
      Select(name, branches, _) | Plural(name, _, _, branches, _) => {
        if !seen.contains(name) {
          seen[name] = true
          out.push(name)
        }
        for br in branches {
          collect_icu_placeholders(br.1, seen, out)
        }
      }
    }
  }
}

///|
/// Return the distinct placeholder variable names referenced by this message.
pub fn CompiledMessage::placeholders(self : CompiledMessage) -> Array[String] {
  match self.kind {
    Icu(nodes) => {
      let seen : Map[String, Bool] = Map([])
      let out : Array[String] = []
      collect_icu_placeholders(nodes, seen, out)
      out
    }
    Mf2(m) => m.placeholders()
  }
}

///|
/// Evaluate this pre-compiled message into structured `MsgPart` segments for
/// zero-XSS UI mounting.
pub fn CompiledMessage::format_parts(
  self : CompiledMessage,
  locale : @spec.Locale,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
  max_depth~ : Int32 = 32,
) -> Array[@spec.MsgPart] {
  match self.kind {
    Icu(nodes) => {
      let parts : Array[@spec.MsgPart] = []
      eval_icu_nodes(
        nodes,
        locale,
        args,
        None,
        None,
        registry,
        max_depth,
        0,
        parts,
      )
      parts
    }
    Mf2(m) => m.format_parts(locale, args, registry?)
  }
}

///|
/// Evaluate this pre-compiled message into a plain `String`, optionally
/// wrapping interpolated values in UAX #9 `FSI`…`PDI` bidi isolation markers.
pub fn CompiledMessage::format(
  self : CompiledMessage,
  locale : @spec.Locale,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
  bidi_isolate~ : Bool = false,
  max_depth~ : Int32 = 32,
) -> String {
  let parts = self.format_parts(locale, args, registry?, max_depth~)
  @spec.MsgPart::render_plain(parts[:], bidi_isolate~)
}
