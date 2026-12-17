///|
test "root facade re-exports the public surface" {
  let en = @mooni18n.Locale::parse("en-GB")
  let zh = @mooni18n.Locale::parse("zh-Hans")
  assert_eq(en.to_tag(), "en-GB")
  assert_eq(@mooni18n.cardinal(zh, 1).as_str(), "other")
  assert_eq(@mooni18n.ordinal(en, 2).as_str(), "two")
  let picked = @mooni18n.negotiate_locale(
    "zh-CN;q=0.9, en;q=0.8",
    [en, zh][:],
    en,
  )
  assert_eq(picked.to_tag(), "zh-Hans")
  let formatted = @mooni18n.format_icu(
    en,
    "{n, plural, one{# file} other{# files}}",
    Map([]),
    count=3,
  )
  assert_eq(formatted, "3 files")
  let from_po = @mooni18n.parse_po(en, "msgid \"ok\"\nmsgstr \"OK\"\n")
  assert_eq(@mooni18n.Catalog::lookup(from_po, en, "ok"), Some("OK"))
  let from_ftl = @mooni18n.parse_ftl(zh, "ok = 好的\n")
  assert_eq(@mooni18n.Catalog::lookup(from_ftl, zh, "ok"), Some("好的"))
  let reg = @mooni18n.FormatterRegistry::new()
  reg.register("id", fn(s) { s })
  assert_eq(reg.apply("id", "x"), Some("x"))
  let updated = @mooni18n.MapCatalog::new()
  updated.insert(en, "k", "v")
  assert_eq(@mooni18n.Catalog::lookup(updated, en, "k"), Some("v"))
  let missing = @mooni18n.Catalog::lookup(updated, en, "none")
  assert_eq(missing, None)
}
