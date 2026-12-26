///|
/// Parsed and data-model-validated Unicode LDML 45+ ICU MessageFormat 2.0
/// (UTS #35 Part 7) message.
struct Mf2Message {
  decls : Array[Mf2Decl]
  body : Mf2Body
}

///|
fn parse_mf2_decls(cur : Mf2Cur) -> Array[Mf2Decl] raise @spec.Refused {
  let decls : Array[Mf2Decl] = []
  let declared : Map[String, Bool] = Map([])
  while true {
    cur.skip_ws()
    if cur.starts_with_kw(".input") {
      cur.pos = cur.pos + 6
      cur.skip_ws()
      if cur.eof() || cur.peek() != '{' {
        raise @spec.Refused::ParseError("expected '{' after .input")
      }
      cur.pos = cur.pos + 1
      let expr = cur.read_expr_body()
      if cur.eof() || cur.peek() != '}' {
        raise @spec.Refused::ParseError("unclosed .input expression")
      }
      cur.pos = cur.pos + 1
      match expr.operand {
        Some(Var(vname)) => {
          if declared.contains(vname) {
            raise @spec.Refused::ParseError(
              "duplicate MF2 declaration: $\{vname}",
            )
          }
          declared[vname] = true
          decls.push(Input(vname, expr))
        }
        _ =>
          raise @spec.Refused::ParseError(".input requires a $variable operand")
      }
    } else if cur.starts_with_kw(".local") {
      cur.pos = cur.pos + 6
      cur.skip_ws()
      if cur.eof() || cur.peek() != '$' {
        raise @spec.Refused::ParseError("expected $var after .local")
      }
      cur.pos = cur.pos + 1
      let vname = cur.read_name()
      cur.skip_ws()
      if cur.eof() || cur.peek() != '=' {
        raise @spec.Refused::ParseError("expected '=' in .local $\{vname}")
      }
      cur.pos = cur.pos + 1
      cur.skip_ws()
      if cur.eof() || cur.peek() != '{' {
        raise @spec.Refused::ParseError("expected '{' in .local $\{vname}")
      }
      cur.pos = cur.pos + 1
      let expr = cur.read_expr_body()
      if cur.eof() || cur.peek() != '}' {
        raise @spec.Refused::ParseError("unclosed .local expression")
      }
      cur.pos = cur.pos + 1
      if declared.contains(vname) {
        raise @spec.Refused::ParseError("duplicate MF2 declaration: $\{vname}")
      }
      if expr.operand is Some(Var(rv)) && rv == vname {
        raise @spec.Refused::ParseError(
          "self-referential .local declaration: $\{vname}",
        )
      }
      declared[vname] = true
      decls.push(Local(vname, expr))
    } else {
      break
    }
  }
  decls
}

///|
fn parse_mf2_match(cur : Mf2Cur) -> Mf2Body raise @spec.Refused {
  cur.pos = cur.pos + 6
  let selectors : Array[String] = []
  while true {
    cur.skip_ws()
    if cur.eof() || cur.peek() != '$' {
      break
    }
    cur.pos = cur.pos + 1
    selectors.push(cur.read_name())
  }
  if selectors.is_empty() {
    raise @spec.Refused::ParseError(".match requires at least one selector")
  }
  let variants : Array[Mf2Variant] = []
  let seen_tuples : Map[String, Bool] = Map([])
  let mut has_fallback = false
  while true {
    cur.skip_ws()
    if cur.eof() {
      break
    }
    let keys : Array[Mf2Key] = []
    let tuple_sig = StringBuilder()
    let mut all_wild = true
    while !cur.eof() {
      cur.skip_ws()
      if cur.pos + 1 < cur.chars.length() &&
        cur.chars[cur.pos] == '{' &&
        cur.chars[cur.pos + 1] == '{' {
        break
      }
      if cur.peek() == '*' {
        cur.pos = cur.pos + 1
        keys.push(Wildcard)
        tuple_sig.write_string("*\u{0000}")
      } else {
        let lit = if cur.peek() == '|' {
          cur.read_quoted()
        } else {
          cur.read_name()
        }
        keys.push(Lit(lit))
        all_wild = false
        tuple_sig.write_string("L:" + lit + "\u{0000}")
      }
    }
    if keys.length() != selectors.length() {
      raise @spec.Refused::ParseError(
        "MF2 variant key count \{keys.length()} != selector count \{selectors.length()}",
      )
    }
    let tsig = tuple_sig.to_string()
    if seen_tuples.contains(tsig) {
      raise @spec.Refused::ParseError("duplicate MF2 variant key tuple")
    }
    seen_tuples[tsig] = true
    if all_wild {
      has_fallback = true
    }
    variants.push({ keys, pattern: cur.read_pattern(true), })
  }
  if !has_fallback {
    raise @spec.Refused::ParseError(
      "MF2 .match is missing catch-all '*' fallback variant",
    )
  }
  Match(selectors, variants)
}

