///|
/// One localized message specification extracted from `#i18n.msg(...)` for
/// compile-time alignment verification and typed code emission.
#derive(Eq, @debug.Debug)
pub(all) struct MsgEntry {
  locale : String
  key : String
  pattern : String
  format : String
  params : Array[(String, String)]
}

///|
/// Compile-time `#i18n.msg` cross-locale validator and typed `.g.mbt` code
/// generator implementing `@gen.Generator` (Generation Gap pattern).
pub(all) struct MsgGenerator {}

///|
/// Construct a `MsgGenerator` for `#i18n.bundle` / `#i18n.msg` declarations.
pub fn MsgGenerator::new() -> MsgGenerator {
  MsgGenerator::{ }
}

///|
pub impl @gen.Generator for MsgGenerator with fn name(_) {
  "mooni18n"
}

///|
fn parse_param_types(raw : String) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  for seg_v in raw.split(",") {
    let seg = seg_v.trim().to_owned()
    if seg == "" {
      continue
    }
    match seg.find(":") {
      Some(c) => {
        let name = seg[:c].trim().to_owned()
        let ty = seg[c + 1:].trim().to_owned()
        if name != "" && ty != "" {
          out.push((name, ty))
        }
      }
      None => out.push((seg, "String"))
    }
  }
  out
}

///|
fn extract_icu_plural_branches(pattern : String) -> Array[String] {
  let out : Array[String] = []
  let mut rest = pattern[:]
  while rest.find(", plural,") is Some(idx) {
    let after = rest[idx + 9:].to_owned()
    let chars = after.to_array()
    let mut i = 0
    while i < chars.length() {
      while i < chars.length() &&
            (chars[i] == ' ' || chars[i] == '\n' || chars[i] == '\t') {
        i = i + 1
      }
      if i >= chars.length() || chars[i] == '}' {
        break
      }
      let ks = i
      while i < chars.length() &&
            chars[i] != '{' &&
            chars[i] != '}' &&
            chars[i] != ' ' &&
            chars[i] != '\n' &&
            chars[i] != '\t' {
        i = i + 1
      }
      let key = String::from_array(chars[ks:i]).trim().to_owned()
      if key.has_prefix("offset:") {
        continue
      }
      while i < chars.length() && chars[i] != '{' && chars[i] != '}' {
        i = i + 1
      }
      if i < chars.length() && chars[i] == '{' {
        out.push(key)
        let mut depth = 1
        i = i + 1
        while i < chars.length() && depth > 0 {
          if chars[i] == '{' {
            depth = depth + 1
          } else if chars[i] == '}' {
            depth = depth - 1
          }
          i = i + 1
        }
      } else {
        break
      }
    }
    rest = rest[idx + 9:]
  }
  out
}

