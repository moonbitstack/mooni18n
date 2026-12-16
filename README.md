# mooni18n

Zero-I/O internationalisation and localisation library for MoonBit (`moonucd`): BCP 47 locale parsing and `Accept-Language` negotiation, CLDR cardinal/ordinal plural rules, ICU MessageFormat, Project Fluent `.ftl`, and GNU `gettext` `.po` catalogs.

## Packages

| Package | Responsibility |
| :---: | :--- |
| `spec` | `Locale` (BCP 47), `negotiate_locale`, `PluralCategory`, `Catalog` trait, `MapCatalog`, `FormatterRegistry` |
| `plural` | CLDR cardinal & ordinal rules (`en`, `zh`, `ja`, `ko`, `fr`, `de`, `ru`, `pl`, `ar`, `cs`, `cy`) |
| `msg` | `format_icu`, `parse_po`, `parse_ftl` |
| `laws` | Formally proved CLDR & negotiation bounds (`moon prove`) |

## Quick Start

```mbt
test "readme quick start" {
  let en = @mooni18n.Locale::parse("en-gb")
  assert_eq(en.to_tag(), "en-GB")
  assert_eq(@mooni18n.cardinal(en, 2).as_str(), "other")
}
```

## Consistency

| Component | Reference | Error |
| :---: | :---: | :---: |
| CLDR cardinal & ordinal rules | Python CLDR reference vectors (`en`/`ru`/`ar`/`fr`/`zh`) | Exact |

## Licence

## Conformance

CLDR plural rules, BCP 47 locale negotiation, and ICU/Fluent/PO catalog laws are verified across all 4 backends (`wasm`, `wasm-gc`, `js`, `native`) and proven in `src/laws` via `moon prove` in the `conformance` CI job.

## Licence

Apache-2.0. See [LICENSE](LICENSE).
