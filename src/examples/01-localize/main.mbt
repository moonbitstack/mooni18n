///|
fn main {
  let en = try! @mooni18n.Locale::parse("en-GB")
  let zh = try! @mooni18n.Locale::parse("zh-Hans")
  let loc = @mooni18n.negotiate_locale(
    "zh-CN;q=0.9, en-GB;q=0.8",
    [en, zh][:],
    en,
  )
  let out = @mooni18n.format_icu(
    en,
    "Found {count, plural, one{# file} other{# files}}",
    Map([]),
    count=Some(2),
  )
  println("01-localize OK: loc=\{loc.to_tag()}, out=\{out}")
}