///|
/// Parse and validate a Unicode LDML 45+ ICU MessageFormat 2.0 message
/// (`.input`, `.local`, multi-selector `.match`, `{#tag}...{/tag}` markup,
/// `:number`/`:integer`/`:string`, `u:dir`, `u:locale`). Raises
/// `Refused::ParseError` on syntax or data-model violations.
pub fn parse_mf2(source : StringView) -> Mf2Message raise @spec.Refused {
  let cur : Mf2Cur = { chars: source.to_owned().to_array(), pos: 0, }
  let lead = cur.pos
  cur.skip_ws()
  let is_complex = cur.starts_with_kw(".input") ||
    cur.starts_with_kw(".local") ||
    cur.starts_with_kw(".match") ||
    (
      cur.pos + 1 < cur.chars.length() &&
      cur.chars[cur.pos] == '{' &&
      cur.chars[cur.pos + 1] == '{'
    )
  if !is_complex {
    cur.pos = lead
    return { decls: [], body: Pattern(cur.read_pattern(false)), }
  }
  let decls = parse_mf2_decls(cur)
  cur.skip_ws()
  if cur.starts_with_kw(".match") {
    return { decls, body: parse_mf2_match(cur), }
  }
  let pat = cur.read_pattern(true)
  cur.skip_ws()
  if !cur.eof() {
    raise @spec.Refused::ParseError("trailing tokens after MF2 pattern")
  }
  { decls, body: Pattern(pat), }
}

///|
/// Return all distinct external input variable names referenced by this MF2 message.
pub fn Mf2Message::placeholders(self : Mf2Message) -> Array[String] {
  let seen : Map[String, Bool] = Map([])
  let locals : Map[String, Bool] = Map([])
  let out : Array[String] = []
  fn add(name : String) -> Unit {
    if !locals.contains(name) && !seen.contains(name) {
      seen[name] = true
      out.push(name)
    }
  }
  fn scan_expr(e : Mf2Expr) -> Unit {
    if e.operand is Some(Var(v)) {
      add(v)
    }
    for p in e.options {
      if p.1 is Var(v) {
        add(v)
      }
    }
  }
  fn scan_parts(ps : Array[Mf2Part]) -> Unit {
    for p in ps {
      match p {
        Expr(e) => scan_expr(e)
        MarkupOpen(_, opts) | MarkupStandalone(_, opts) =>
          for o in opts {
            if o.1 is Var(v) {
              add(v)
            }
          }
        _ => ()
      }
    }
  }
  for d in self.decls {
    match d {
      Input(v, e) => {
        add(v)
        scan_expr(e)
      }
      Local(v, e) => {
        scan_expr(e)
        locals[v] = true
      }
    }
  }
  match self.body {
    Pattern(ps) => scan_parts(ps)
    Match(sels, vars) => {
      for s in sels {
        add(s)
      }
      for vr in vars {
        scan_parts(vr.pattern)
      }
    }
  }
  out
}

///|
/// Evaluate this MF2 message into structured `MsgPart` segments (preserving
/// `{#tag}...{/tag}` markup open/close events for zero-XSS UI rendering).
pub fn Mf2Message::format_parts(
  self : Mf2Message,
  locale : @spec.Locale,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
) -> Array[@spec.MsgPart] {
  let env : Map[String, (@spec.MsgValue, String?, Map[String, String])] = Map([])
  for k, v in args {
    env[k] = (v, None, Map([]))
  }
  for decl in self.decls {
    match decl {
      Input(vname, expr) => {
        let cur_val = env
          .get(vname)
          .map(fn(e) { e.0 })
          .unwrap_or(Str("{$\{vname}}"))
        env[vname] = (
          cur_val,
          expr.func,
          eval_mf2_options(expr.options, locale, env),
        )
      }
      Local(vname, expr) => {
        let raw_val = match expr.operand {
          Some(op) => eval_mf2_operand(op, env)
          None => Str(eval_mf2_expr(expr, locale, env, registry))
        }
        env[vname] = (
          raw_val,
          expr.func,
          eval_mf2_options(expr.options, locale, env),
        )
      }
    }
  }
  let chosen = match self.body {
    Pattern(p) => p
    Match(sels, vars) => select_mf2_variant(sels, vars, locale, env)
  }
  render_mf2_parts(chosen, locale, env, registry)
}

///|
/// Evaluate this MF2 message into a plain `String`.
pub fn Mf2Message::format(
  self : Mf2Message,
  locale : @spec.Locale,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
  bidi_isolate~ : Bool = false,
) -> String {
  @spec.MsgPart::render_plain(
    self.format_parts(locale, args, registry?)[:],
    bidi_isolate~,
  )
}

///|
/// Compile a Unicode LDML 45+ MessageFormat 2.0 source into a `CompiledMessage`.
pub fn CompiledMessage::compile_mf2(
  source : StringView,
) -> CompiledMessage raise @spec.Refused {
  { kind: Mf2(parse_mf2(source)), }
}

///|
/// Parse and evaluate a Unicode LDML 45+ MessageFormat 2.0 message into a `String`.
pub fn format_mf2(
  locale : @spec.Locale,
  source : StringView,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
  bidi_isolate~ : Bool = false,
) -> String raise @spec.Refused {
  parse_mf2(source).format(locale, args, registry?, bidi_isolate~)
}

///|
/// Parse and evaluate a Unicode LDML 45+ MessageFormat 2.0 message into
/// structured `MsgPart` segments for rich UI mounting.
pub fn format_mf2_parts(
  locale : @spec.Locale,
  source : StringView,
  args : Map[String, @spec.MsgValue],
  registry? : @spec.FormatterRegistry,
) -> Array[@spec.MsgPart] raise @spec.Refused {
  parse_mf2(source).format_parts(locale, args, registry?)
}
