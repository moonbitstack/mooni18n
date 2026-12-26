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

///|
test "cldr 7-operand decimal precision and compact exponents" {
  let en = @spec.Locale::parse("en")
  let fr = @spec.Locale::parse("fr")
  let ru = @spec.Locale::parse("ru")
  let cs = @spec.Locale::parse("cs")
  let op1 = @plural.PluralOperands::parse("1")
  assert_eq(op1.i, 1L)
  assert_eq(op1.v, 0)
  assert_eq(@plural.cardinal_operands(en, op1), @spec.PluralCategory::One)
  let op1_0 = @plural.PluralOperands::parse("1.0")
  assert_eq(op1_0.i, 1L)
  assert_eq(op1_0.v, 1)
  assert_eq(op1_0.w, 0)
  assert_eq(op1_0.f, 0L)
  assert_eq(op1_0.t, 0L)
  assert_eq(@plural.cardinal_operands(en, op1_0), @spec.PluralCategory::Other)
  assert_eq(@plural.cardinal_decimal(en, "1"), @spec.PluralCategory::One)
  assert_eq(@plural.cardinal_decimal(en, "1.0"), @spec.PluralCategory::Other)
  // Visible fraction digits f and t
  let op_dec = @plural.PluralOperands::parse("-2.50")
  assert_eq(op_dec.i, 2L)
  assert_eq(op_dec.v, 2)
  assert_eq(op_dec.w, 1)
  assert_eq(op_dec.f, 50L)
  assert_eq(op_dec.t, 5L)
  assert_eq(@plural.cardinal_operands(ru, op_dec), @spec.PluralCategory::Other)
  assert_eq(@plural.cardinal_operands(cs, op_dec), @spec.PluralCategory::Many)
  // French compact exponent 1e6 -> Many
  let op_m = @plural.PluralOperands::parse("1e6")
  assert_eq(op_m.e, 6)
  assert_eq(op_m.c(), 6)
  assert_eq(op_m.i, 1000000L)
  assert_eq(@plural.cardinal_operands(fr, op_m), @spec.PluralCategory::Many)
  assert_eq(@plural.cardinal_decimal(fr, "1000000"), @spec.PluralCategory::Many)
  // Malformed decimal rejected
  let bad = try {
    let _ = @plural.PluralOperands::parse("1.2.3")
    false
  } catch {
    _ => true
  }
  assert_eq(bad, true)
}

///|
test "cldr plural_range parity vs ECMA-402 Intl.PluralRules.selectRange" {
  let en = @spec.Locale::parse("en")
  let fr = @spec.Locale::parse("fr")
  let ru = @spec.Locale::parse("ru")
  let ar = @spec.Locale::parse("ar")
  let sl = @spec.Locale::parse("sl")
  let zh = @spec.Locale::parse("zh")
  assert_eq(@plural.plural_range(en, One, Other), @spec.PluralCategory::Other)
  assert_eq(@plural.plural_range(en, One, One), @spec.PluralCategory::Other)
  assert_eq(@plural.plural_range(fr, One, One), @spec.PluralCategory::One)
  assert_eq(@plural.plural_range(fr, One, Other), @spec.PluralCategory::Other)
  assert_eq(@plural.plural_range(ru, One, Few), @spec.PluralCategory::Few)
  assert_eq(@plural.plural_range(ru, Few, Many), @spec.PluralCategory::Many)
  assert_eq(@plural.plural_range(ar, Zero, One), @spec.PluralCategory::Zero)
  assert_eq(@plural.plural_range(ar, Zero, Two), @spec.PluralCategory::Zero)
  assert_eq(@plural.plural_range(ar, One, Two), @spec.PluralCategory::Other)
  assert_eq(@plural.plural_range(sl, One, One), @spec.PluralCategory::Few)
  assert_eq(@plural.plural_range(zh, Other, Other), @spec.PluralCategory::Other)
  assert_eq(
    @plural.plural_range_operands(
      en,
      @plural.PluralOperands::from_int(1),
      @plural.PluralOperands::from_int(2),
    ),
    @spec.PluralCategory::Other,
  )
}
