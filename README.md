<div align="center">

<img src="docs/assets/logo.svg" alt="mooni18n logo — four book spines spelling i18n" width="88" height="88">

# mooni18n

**Wayfinding for text in MoonBit.**<br>
BCP 47 locale negotiation, CLDR plural rules and formatters, ICU MF1 &amp; MF2, Project Fluent, gettext PO/MO catalogs, pseudo-localisation, and `#i18n.msg` compile-time checks.<br>
Zero file I/O, zero network I/O, four targets: `wasm`, `wasm-gc`, `js` and `native`.

</div>

<p align="center">
<a href="https://moonbitstack.github.io/mooni18n/">Home</a> &nbsp;&middot;&nbsp;
<a href="https://moonbitstack.github.io/mooni18n/guide.html">Guide</a> &nbsp;&middot;&nbsp;
<a href="https://moonbitstack.github.io/mooni18n/api.html">API</a> &nbsp;&middot;&nbsp;
<a href="https://mooncakes.io/docs/moonbitstack/mooni18n">mooncakes</a>
</p>

---

## Install

```bash
moon add moonbitstack/mooni18n
```

Core packages depend only on `moonucd` and `moonknob`; `moonbitstack/mooni18n/codegen` additionally imports pure 4-target `moonast` packages (`attr`, `quote`, `gen`, `derive`).

## Quick start

```mbt
test "readme quick start" {
  let en = @mooni18n.Locale::parse("en-GB")
  let zh = @mooni18n.Locale::parse("zh-Hans")
  let picked = @mooni18n.negotiate_locale(
    "zh-CN;q=0.9, en;q=0.8",
    [en, zh][:],
    en,
  )
  assert_eq(picked.to_tag(), "zh-Hans")
  assert_eq(@mooni18n.cardinal(en, 3).as_str(), "other")
  assert_eq(@mooni18n.cardinal_decimal(en, "1.0").as_str(), "other")
  let message = @mooni18n.format_icu(
    en,
    "Hi {name}, {count, plural, one{# item} other{# items}}.",
    Map([("name", "Leo")]),
    count=2,
  )
  assert_eq(message, "Hi Leo, 2 items.")
  let mf2 = @mooni18n.format_mf2(
    @mooni18n.Locale::parse("en-US"),
    ".input {$n :number}\n{{Total: {#b}{$n}{/b}}}",
    Map([("n", @mooni18n.MsgValue::Int(1234L))]),
  )
  assert_eq(mf2, "Total: 1,234")
  let catalog = @mooni18n.parse_po(zh, "msgid \"hello\"\nmsgstr \"你好\"\n")
  assert_eq(@mooni18n.Catalog::lookup(catalog, zh, "hello"), Some("你好"))
}
```

## What it does

