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
    count=Some(3),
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