///|
/// Validate cross-locale key completeness, placeholder alignment, pattern
/// syntax, and CLDR plural branch coverage against `base_locale`. Returns an
/// empty array when all entries align cleanly.
pub fn validate_alignment(
  base_locale : String,
  entries : ArrayView[MsgEntry],
) -> Array[String] {
  let errors : Array[String] = []
  let locales : Array[String] = []
  let seen_loc : Map[String, Bool] = Map([])
  let by_loc_key : Map[String, MsgEntry] = Map([])
  let base_keys : Array[String] = []
  let base_placeholders : Map[String, Array[String]] = Map([])
  for entry in entries {
    let loc_opt : @spec.Locale? = Some(@spec.Locale::parse(entry.locale)) catch {
      e => {
        errors.push(
          "invalid locale '\{entry.locale}' for key '\{entry.key}': \{e}",
        )
        None
      }
    }
    if !seen_loc.contains(entry.locale) {
      seen_loc[entry.locale] = true
      locales.push(entry.locale)
    }
    let compiled_opt : @msg.CompiledMessage? = if entry.format == "mf2" {
      Some(@msg.CompiledMessage::compile_mf2(entry.pattern[:])) catch {
        e => {
          errors.push(
            "invalid MF2 pattern for \{entry.locale}/\{entry.key}: \{e}",
          )
          None
        }
      }
    } else {
      Some(@msg.CompiledMessage::compile_icu(entry.pattern[:])) catch {
        e => {
          errors.push(
            "invalid ICU pattern for \{entry.locale}/\{entry.key}: \{e}",
          )
          None
        }
      }
    }
    match (loc_opt, compiled_opt) {
      (Some(loc), Some(cm)) => {
        let ph = cm.placeholders()
        ph.sort()
        let map_key = "\{entry.locale}::\{entry.key}"
        by_loc_key[map_key] = entry
        if entry.locale == base_locale {
          base_keys.push(entry.key)
          base_placeholders[entry.key] = ph
        }
        // Check CLDR plural branch coverage if pattern contains an ICU plural block
        if entry.format != "mf2" && entry.pattern.contains(", plural,") {
          let branches = extract_icu_plural_branches(entry.pattern)
          for req in @plural.plural_categories(loc) {
            let rname = req.as_str()
            if !branches.contains(rname) {
              errors.push(
                "missing CLDR plural branch '\{rname}' in \{entry.locale}/\{entry.key}",
              )
            }
          }
        }
      }
      _ => ()
    }
  }
  for loc_str in locales {
    if loc_str == base_locale {
      continue
    }
    for key in base_keys {
      let map_key = "\{loc_str}::\{key}"
      match by_loc_key.get(map_key) {
        None =>
          errors.push(
            "missing translation key '\{key}' for locale '\{loc_str}'",
          )
        Some(target) => {
          let target_cm : @msg.CompiledMessage? = if target.format == "mf2" {
            Some(@msg.CompiledMessage::compile_mf2(target.pattern[:])) catch {
              _ => None
            }
          } else {
            Some(@msg.CompiledMessage::compile_icu(target.pattern[:])) catch {
              _ => None
            }
          }
          match (target_cm, base_placeholders.get(key)) {
            (Some(cm), Some(want_ph)) => {
              let got_ph = cm.placeholders()
              got_ph.sort()
              for p in want_ph {
                if !got_ph.contains(p) {
                  errors.push(
                    "missing placeholder '\{p}' in \{loc_str}/\{key} (present in \{base_locale})",
                  )
                }
              }
              for p in got_ph {
                if !want_ph.contains(p) {
                  errors.push(
                    "unexpected placeholder '\{p}' in \{loc_str}/\{key} (absent in \{base_locale})",
                  )
                }
              }
            }
            _ => ()
          }
        }
      }
    }
  }
  errors
}

///|
fn param_to_msgvalue(pname : String, ty : String) -> String {
  match ty {
    "Int32" | "Int" => "@spec.MsgValue::Int(\{pname}.to_int64())"
    "Int64" => "@spec.MsgValue::Int(\{pname})"
    "Double" => "@spec.MsgValue::Float(\{pname})"
    "Bool" => "@spec.MsgValue::Bool(\{pname})"
    _ => "@spec.MsgValue::Str(\{pname})"
  }
}

