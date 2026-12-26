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
test "locale bcp47 extensions, canonicalize, likely subtags, and derives" {
  let loc = @spec.Locale::parse(
    "zh-Hans-CN-u-nu-hanidec-ca-chinese-hc-h23-co-pinyin-t-en-m0-bgn-x-app-v1",
  )
  assert_eq(loc.calendar(), Some("chinese"))
  assert_eq(loc.numbering_system(), Some("hanidec"))
  assert_eq(loc.hour_cycle(), Some("h23"))
  assert_eq(loc.collation(), Some("pinyin"))
  assert_eq(loc.transform(), Some("en-m0-bgn"))
  assert_eq(loc.private_subtags().to_owned(), ["app", "v1"])
  assert_eq(
    loc.to_tag(),
    "zh-Hans-CN-t-en-m0-bgn-u-ca-chinese-co-pinyin-hc-h23-nu-hanidec-x-app-v1",
  )
  // Duplicate -u- extension rejected
  let dup_u = try {
    let _ = @spec.Locale::parse("en-u-ca-gregory-u-nu-latn")
    false
  } catch {
    _ => true
  }
  assert_eq(dup_u, true)
  // CLDR alias canonicalization
  assert_eq(@spec.Locale::parse("iw-IL").canonicalize().to_tag(), "he-IL")
  assert_eq(@spec.Locale::parse("in-ID").canonicalize().to_tag(), "id-ID")
  assert_eq(@spec.Locale::parse("ji").canonicalize().to_tag(), "yi")
  assert_eq(@spec.Locale::parse("sh-YU").canonicalize().to_tag(), "sr-Latn-RS")
  assert_eq(@spec.Locale::parse("en-UK").canonicalize().to_tag(), "en-GB")
  // LikelySubtags maximize & minimize
  assert_eq(@spec.Locale::parse("zh").maximize().to_tag(), "zh-Hans-CN")
  assert_eq(@spec.Locale::parse("zh-TW").maximize().to_tag(), "zh-Hant-TW")
  assert_eq(@spec.Locale::parse("zh-HK").maximize().to_tag(), "zh-Hant-HK")
  assert_eq(@spec.Locale::parse("sr").maximize().to_tag(), "sr-Cyrl-RS")
  assert_eq(@spec.Locale::parse("und-Hant").maximize().to_tag(), "zh-Hant-TW")
  assert_eq(@spec.Locale::parse("zh-Hans-CN").minimize().to_tag(), "zh")
  assert_eq(@spec.Locale::parse("zh-Hant-TW").minimize().to_tag(), "zh-TW")
  assert_eq(@spec.Locale::parse("zh-Hant-HK").minimize().to_tag(), "zh-HK")
  assert_eq(@spec.Locale::parse("en-Latn-US").minimize().to_tag(), "en")
  assert_eq(@spec.Locale::parse("en-Latn-GB").minimize().to_tag(), "en-GB")
  assert_eq(@spec.Locale::parse("sr-Latn-RS").minimize().to_tag(), "sr-Latn")
  // Compare, Hash, ToJson / FromJson
  let a = @spec.Locale::parse("en-US")
  let b = @spec.Locale::parse("zh-Hans")
  assert_true(Compare::compare(a, b) < 0)
  let m : Map[@spec.Locale, Int32] = Map([(a, 1), (b, 2)])
  assert_eq(m.get(a), Some(1))
  let json = @json.ToJson::to_json(a)
  let roundtrip : @spec.Locale = @json.from_json(json)
  assert_eq(roundtrip, a)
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
test "cldr parent fallback chain never truncates zh-Hant to simplified zh" {
  let hk = @spec.Locale::parse("zh-Hant-HK")
  let mo = @spec.Locale::parse("zh-Hant-MO")
  let ar = @spec.Locale::parse("es-AR")
  let gb = @spec.Locale::parse("en-GB")
  assert_eq(hk.fallback_chain().map(fn(l) { l.to_tag() }), [
    "zh-Hant-HK", "zh-Hant", "und",
  ])
  assert_eq(mo.fallback_chain().map(fn(l) { l.to_tag() }), [
    "zh-Hant-MO", "zh-Hant-HK", "zh-Hant", "und",
  ])
  assert_eq(ar.fallback_chain().map(fn(l) { l.to_tag() }), [
    "es-AR", "es-419", "es", "und",
  ])
  assert_eq(gb.fallback_chain().map(fn(l) { l.to_tag() }), [
    "en-GB", "en-001", "en", "und",
  ])
  // Traditional Chinese request must not fall back to Simplified zh-Hans
  let zh_hans = @spec.Locale::parse("zh-Hans")
  let en = @spec.Locale::parse("en-GB")
  assert_eq(
    @spec.negotiate_locale("zh-Hant-MO", [zh_hans, en][:], en).to_tag(),
    "en-GB",
  )
  let zh_hant = @spec.Locale::parse("zh-Hant")
  assert_eq(
    @spec.negotiate_locale("zh-Hant-MO", [zh_hans, zh_hant][:], en).to_tag(),
    "zh-Hant",
  )
}

///|
test "negotiate_with supports RFC 4647 Lookup, BasicFiltering, and ExtendedFiltering" {
  let de_de = @spec.Locale::parse("de-DE")
  let de_latn_de = @spec.Locale::parse("de-Latn-DE")
  let de_ch = @spec.Locale::parse("de-CH")
  let de_x_de = @spec.Locale::parse("de-x-de")
  let fr_fr = @spec.Locale::parse("fr-FR")
  let sup = [de_de, de_latn_de, de_ch, de_x_de, fr_fr]
  let basic = @spec.negotiate_with(
    "de;q=0.8, fr;q=0.9",
    sup[:],
    fr_fr,
    strategy=BasicFiltering,
  )
  assert_eq(basic.map(fn(l) { l.to_tag() }), [
    "fr-FR", "de-DE", "de-Latn-DE", "de-CH", "de-x-de",
  ])
  let ext = @spec.negotiate_with(
    "de-*-DE",
    sup[:],
    fr_fr,
    strategy=ExtendedFiltering,
  )
  // RFC 4647 §3.3.2 step 3C: single-letter `-x-` blocks skipping in de-x-de
  assert_eq(ext.map(fn(l) { l.to_tag() }), ["de-DE", "de-Latn-DE"])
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
test "map catalog, catalog chain, and multi-domain bundle" {
  let cat = @spec.MapCatalog::new()
  let en = @spec.Locale::parse("en")
  let en_gb = @spec.Locale::parse("en-GB")
  let fr = @spec.Locale::parse("fr-FR")
  cat.insert(en, "hello", "Hello")
  cat.insert(en_gb, "hello", "Hiya")
  assert_eq(cat[(en_gb, "hello")], Some("Hiya"))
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
  // CatalogChain: tenant layer overrides 2 keys; rest fall back zh-Hant-HK -> zh-Hant -> en
  let tenant = @spec.MapCatalog::new()
  let base = @spec.MapCatalog::new()
  let zh_hk = @spec.Locale::parse("zh-Hant-HK")
  let zh_hant = @spec.Locale::parse("zh-Hant")
  let zh_simp = @spec.Locale::parse("zh")
  tenant.insert(zh_hk, "brand", "Acme HK")
  base.insert(zh_simp, "title", "简体标题")
  base.insert(zh_hant, "title", "繁體標題")
  base.insert(en, "title", "English Title")
  base.insert(en, "only_en", "Fallback EN")
  let chain = @spec.CatalogChain::new()
  chain.push_layer(tenant)
  chain.push_layer(base)
  chain.push_fallback(en)
  assert_eq(chain[(zh_hk, "brand")], Some("Acme HK"))
  assert_eq(chain[(zh_hk, "title")], Some("繁體標題"))
  assert_eq(chain[(zh_hk, "only_en")], Some("Fallback EN"))
  // Multi-domain Bundle
  let bundle = @spec.Bundle::new(default_domain="ui")
  let errors_cat = @spec.MapCatalog::new()
  errors_cat.insert(en, "e404", "Not Found")
  bundle.register_domain("ui", chain)
  bundle.register_domain("errors", errors_cat)
  assert_eq(bundle[("errors", en, "e404")], Some("Not Found"))
  assert_eq(@spec.Catalog::lookup(bundle, zh_hk, "brand"), Some("Acme HK"))
}

///|
priv struct TagVal {
  label : String
}

///|
impl @spec.Formattable for TagVal with fn format_value(self, loc) {
  "\{self.label}@\{loc.language}"
}

///|
priv struct UpperFmt {}

///|
impl @spec.Formatter for UpperFmt with fn format(_self, loc, val, _opts) {
  "FMT:" + val.to_plain_string(loc)
}

///|
test "msgvalue, msgpart, formattable, and typed formatter registry" {
  let en = @spec.Locale::parse("en")
  let custom = @spec.MsgValue::Custom(TagVal::{ label: "VIP", })
  assert_eq(custom.to_plain_string(en), "VIP@en")
  let list_v = @spec.MsgValue::List([Int(1L), Decimal("2.5"), Bool(true)])
  assert_eq(list_v.to_plain_string(en), "1, 2.5, true")
  let parts : Array[@spec.MsgPart] = [
    Text("Hi "),
    MarkupOpen(name="b", options=[]),
    Isolated("Leo"),
    MarkupClose(name="b"),
  ]
  assert_eq(@spec.MsgPart::render_plain(parts[:]), "Hi Leo")
  assert_eq(
    @spec.MsgPart::render_plain(parts[:], bidi_isolate=true),
    "Hi \u{2068}Leo\u{2069}",
  )
  let reg = @spec.FormatterRegistry::new()
  assert_eq(reg.apply("upper", "abc"), None)
  reg.register("upper", fn(s) { "U:" + s })
  reg.register("wrap", fn(s) { "[\{s}]" })
  reg.register_typed("custom", UpperFmt::{ })
  assert_eq(reg.apply("upper", "abc"), Some("U:abc"))
  assert_eq(reg.apply("wrap", "x"), Some("[x]"))
  assert_eq(reg.format_value("custom", en, Int(42L), Map([])), Some("FMT:42"))
  reg.register("upper", fn(s) { "L:" + s })
  assert_eq(reg.apply("upper", "ABC"), Some("L:ABC"))
}
