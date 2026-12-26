---
name: mooni18n
description: Zero-I/O BCP 47 locale negotiation, CLDR 7-operand plural rules and formatters, ICU MF1/MF2, Project Fluent, gettext PO/MO catalogs, pseudo-localisation, and compile-time #i18n.msg checks for MoonBit.
---

# mooni18n

Use `moonbitstack/mooni18n` for zero-I/O BCP 47 parsing (`-u-`/`-t-`/`-x-`, `canonicalize`, `maximize`/`minimize`, non-truncating CLDR `fallback_chain`), RFC 4647 & `Accept-Language` negotiation, CLDR 7-operand plurals & `plural_range`, CLDR formatters (`NumberFormat`, `ListFormat`, `RelativeTimeFormat`, `DisplayNames`, `UnitFormat`), ICU MF1 & LDML 45+ MF2 (`format_mf2`, `format_mf2_parts`), Project Fluent (`parse_ftl`, `format_ftl`, `format_ftl_attr`), GNU gettext `.po` & zero-copy binary `.mo` (`MoCatalog::from_bytes`), layered `CatalogChain` / `Bundle`, `@moonknob` `I18nConfig` / `pseudo_localize`, and compile-time `#i18n.msg` validation (`moonbitstack/mooni18n/codegen`).

```mbt
test "skill i18n" {
  let ru = @mooni18n.Locale::parse("ru")
  let en = @mooni18n.Locale::parse("en-US")
  assert_eq(@mooni18n.cardinal(ru, 2).as_str(), "few")
  assert_eq(@mooni18n.cardinal_decimal(en, "1.0").as_str(), "other")
  let hk = @mooni18n.Locale::parse("zh-Hant-HK")
  assert_eq(hk.fallback_chain().map(fn(l) { l.to_tag() }), [
    "zh-Hant-HK", "zh-Hant", "und",
  ])
  let num = @mooni18n.NumberFormat::new(en, style=Currency("USD")).format_double(
    1234.56,
  )
  assert_eq(num, "$1,234.56")
  let mf2 = @mooni18n.format_mf2(
    en,
    ".input {$n :number}\n{{Count: {$n}}}",
    Map([("n", @mooni18n.MsgValue::Int(42L))]),
  )
  assert_eq(mf2, "Count: 42")
  let pseudo = @mooni18n.pseudo_localize("Hello {name}")
  assert_true(pseudo.contains("{name}"))
}
```
