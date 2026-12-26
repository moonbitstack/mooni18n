///|
fn resolve_ftl_atom(
  raw : String,
  args : Map[String, @spec.MsgValue],
) -> @spec.MsgValue {
  if raw.length() >= 2 && raw.has_prefix("\"") && raw.has_suffix("\"") {
    return Str(raw[1:raw.length() - 1].to_owned())
  }
  if raw.has_prefix("$") {
    let name = raw[1:].trim().to_owned()
    return args.get(name).unwrap_or(Str("{ $\{name} }"))
  }
  match parse_int_ascii(raw) {
    Some(n) => Int(n.to_int64())
    None => Str(raw)
  }
}

///|
fn parse_ftl_call_args(
  raw : String,
  args : Map[String, @spec.MsgValue],
) -> (Array[@spec.MsgValue], Map[String, @spec.MsgValue]) {
  let pos : Array[@spec.MsgValue] = []
  let named : Map[String, @spec.MsgValue] = Map([])
  for part_v in raw.split(",") {
    let item = part_v.trim().to_owned()
    if item == "" {
      continue
    }
    match item.find(":") {
      Some(colon) => {
        let k = item[:colon].trim().to_owned()
        let vraw = item[colon + 1:].trim().to_owned()
        named[k] = resolve_ftl_atom(vraw, args)
      }
      None => pos.push(resolve_ftl_atom(item, args))
    }
  }
  (pos, named)
}

///|
fn maybe_isolate(
  locale : @spec.Locale,
  text : String,
  isolate_mode : Int32,
) -> String {
  if isolate_mode == 2 {
    bidi_isolate_str(text[:])
  } else if isolate_mode == 1 && has_opposite_bidi(locale, text[:]) {
    bidi_isolate_str(text[:])
  } else {
    text
  }
}

///|
fn eval_ftl_selector(
  locale : @spec.Locale,
  body : String,
  args : Map[String, @spec.MsgValue],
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
      for rv in body[arrow + 2:].split("\n") {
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
      let val_opt = args.get(sel_name)
      let raw_str = val_opt.map(fn(v) { v.to_plain_string(locale) })
      let op_opt : @plural.PluralOperands? = match count {
        Some(n) => Some(@plural.PluralOperands::from_int(n))
        None =>
          match val_opt {
            Some(v) =>
              match v.as_decimal_str() {
                Some(ds) =>
                  Some(@plural.PluralOperands::parse(ds[:])) catch {
                    _ => None
                  }
                None => None
              }
            None => None
          }
      }
      if raw_str is Some(s) {
        for v in variants {
          if v.0 == s {
            return v.1
          }
        }
      }
      if op_opt is Some(op) {
        if op.v == 0 {
          let n_str = op.i.to_string()
          for v in variants {
            if v.0 == n_str {
              return v.1
            }
          }
        }
        let cat = @plural.cardinal_operands(locale, op).as_str()
        for v in variants {
          if v.0 == cat {
            return v.1
          }
        }
      }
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
