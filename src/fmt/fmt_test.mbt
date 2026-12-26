///|
test "number format differential parity vs Node Intl across 7 locales" {
  let en = @spec.Locale::parse("en-US")
  let de = @spec.Locale::parse("de-DE")
  let fr = @spec.Locale::parse("fr-FR")
  let hi = @spec.Locale::parse("hi-IN")
  let ar = @spec.Locale::parse("ar-EG")
  let zh = @spec.Locale::parse("zh-CN")
  let ja = @spec.Locale::parse("ja-JP")
  assert_eq(
    @fmt.NumberFormat::new(en).format_decimal("1234567.89"),
    "1,234,567.89",
  )
  assert_eq(
    @fmt.NumberFormat::new(de).format_decimal("1234567.89"),
    "1.234.567,89",
  )
  assert_eq(
    @fmt.NumberFormat::new(fr).format_decimal("1234567.89"),
    "1\u{202f}234\u{202f}567,89",
  )
  assert_eq(
    @fmt.NumberFormat::new(hi).format_decimal("1234567.89"),
    "12,34,567.89",
  )
  assert_eq(
    @fmt.NumberFormat::new(ar).format_decimal("1234567.89"),
    "١٬٢٣٤٬٥٦٧٫٨٩",
  )
  assert_eq(
    @fmt.NumberFormat::new(zh).format_decimal("1234567.89"),
    "1,234,567.89",
  )
  assert_eq(
    @fmt.NumberFormat::new(ja).format_decimal("1234567.89"),
    "1,234,567.89",
  )
  // Percent
  assert_eq(
    @fmt.NumberFormat::new(en, style=Percent).format_double(0.456),
    "46%",
  )
  assert_eq(
    @fmt.NumberFormat::new(de, style=Percent).format_double(0.456),
    "46\u{00a0}%",
  )
  assert_eq(
    @fmt.NumberFormat::new(fr, style=Percent).format_double(0.456),
    "46\u{00a0}%",
  )
  // Compact notation
  assert_eq(
    @fmt.NumberFormat::new(en, notation=CompactShort).format_double(1234567.0),
    "1.2M",
  )
  assert_eq(
    @fmt.NumberFormat::new(zh, notation=CompactShort).format_double(12000.0),
    "1.2万",
  )
  assert_eq(
    @fmt.NumberFormat::new(zh, notation=CompactShort).format_double(1234567.0),
    "123万",
  )
  assert_eq(
    @fmt.NumberFormat::new(de, notation=CompactShort).format_double(1234567.0),
    "1,2\u{00a0}Mio.",
  )
  assert_eq(
    @fmt.NumberFormat::new(fr, notation=CompactShort).format_double(1234567.0),
    "1,2\u{00a0}M",
  )
  assert_eq(
    @fmt.NumberFormat::new(hi, notation=CompactShort).format_double(1234567.0),
    "12\u{00a0}लाख",
  )
  // Currency & accounting negatives
  assert_eq(
    @fmt.NumberFormat::new(en, style=Currency("USD")).format_double(1234.56),
    "$1,234.56",
  )
  assert_eq(
    @fmt.NumberFormat::new(en, style=Currency("USD"), currency_sign=Accounting).format_double(
      -1234.56,
    ),
    "($1,234.56)",
  )
  assert_eq(
    @fmt.NumberFormat::new(de, style=Currency("EUR")).format_double(1234.56),
    "1.234,56\u{00a0}€",
  )
  assert_eq(
    @fmt.NumberFormat::new(ja, style=Currency("JPY")).format_double(1235.0),
    "￥1,235",
  )
  // Locale -u-nu-* numbering systems
  let zh_hani = @spec.Locale::parse("zh-CN-u-nu-hanidec")
  assert_eq(@fmt.NumberFormat::new(zh_hani).format_int(2026L), "二,〇二六")
  let hi_deva = @spec.Locale::parse("hi-IN-u-nu-deva")
  assert_eq(
    @fmt.NumberFormat::new(hi_deva).format_int(12345L),
    "१२,३४५",
  )
}