///|
fn emit_bundle_code(
  struct_name : String,
  base_locale : String,
  entries : Array[MsgEntry],
) -> @quote.Code raise {
  let items : Array[@quote.Code] = []
  let inserts : Array[@quote.Code] = []
  for e in entries {
    let stmt = @quote.expr("cat.insert(@spec.Locale::parse($loc), $key, $pat)")
      .set("loc", @quote.string(e.locale))
      .set("key", @quote.string(e.key))
      .set("pat", @quote.string(e.pattern))
      .render()
    inserts.push(stmt)
  }
  let cat_fn = @quote.items(
      (
        #|///|
        #|/// Build the compile-time verified message catalog.
        #|pub fn $T::catalog() -> @spec.MapCatalog raise @spec.Refused {
        #|  let cat = @spec.MapCatalog::new()
        #|  $ins*
        #|  cat
        #|}
      ),
    )
    .set("T", @quote.ident(struct_name))
    .splice("ins", inserts)
    .render()
  items.push(cat_fn)
  for e in entries {
    if e.locale != base_locale {
      continue
    }
    let cm = if e.format == "mf2" {
      @msg.CompiledMessage::compile_mf2(e.pattern[:])
    } else {
      @msg.CompiledMessage::compile_icu(e.pattern[:])
    }
    let phs = cm.placeholders()
    let type_map : Map[String, String] = Map([])
    for p in e.params {
      type_map[p.0] = p.1
    }
    let param_sig = StringBuilder()
    let set_stmts : Array[@quote.Code] = []
    for ph in phs {
      let ty = type_map.get(ph).unwrap_or("String")
      let p_id = @quote.ident(ph).to_string()
      param_sig.write_string(", \{p_id}~ : \{ty}")
      let mv = param_to_msgvalue(p_id, ty)
      let st = @quote.expr("args[$k] = " + mv)
        .set("k", @quote.string(ph))
        .render()
      set_stmts.push(st)
    }
    let eval_call = if e.format == "mf2" {
      "@msg.format_mf2(locale, pat[:], args)"
    } else {
      "@msg.format_icu_values(locale, pat[:], args)"
    }
    let tmpl = "///|\n/// Format verified message.\n" +
      "pub fn $T::$F(locale : @spec.Locale" +
      param_sig.to_string() +
      ") -> String raise @spec.Refused {\n" +
      "  let cat = $T::catalog()\n" +
      "  let pat = @spec.Catalog::lookup(cat, locale, $key).unwrap_or($pat)\n" +
      "  let args : Map[String, @spec.MsgValue] = Map([])\n" +
      "  $sets*\n" +
      "  " +
      eval_call +
      "\n}\n"
    let fn_code = @quote.items(tmpl)
      .set("T", @quote.ident(struct_name))
      .set("F", @quote.ident(e.key))
      .set("key", @quote.string(e.key))
      .set("pat", @quote.string(e.pattern))
      .splice("sets", set_stmts)
      .render()
    items.push(fn_code)
  }
  @quote.join(items)
}

///|
pub impl @gen.Generator for MsgGenerator with fn generate(_self, decls) {
  let bundle_spec = @attr.Spec::new("i18n.bundle").optional("base", @attr.Str)
  let msg_spec = @attr.Spec::new("i18n.msg")
    .required("locale", @attr.Str)
    .required("key", @attr.Str)
    .required("pattern", @attr.Str)
    .optional("format", @attr.Str)
    .optional("params", @attr.Str)
  let out : Array[@quote.Code] = []
  for decl in decls {
    guard @derive.DeriveInput::from_decl(decl) is Some(input) else { continue }
    let msg_attrs = @attr.all(input.attrs, "i18n.msg")
    if msg_attrs.is_empty() {
      continue
    }
    let base_locale = match @attr.find(input.attrs, "i18n.bundle") {
      Some(ba) =>
        bundle_spec.bind(ba, file=input.file).str("base").unwrap_or("en")
      None => "en"
    }
    let entries : Array[MsgEntry] = []
    for ma in msg_attrs {
      let a = msg_spec.bind(ma, file=input.file)
      entries.push({
        locale: a.str("locale").unwrap(),
        key: a.str("key").unwrap(),
        pattern: a.str("pattern").unwrap(),
        format: a.str("format").unwrap_or("icu"),
        params: parse_param_types(a.str("params").unwrap_or("")),
      })
    }
    let issues = validate_alignment(base_locale, entries[:])
    if !issues.is_empty() {
      fail("Refused: #i18n.msg validation failed:\n- " + issues.join("\n- "))
    }
    out.push(emit_bundle_code(input.name, base_locale, entries))
  }
  @quote.join(out)
}

///|
/// Parse MoonBit `source` containing `#i18n.msg` declarations, statically
/// validate cross-locale key, placeholder, and plural alignment, and render
/// syntax-verified `.g.mbt` code.
pub fn compile_source(
  source : String,
  filename~ : String = "messages.mbt",
) -> String raise {
  let rendered = @gen.render(MsgGenerator::new(), [(filename, source)])
  @gen.verify_generated_source(rendered, file=filename)
  rendered
}
