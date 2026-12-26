///|
fn eval_mf2_operand(
  op : Mf2Operand,
  env : Map[String, (@spec.MsgValue, String?, Map[String, String])],
) -> @spec.MsgValue {
  match op {
    Lit(s) => Str(s)
    Var(v) =>
      match env.get(v) {
        Some(entry) => entry.0
        None => Str("{$\{v}}")
      }
  }
}

///|
fn eval_mf2_options(
  pairs : Array[(String, Mf2Operand)],
  locale : @spec.Locale,
  env : Map[String, (@spec.MsgValue, String?, Map[String, String])],
) -> Map[String, String] {
  let out : Map[String, String] = Map([])
  for p in pairs {
    out[p.0] = eval_mf2_operand(p.1, env).to_plain_string(locale)
  }
  out
}

///|
fn eval_mf2_expr(
  expr : Mf2Expr,
  locale : @spec.Locale,
  env : Map[String, (@spec.MsgValue, String?, Map[String, String])],
  registry : @spec.FormatterRegistry?,
) -> String {
  let opts = eval_mf2_options(expr.options, locale, env)
  let (val, inherited_fn, inherited_opts) = match expr.operand {
    Some(Var(v)) =>
      match env.get(v) {
        Some((mv, fn_opt, iopts)) => (mv, fn_opt, iopts)
        None => (@spec.MsgValue::Str("{$\{v}}"), None, Map([]))
      }
    Some(Lit(s)) => (Str(s), None, Map([]))
    None => (Str(""), None, Map([]))
  }
  let merged_opts = inherited_opts.copy()
  for k, v in opts {
    merged_opts[k] = v
  }
  let eff_fn = match expr.func {
    Some(f) => Some(f)
    None => inherited_fn
  }
  let rendered = match eff_fn {
    Some(f) => apply_format_fn(locale, f, val, merged_opts, registry)
    None => val.to_plain_string(locale)
  }
  match merged_opts.get("u:dir") {
    Some("ltr") => "\u{2066}" + rendered + "\u{2069}"
    Some("rtl") => "\u{2067}" + rendered + "\u{2069}"
    Some("auto") => "\u{2068}" + rendered + "\u{2069}"
    _ => rendered
  }
}

///|
fn match_mf2_key_rank(
  key : Mf2Key,
  val : @spec.MsgValue,
  func : String?,
  opts : Map[String, String],
  locale : @spec.Locale,
) -> Int32 {
  match key {
    Wildcard => 2
    Lit(k) => {
      if k == val.to_plain_string(locale) {
        return 0
      }
      if val.as_decimal_str() is Some(ds) {
        if k == ds {
          return 0
        }
        let is_num = func == Some("number") ||
          func == Some("integer") ||
          !(val is Str(_))
        if is_num {
          let op_opt : @plural.PluralOperands? = Some(
            @plural.PluralOperands::parse(ds[:]),
          ) catch {
            _ => None
          }
          if op_opt is Some(op) {
            if op.v == 0 && k == op.i.to_string() {
              return 0
            }
            let cat = if opts.get("select") == Some("ordinal") {
              @plural.ordinal_operands(locale, op).as_str()
            } else {
              @plural.cardinal_operands(locale, op).as_str()
            }
            if k == cat {
              return 1
            }
          }
        }
      }
      -1
    }
  }
}

///|
fn compare_rank_vecs(a : Array[Int32], b : Array[Int32]) -> Int32 {
  for i = 0; i < a.length() && i < b.length(); i = i + 1 {
    if a[i] != b[i] {
      return a[i].compare(b[i])
    }
  }
  0
}

///|
fn select_mf2_variant(
  selectors : Array[String],
  variants : Array[Mf2Variant],
  locale : @spec.Locale,
  env : Map[String, (@spec.MsgValue, String?, Map[String, String])],
) -> Array[Mf2Part] {
  let mut best_pat : Array[Mf2Part] = []
  let mut best_ranks : Array[Int32]? = None
  for vr in variants {
    let ranks : Array[Int32] = []
    let mut ok = true
    for j = 0; j < selectors.length(); j = j + 1 {
      let (sval, sfn, sopts) = env
        .get(selectors[j])
        .unwrap_or((@spec.MsgValue::Str(""), None, Map([])))
      let r = match_mf2_key_rank(vr.keys[j], sval, sfn, sopts, locale)
      if r < 0 {
        ok = false
        break
      }
      ranks.push(r)
    }
    if ok {
      let better = match best_ranks {
        None => true
        Some(br) => compare_rank_vecs(ranks, br) < 0
      }
      if better {
        best_ranks = Some(ranks)
        best_pat = vr.pattern
      }
    }
  }
  best_pat
}

///|
fn render_mf2_parts(
  chosen_pat : Array[Mf2Part],
  locale : @spec.Locale,
  env : Map[String, (@spec.MsgValue, String?, Map[String, String])],
  registry : @spec.FormatterRegistry?,
) -> Array[@spec.MsgPart] {
  let out : Array[@spec.MsgPart] = []
  for part in chosen_pat {
    match part {
      Text(s) => out.push(Text(s))
      Expr(e) => out.push(Isolated(eval_mf2_expr(e, locale, env, registry)))
      MarkupOpen(tag, raw_opts) => {
        let resolved = raw_opts.map(fn(o) {
          (o.0, eval_mf2_operand(o.1, env).to_plain_string(locale))
        })
        out.push(MarkupOpen(name=tag, options=resolved))
      }
      MarkupClose(tag) => out.push(MarkupClose(name=tag))
      MarkupStandalone(tag, raw_opts) => {
        let resolved = raw_opts.map(fn(o) {
          (o.0, eval_mf2_operand(o.1, env).to_plain_string(locale))
        })
        out.push(MarkupOpen(name=tag, options=resolved))
        out.push(MarkupClose(name=tag))
      }
    }
  }
  out
}
