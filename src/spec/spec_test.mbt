///|
test "locale parse canonicalises case separators and variants" {
  let tag = @spec.Locale::parse("  ZH_hans_cn_POSIX  ")
  assert_eq(tag.language, "zh")
  assert_eq(tag.script, Some("Hans"))
  assert_eq(tag.region, Some("CN"))
  assert_eq(tag.variants, ["posix"])
  assert_eq(tag.to_tag(), "zh-Hans-CN-posix")
}

///|
test "locale parse accepts numeric region and rejects malformed tags" {
  let es = @spec.Locale::parse("es-419")
  assert_eq(es.region, Some("419"))
  assert_eq(es.to_tag(), "es-419")
  let no_script = @spec.Locale::parse("en-us")
  assert_eq(no_script.script, None)
  assert_eq(no_script.region, Some("US"))
  let bad_empty = try {
    let _ = @spec.Locale::parse("   ")
    false
  } catch {
    _ => true
  }
  assert_eq(bad_empty, true)
  let bad_lang = try {
    let _ = @spec.Locale::parse("x-private")
    false
  } catch {
    _ => true
  }
  assert_eq(bad_lang, true)
  let bad_subtag = try {
    let _ = @spec.Locale::parse("en--US")
    false
  } catch {
    _ => true
  }
  assert_eq(bad_subtag, true)
  let bad_digit_lang = try {
    let _ = @spec.Locale::parse("1n")
    false
  } catch {
    _ => true
  }
  assert_eq(bad_digit_lang, true)
}

///|
test "plural category names and Refused debug output" {
  let names = [
    @spec.PluralCategory::Zero,
    @spec.PluralCategory::One,
    @spec.PluralCategory::Two,
    @spec.PluralCategory::Few,
    @spec.PluralCategory::Many,
    @spec.PluralCategory::Other,
  ].map(fn(c) { c.as_str() })
  assert_eq(names, ["zero", "one", "two", "few", "many", "other"])
  assert_eq(
    Show::to_string(@spec.Refused::InvalidLocale("bad")),
    "Refused::InvalidLocale(bad)",
  )
  assert_eq(
    Show::to_string(@spec.Refused::ParseError("bad")),
    "Refused::ParseError(bad)",
  )
  assert_eq(
    Show::to_string(@spec.Refused::MissingKey("bad")),
    "Refused::MissingKey(bad)",
  )
}

///|
test "negotiate locale honours weights order wildcard and emptiness" {
  let en = @spec.Locale::parse("en-GB")
  let zh = @spec.Locale::parse("zh-Hans")
  let fr = @spec.Locale::parse("fr-FR")
  let supported : Array[@spec.Locale] = [en, zh, fr]
  let picked = @spec.negotiate_locale(
    "es-ES;q=0.4, zh-CN;q=0.9, en;q=0.8",
    supported[:],
    en,
  )
  assert_eq(picked.to_tag(), "zh-Hans")
  let wildcard = @spec.negotiate_locale("de;q=0.9, *;q=0.5", supported[:], fr)
  assert_eq(wildcard.to_tag(), "en-GB")
  let zero_dropped = @spec.negotiate_locale(
    "fr-FR;q=0, en;q=0.2",
    supported[:],
    fr,
  )
  assert_eq(zero_dropped.to_tag(), "en-GB")
  let empty_supported : Array[@spec.Locale] = []
  assert_eq(
    @spec.negotiate_locale("zh-CN", empty_supported[:], fr).to_tag(),
    "fr-FR",
  )
  let tie_break = @spec.negotiate_locale("fr-FR, en-GB", supported[:], en)
  assert_eq(tie_break.to_tag(), "fr-FR")
  let fallback = @spec.negotiate_locale("de", supported[:], en)
  assert_eq(fallback.to_tag(), "en-GB")
}

///|
test "negotiate locale matches script then language prefixes" {
  let zh_hans = @spec.Locale::parse("zh-Hans")
  let zh_hant = @spec.Locale::parse("zh-Hant-TW")
  let supported : Array[@spec.Locale] = [zh_hans, zh_hant]
  let picked = @spec.negotiate_locale("zh-Hant-HK", supported[:], zh_hans)
  assert_eq(picked.to_tag(), "zh-Hant-TW")
  let fallback_script = @spec.negotiate_locale(
    "zh-Hans-CN",
    supported[:],
    zh_hant,
  )
  assert_eq(fallback_script.to_tag(), "zh-Hans")
}

///|
test "map catalog stores entries and plural forms with language fallback" {
  let cat = @spec.MapCatalog::new()
  let en = @spec.Locale::parse("en")
  let en_gb = @spec.Locale::parse("en-GB")
  let fr = @spec.Locale::parse("fr-FR")
  cat.insert(en, "hello", "Hello")
  cat.insert(en_gb, "hello", "Hiya")
  assert_eq(@spec.Catalog::lookup(cat, en_gb, "hello"), Some("Hiya"))
  assert_eq(@spec.Catalog::lookup(cat, en, "hello"), Some("Hello"))
  assert_eq(@spec.Catalog::lookup(cat, fr, "hello"), None)
  cat.insert_plural(en, "file", @spec.PluralCategory::One, "{n} file")
  cat.insert_plural(en, "file", @spec.PluralCategory::Other, "{n} files")
  assert_eq(
    @spec.Catalog::lookup_plural(cat, en, "file", @spec.PluralCategory::One),
    Some("{n} file"),
  )
  assert_eq(
    @spec.Catalog::lookup_plural(cat, en, "file", @spec.PluralCategory::Two),
    None,
  )
  assert_eq(
    @spec.Catalog::lookup_plural(cat, en, "missing", @spec.PluralCategory::One),
    None,
  )
}

///|
test "formatter registry registers overrides and reports missing names" {
  let reg = @spec.FormatterRegistry::new()
  assert_eq(reg.apply("upper", "abc"), None)
  reg.register("upper", fn(s) { "U:" + s })
  reg.register("wrap", fn(s) { "[\{s}]" })
  assert_eq(reg.apply("upper", "abc"), Some("U:abc"))
  assert_eq(reg.apply("wrap", "x"), Some("[x]"))
  assert_eq(reg.apply("missing", "x"), None)
  reg.register("upper", fn(s) { "L:" + s })
  assert_eq(reg.apply("upper", "ABC"), Some("L:ABC"))
}
