///|
test "differential parity vs cldr cardinal and ordinal vectors" {
  let en = @mooni18n.Locale::parse("en-US")
  let ru = @mooni18n.Locale::parse("ru")
  let ar = @mooni18n.Locale::parse("ar")
  let fr = @mooni18n.Locale::parse("fr")
  let zh = @mooni18n.Locale::parse("zh-hans-cn")
  assert_eq(zh.to_tag(), "zh-Hans-CN")
  assert_eq([0, 1, 2, 5].map(fn(n) { @mooni18n.cardinal(en, n).as_str() }), [
    "other", "one", "other", "other",
  ])
  assert_eq(
    [1, 2, 3, 4, 11, 12, 13, 21, 22, 23].map(fn(n) {
      @mooni18n.ordinal(en, n).as_str()
    }),
    [
      "one", "two", "few", "other", "other", "other", "other", "one", "two", "few",
    ],
  )
  assert_eq(
    [1, 2, 5, 11, 12, 21, 22, 25].map(fn(n) {
      @mooni18n.cardinal(ru, n).as_str()
    }),
    ["one", "few", "many", "many", "many", "one", "few", "many"],
  )
  assert_eq(
    [0, 1, 2, 3, 11, 100].map(fn(n) { @mooni18n.cardinal(ar, n).as_str() }),
    ["zero", "one", "two", "few", "many", "other"],
  )
  assert_eq([0, 1, 2].map(fn(n) { @mooni18n.cardinal(fr, n).as_str() }), [
    "one", "one", "other",
  ])
  assert_eq([0, 1, 2].map(fn(n) { @mooni18n.cardinal(zh, n).as_str() }), [
    "other", "other", "other",
  ])
}

///|
test "accept-language negotiation, icu plural formatting, po and ftl catalogs" {
  let en = @mooni18n.Locale::parse("en-GB")
  let zh = @mooni18n.Locale::parse("zh-Hans")
  let fr = @mooni18n.Locale::parse("fr-FR")
  let picked = @mooni18n.negotiate_locale(
    "es-ES;q=0.4, zh-CN;q=0.9, en;q=0.8",
    [en, zh, fr][:],
    en,
  )
  assert_eq(picked.to_tag(), "zh-Hans")
  let msg = @mooni18n.format_icu(
    en,
    "Hi {name}, {count, plural, one{# item} other{# items}}.",
    Map([("name", "Leo")]),
    count=3,
  )
  assert_eq(msg, "Hi Leo, 3 items.")
  let po = @mooni18n.parse_po(zh, "msgid \"hello\"\nmsgstr \"你好\"\n")
  assert_eq(@mooni18n.Catalog::lookup(po, zh, "hello"), Some("你好"))
  let ftl = @mooni18n.parse_ftl(en, "welcome = Hello { $name }\n")
  assert_eq(
    @mooni18n.Catalog::lookup(ftl, en, "welcome"),
    Some("Hello { $name }"),
  )
}

///|
test "i18n_config moonknob merge, pseudo_localize preserving placeholders, and translate" {
  let cfg = @mooni18n.resolve_i18n_config(
    missing=Pseudo,
    bidi_isolate=false,
    max_depth=16,
  )
  assert_eq(cfg.missing, @mooni18n.MissingPolicy::Pseudo)
  assert_eq(cfg.bidi_isolate, false)
  assert_eq(cfg.max_depth, 16)
  // Base wins override
  let base_cfg = @mooni18n.resolve_i18n_config(
    config=cfg,
    missing=Raise,
    wins=Base,
  )
  assert_eq(base_cfg.missing, @mooni18n.MissingPolicy::Pseudo)
  // pseudo_localize preserves {placeholder} and {$var} verbatim while expanding length
  let pl = @mooni18n.pseudo_localize("Hello {name} and {$count}")
  assert_true(pl.has_prefix("["))
  assert_true(pl.has_suffix("]"))
  assert_true(pl.contains("{name}"))
  assert_true(pl.contains("{$count}"))
  assert_true(pl.contains("!"))
  assert_true(!pl.contains("Hello"))
  let bidi_pl = @mooni18n.pseudo_localize("Save {file}", mode=BiDi)
  assert_true(bidi_pl.has_prefix("\u{202e}["))
  assert_true(bidi_pl.contains("{file}"))
  assert_true(bidi_pl.has_suffix("]\u{202c}"))
  // translate enforces MissingPolicy variants
  let en = @mooni18n.Locale::parse("en")
  let cat = @mooni18n.MapCatalog::new()
  cat.insert(en, "hi", "Hello {name}")
  assert_eq(
    @mooni18n.translate(
      cat,
      en,
      "hi",
      args=Map([("name", Str("Leo"))]),
      config=@mooni18n.resolve_i18n_config(bidi_isolate=false),
    ),
    "Hello Leo",
  )
  assert_eq(
    @mooni18n.translate(
      cat,
      en,
      "missing.key",
      config=@mooni18n.resolve_i18n_config(missing=ReturnKey),
    ),
    "missing.key",
  )
  let pseudo_out = @mooni18n.translate(
    cat,
    en,
    "Save {item}",
    config=@mooni18n.resolve_i18n_config(missing=Pseudo),
  )
  assert_true(pseudo_out.contains("{item}"))
  assert_true(pseudo_out.has_prefix("["))
  let raised = try {
    let _ = @mooni18n.translate(
      cat,
      en,
      "nope",
      config=@mooni18n.resolve_i18n_config(missing=Raise),
    )
    false
  } catch {
    @mooni18n.Refused::MissingKey("nope") => true
    _ => false
  }
  assert_eq(raised, true)
}
