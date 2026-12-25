///|
test "cardinal rules cover slavic boundary values" {
  let ru = @spec.Locale::parse("ru")
  let ru_cases = [
    1, 2, 3, 4, 5, 11, 12, 13, 14, 15, 20, 21, 22, 25, 100, 101, 111,
  ]
  let ru_want = [
    "one", "few", "few", "few", "many", "many", "many", "many", "many", "many", "many",
    "one", "few", "many", "many", "one", "many",
  ]
  assert_eq(ru_cases.map(fn(n) { @plural.cardinal(ru, n).as_str() }), ru_want)
  let pl = @spec.Locale::parse("pl-pl")
  assert_eq(
    [1, 2, 5, 11, 12, 21, 22, 25].map(fn(n) { @plural.cardinal(pl, n).as_str() }),
    ["one", "few", "many", "many", "many", "many", "few", "many"],
  )
}

///|
test "cardinal rules cover arabic welsh czech and west germanic" {
  let ar = @spec.Locale::parse("ar")
  assert_eq(
    [0, 1, 2, 3, 10, 11, 99, 100, 102, 103, 110, 111, 200].map(fn(n) {
      @plural.cardinal(ar, n).as_str()
    }),
    [
      "zero", "one", "two", "few", "few", "many", "many", "other", "other", "few",
      "few", "many", "other",
    ],
  )
  let cy = @spec.Locale::parse("cy")
  assert_eq(
    [0, 1, 2, 3, 4, 5, 6, 7].map(fn(n) { @plural.cardinal(cy, n).as_str() }),
    ["zero", "one", "two", "few", "other", "other", "many", "other"],
  )
  let cs = @spec.Locale::parse("cs-cz")
  assert_eq([1, 2, 3, 4, 5].map(fn(n) { @plural.cardinal(cs, n).as_str() }), [
    "one", "few", "few", "few", "other",
  ])
  let de = @spec.Locale::parse("de-AT")
  assert_eq([0, 1, 2].map(fn(n) { @plural.cardinal(de, n).as_str() }), [
    "other", "one", "other",
  ])
}

///|
test "cardinal rules use absolute value and default locale fallback" {
  let ru = @spec.Locale::parse("ru")
  assert_eq(@plural.cardinal(ru, -1).as_str(), "one")
  assert_eq(@plural.cardinal(ru, -2).as_str(), "few")
  assert_eq(@plural.cardinal(ru, -11).as_str(), "many")
  let en = @spec.Locale::parse("en-US")
  assert_eq(@plural.cardinal(en, -1).as_str(), "one")
  let fr = @spec.Locale::parse("fr-CA")
  assert_eq(@plural.cardinal(fr, 0).as_str(), "one")
  assert_eq(@plural.cardinal(fr, 1).as_str(), "one")
  assert_eq(@plural.cardinal(fr, 2).as_str(), "other")
  let unknown = @spec.Locale::parse("eo")
  assert_eq([1, 2, 10].map(fn(n) { @plural.cardinal(unknown, n).as_str() }), [
    "one", "other", "other",
  ])
  let zh = @spec.Locale::parse("zh-Hant-TW")
  assert_eq([1, 2, 10].map(fn(n) { @plural.cardinal(zh, n).as_str() }), [
    "other", "other", "other",
  ])
}

///|
test "ordinal rules cover english exceptions and default other" {
  let en = @spec.Locale::parse("en")
  let cases = [
    1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111, 112, 113, 0, -1, -2,
  ]
  let want = [
    "one", "two", "few", "other", "other", "other", "other", "one", "two", "few",
    "one", "other", "other", "other", "other", "one", "two",
  ]
  assert_eq(cases.map(fn(n) { @plural.ordinal(en, n).as_str() }), want)
  let fr = @spec.Locale::parse("fr")
  assert_eq([0, 1, 2].map(fn(n) { @plural.ordinal(fr, n).as_str() }), [
    "other", "one", "other",
  ])
  let ar = @spec.Locale::parse("ar")
  assert_eq([1, 2, 3].map(fn(n) { @plural.ordinal(ar, n).as_str() }), [
    "other", "other", "other",
  ])
}

///|
test "expanded CLDR cardinal, ordinal, and gettext category tables" {
  let sl = @spec.Locale::parse("sl")
  assert_eq(
    [1, 2, 3, 4, 5, 101, 102, 103].map(fn(n) {
      @plural.cardinal(sl, n).as_str()
    }),
    ["one", "two", "few", "few", "other", "one", "two", "few"],
  )
  let ga = @spec.Locale::parse("ga")
  assert_eq(
    [1, 2, 3, 6, 7, 10, 11].map(fn(n) { @plural.cardinal(ga, n).as_str() }),
    ["one", "two", "few", "few", "many", "many", "other"],
  )
  let lv = @spec.Locale::parse("lv")
  assert_eq([0, 1, 11, 21, 2].map(fn(n) { @plural.cardinal(lv, n).as_str() }), [
    "zero", "one", "zero", "one", "other",
  ])
  let sv = @spec.Locale::parse("sv")
  assert_eq(
    [1, 2, 3, 11, 12, 21, 22].map(fn(n) { @plural.ordinal(sv, n).as_str() }),
    ["one", "one", "other", "other", "other", "one", "one"],
  )
  let it = @spec.Locale::parse("it")
  assert_eq(
    [1, 8, 11, 80, 800, 10].map(fn(n) { @plural.ordinal(it, n).as_str() }),
    ["other", "many", "many", "many", "many", "other"],
  )
  assert_eq(@plural.plural_categories(sl).map(fn(c) { c.as_str() }), [
    "one", "two", "few", "other",
  ])
}