///|
test "list format and display names parity vs ECMA-402" {
  let en = @spec.Locale::parse("en")
  let zh = @spec.Locale::parse("zh")
  let ja = @spec.Locale::parse("ja")
  let ar = @spec.Locale::parse("ar")
  let items = ["A", "B", "C"]
  assert_eq(
    @fmt.ListFormat::new(en, kind=And).format_items(items[:]),
    "A, B, and C",
  )
  assert_eq(
    @fmt.ListFormat::new(en, kind=Or).format_items(items[:]),
    "A, B, or C",
  )
  assert_eq(
    @fmt.ListFormat::new(en, kind=Unit).format_items(items[:]),
    "A, B, C",
  )
  assert_eq(
    @fmt.ListFormat::new(zh, kind=And).format_items(items[:]),
    "A、B和C",
  )
  assert_eq(
    @fmt.ListFormat::new(zh, kind=Or).format_items(items[:]),
    "A、B或C",
  )
  assert_eq(@fmt.ListFormat::new(zh, kind=Unit).format_items(items[:]), "ABC")
  assert_eq(
    @fmt.ListFormat::new(ja, kind=And).format_items(items[:]),
    "A、B、C",
  )
  assert_eq(
    @fmt.ListFormat::new(ja, kind=Or).format_items(items[:]),
    "A、B、またはC",
  )
  assert_eq(
    @fmt.ListFormat::new(ar, kind=And).format_items(items[:]),
    "A وB وC",
  )
  assert_eq(
    @fmt.ListFormat::new(ar, kind=Or).format_items(items[:]),
    "A أو B أو C",
  )
  // DisplayNames
  assert_eq(@fmt.DisplayNames::new(en, Language).of("zh"), Some("Chinese"))
  assert_eq(@fmt.DisplayNames::new(zh, Region).of("JP"), Some("日本"))
  assert_eq(@fmt.DisplayNames::new(zh, Script).of("Hant"), Some("繁体"))
  assert_eq(
    @fmt.DisplayNames::new(en, Currency).of("JPY"),
    Some("Japanese Yen"),
  )
}

///|
test "relative time format, unit format, and Formatter trait impls" {
  let en = @spec.Locale::parse("en")
  let zh = @spec.Locale::parse("zh")
  let ja = @spec.Locale::parse("ja")
  let ar = @spec.Locale::parse("ar")
  assert_eq(
    @fmt.RelativeTimeFormat::new(en, numeric=Auto).format_rel(-1, Day),
    "yesterday",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(en, numeric=Always).format_rel(-1, Day),
    "1 day ago",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(en, numeric=Always).format_rel(-3, Minute),
    "3 minutes ago",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(en, numeric=Always).format_rel(2, Hour),
    "in 2 hours",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(zh, numeric=Auto).format_rel(-1, Day),
    "昨天",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(zh, numeric=Always).format_rel(-1, Day),
    "1天前",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(ja, numeric=Auto).format_rel(-1, Day),
    "昨日",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(ja, numeric=Always).format_rel(-1, Day),
    "1 日前",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(ar, numeric=Auto).format_rel(-1, Day),
    "أمس",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(ar, numeric=Always).format_rel(-1, Day),
    "قبل يوم واحد",
  )
  assert_eq(
    @fmt.RelativeTimeFormat::new(ar, numeric=Always).format_rel(2, Hour),
    "خلال ساعتين",
  )
  // UnitFormat
  assert_eq(@fmt.UnitFormat::new(en, Kilometer).format_unit(12.5), "12.5 km")
  assert_eq(
    @fmt.UnitFormat::new(zh, Kilometer, style=Long).format_unit(12.5),
    "12.5公里",
  )
  // Formatter trait polymorphic dispatch
  let f : &@spec.Formatter = @fmt.NumberFormat::new(en)
  assert_eq(
    f.format(en, @spec.MsgValue::Float(0.25), Map([("style", "percent")])),
    "25%",
  )
}
