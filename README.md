<div align="center">

<img src="docs/assets/logo.svg" alt="mooni18n logo — four book spines spelling i18n" width="88" height="88">

# mooni18n

**Wayfinding for text in MoonBit.**<br>
BCP 47 locale negotiation, CLDR plural rules, and ICU, Fluent and gettext message catalogs.<br>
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

`mooni18n` depends only on `moonucd`.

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
  let message = @mooni18n.format_icu(
    en,
    "Hi {name}, {count, plural, one{# item} other{# items}}.",
    Map([("name", "Leo")]),
    count=2,
  )
  assert_eq(message, "Hi Leo, 2 items.")
  let catalog = @mooni18n.parse_po(zh, "msgid \"hello\"\nmsgstr \"你好\"\n")
  assert_eq(@mooni18n.Catalog::lookup(catalog, zh, "hello"), Some("你好"))
}
```

## What it does

- **Locale tags.** `Locale::parse` reads BCP 47 tags with hyphen or underscore separators and canonicalises case, script, region and variants. `Locale::to_tag` writes the canonical form back.
- **Accept-Language.** `negotiate_locale` weighs preferences by `q`, honours header order on ties, drops `q=0`, resolves `*`, and matches exact tag, then language and script, then language before returning the fallback.
- **Plural rules.** `cardinal` and `ordinal` classify integer counts into the six CLDR categories `zero`, `one`, `two`, `few`, `many`, `other` for the languages the rule table covers.
- **ICU-style messages.** `format_icu` replaces named arguments in `{name}`, `{ $name }`, `{ $"name" }` and `{$name}` spellings and resolves plural blocks with `#` as the count.
- **Message catalogs.** `parse_po` reads GNU gettext `.po` entries, `parse_ftl` reads Project Fluent `.ftl` lines, and both return a `MapCatalog`. The `Catalog` trait keeps the contract open for other backends.
- **Own catalogs and formatters.** `MapCatalog::insert` and `MapCatalog::insert_plural` populate entries directly; `FormatterRegistry` registers named `(String) -> String` formatting functions.

## Packages

| Package | Route | Responsibility |
| :--: | :--: | :--- |
| `moonbitstack/mooni18n` | root | Facade that re-exports the public surface. |
| `moonbitstack/mooni18n/spec` | spec | `Locale`, `PluralCategory`, `Catalog`, `MapCatalog`, `FormatterRegistry`, `negotiate_locale`. |
| `moonbitstack/mooni18n/plural` | plural | `cardinal` and `ordinal` CLDR rules. |
| `moonbitstack/mooni18n/msg` | msg | `format_icu`, `parse_po`, `parse_ftl`. |
| `moonbitstack/mooni18n/laws` | prove | Formally checked bounds for modulo, quality weights, fallback indexes and catalog size. |

## At a glance

| API | Signature | Purpose |
| :--: | :--- | :--- |
| `Locale::parse` | `(String) -> Locale raise Refused` | Parse and canonicalise a BCP 47 tag. |
| `negotiate_locale` | `(String, ArrayView[Locale], Locale) -> Locale` | Pick the best supported locale for an `Accept-Language` header. |
| `cardinal` | `(Locale, Int32) -> PluralCategory` | CLDR cardinal category for an integer count. |
| `ordinal` | `(Locale, Int32) -> PluralCategory` | CLDR ordinal category for an integer count. |
| `format_icu` | `(Locale, String, Map[String, String], count? : Int32) -> String` | Format an ICU-style pattern with named arguments and a plural block. |
| `parse_po` | `(Locale, String) -> MapCatalog` | Parse GNU gettext `.po` text for a locale. |
| `parse_ftl` | `(Locale, String) -> MapCatalog` | Parse Project Fluent `.ftl` text for a locale. |

## Documentation

- [Home](https://moonbitstack.github.io/mooni18n/) — overview and the live departure board.
- [Guide](https://moonbitstack.github.io/mooni18n/guide.html) — seven stops from a tag to a formatted catalog entry, with real output.
- [API reference](https://moonbitstack.github.io/mooni18n/api.html) — every public item in the five packages.
- [Workbench](https://moonbitstack.github.io/mooni18n/workbench.html) — the compiled library running in the browser.
- [mooncakes](https://mooncakes.io/docs/moonbitstack/mooni18n) — the published package.

## Conformance

CI verifies all targets on `ubuntu-26.04`, `macos-26`, and `windows-2025`, and runs a parallel `conformance` job covering `moon prove src/laws` formal invariants.

## License

Apache-2.0. See [LICENSE](LICENSE).