- **Locale tags & CLDR hierarchy.** `Locale::parse` reads BCP 47 tags including `-u-` (`calendar`, `numbering_system`, `hour_cycle`, `collation`), `-t-`, and `-x-` extensions; `canonicalize`, `maximize`, `minimize`, and `fallback_chain` apply CLDR aliases, `LikelySubtags`, and non-truncating `ParentLocales` (`zh-Hant-HK -> zh-Hant -> und`, never falling back to Simplified `zh`).
- **Accept-Language & RFC 4647.** `negotiate_locale` and `negotiate_with` support `Lookup`, `BasicFiltering`, and `ExtendedFiltering` with `q`-weight ordering and wildcard matching.
- **7-operand plural rules & ranges.** `PluralOperands`, `cardinal_operands`, `ordinal_operands`, and `plural_range` evaluate CLDR v46 cardinal, ordinal, decimal (`"1"` vs `"1.0"`), compact exponent (`"1e6"`), and range rules.
- **CLDR formatters.** `NumberFormat` (Western & Indian grouping, numbering systems, percent, compact `1.2万`/`1.2M`, ISO 4217 currency & accounting), `ListFormat`, `DisplayNames`, `RelativeTimeFormat`, and `UnitFormat` implement the open `Formatter` trait.
- **Four message engines.** Pre-compiled `CompiledMessage` for ICU MF1 & Unicode LDML 45+ ICU MessageFormat 2.0 (`.input`, `.local`, multi-selector `.match`, `{#markup}` -> `Array[MsgPart]`), Project Fluent `.ftl` (parameterised terms `-brand(case: ...)`, `.attribute`, UAX #9 `FSI`…`PDI` isolation), GNU `.po` (`Plural-Forms` C-expression AST, `pgettext`/`npgettext`/`dgettext`), and zero-copy binary `.mo` (`MoCatalog::from_bytes`, LE/BE, O(log N) search).
- **Layering, pseudo-localisation & `#i18n.msg`.** `CatalogChain` & `Bundle` layer overrides and domains; `@moonknob`-merged `I18nConfig` and `pseudo_localize` audit missing strings without breaking `{placeholders}`; `mooni18n/codegen` validates cross-locale keys, placeholders, and plural branches at compile time.

## Packages

| Package | Route | Responsibility |
| :--: | :--: | :--- |
| `moonbitstack/mooni18n` | root | Facade re-exporting public types/functions plus `I18nConfig`, `pseudo_localize`, and `translate`. |
| `moonbitstack/mooni18n/spec` | spec | `Locale`, `PluralCategory`, `MsgValue`, `MsgPart`, `Catalog`, `Formatter`, `Formattable`, `MapCatalog`, `CatalogChain`, `Bundle`, `negotiate_locale`, `negotiate_with`. |
| `moonbitstack/mooni18n/plural` | plural | `PluralOperands`, `cardinal`, `cardinal_operands`, `ordinal`, `ordinal_operands`, `plural_range`. |
| `moonbitstack/mooni18n/fmt` | fmt | `NumberFormat`, `ListFormat`, `DisplayNames`, `RelativeTimeFormat`, `UnitFormat`. |
| `moonbitstack/mooni18n/msg` | msg | `CompiledMessage`, ICU MF1, LDML 45+ MF2, Fluent `.ftl`, gettext `.po` & zero-copy `.mo`. |
| `moonbitstack/mooni18n/codegen` | codegen | Compile-time `#i18n.msg` alignment checker and typed `.g.mbt` generator. |
| `moonbitstack/mooni18n/laws` | prove | Eight Z3-proved bounds and termination invariants checked by `moon prove`. |

## At a glance

| API | Signature | Purpose |
| :--: | :--: | :--- |
| `Locale::parse` | `(String) -> Locale raise Refused` | Parse and canonicalise a BCP 47 tag with extensions. |
| `negotiate_with` | `(String, ArrayView[Locale], Locale, strategy? : NegotiateStrategy) -> Array[Locale]` | RFC 4647 Lookup, BasicFiltering, or ExtendedFiltering negotiation. |
| `cardinal_decimal` | `(Locale, StringView) -> PluralCategory raise Refused` | CLDR 7-operand plural category preserving trailing zeros and exponents. |
| `format_mf2_parts` | `(Locale, StringView, Map[String, MsgValue], registry? : FormatterRegistry) -> Array[MsgPart] raise Refused` | Evaluate LDML 45+ MF2 into structured UI parts. |
| `MoCatalog::from_bytes` | `(BytesView) -> MoCatalog raise Refused` | Zero-copy LE/BE GNU gettext `.mo` catalog with bounds validation. |
| `NumberFormat::new` | `(Locale, ...) -> NumberFormat` | Locale-aware decimal, percent, compact, and ISO 4217 currency formatter. |
| `pseudo_localize` | `(StringView, mode? : PseudoMode) -> String` | Accented or BiDi pseudo-localisation preserving `{placeholder}` tokens. |

## Documentation

- [Home](https://moonbitstack.github.io/mooni18n/) — overview and the live departure board.
- [Guide](https://moonbitstack.github.io/mooni18n/guide.html) — seven stops from a tag to a formatted catalog entry, with real output.
- [API reference](https://moonbitstack.github.io/mooni18n/api.html) — every public item across all seven packages.
- [Workbench](https://moonbitstack.github.io/mooni18n/workbench.html) — the compiled library running in the browser.
- [mooncakes](https://mooncakes.io/docs/moonbitstack/mooni18n) — the published package.

## Conformance

CI verifies all targets on `ubuntu-26.04`, `macos-26`, and `windows-2025`, and runs a parallel `conformance` job covering `moon prove src/laws` formal invariants (8/8 Z3 theorems).

## License

Apache-2.0. See [LICENSE](LICENSE).
