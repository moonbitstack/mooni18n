---
name: mooni18n
description: Zero-I/O BCP 47 locale negotiation, CLDR plural rules, and ICU/Fluent/PO message catalogs for MoonBit.
---

# mooni18n

Use `moonbitstack/mooni18n` for BCP 47 tag parsing, `Accept-Language` negotiation, CLDR plurals, and message formatting.

```mbt
test "skill i18n" {
  let ru = @mooni18n.Locale::parse("ru")
  assert_eq(@mooni18n.cardinal(ru, 2).as_str(), "few")
}
```
