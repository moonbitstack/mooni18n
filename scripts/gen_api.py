"""Write docs/api.html from each package's interface file and the `///`
comments in its sources. Usage: python3 scripts/gen_api.py, from the repository
root. Deterministic: LF endings, no timestamps; CI re-runs it and checks that
docs/api.html does not change."""

import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "api.html"
TEMPLATE = ROOT / "docs" / "api.template.html"

PACKAGES = [
    (
        "mooni18n",
        "src",
        "ROOT",
        "Zero-I/O internationalisation for MoonBit. Re-exports the `spec`, `plural` and `msg` surface, so most programs import only `moonbitstack/mooni18n`.\n\nAlso re-exports `fmt` and provides `@moonknob` `I18nConfig`, `pseudo_localize`, and `translate`.",
    ),
    (
        "spec",
        "src/spec",
        "SPEC",
        "Core types: `Locale` for BCP 47 tags, `PluralCategory` for the six CLDR categories, the open `Catalog` contract, the in-memory `MapCatalog`, and the `FormatterRegistry`.\n\nAlso includes `MsgValue`, `MsgPart`, `Formatter`, `Formattable`, `CatalogChain`, `Bundle`, and RFC 4647 `negotiate_with`.",
    ),
    (
        "plural",
        "src/plural",
        "PLURAL",
        "Integer plural classification. `cardinal` covers Arabic, Czech, Welsh, German, English, French, Polish, Russian and the East Asian languages; `ordinal` covers English and French.\n\nAlso provides full 7-operand `PluralOperands` and CLDR `plural_range`.",
    ),
    (
        "fmt",
        "src/fmt",
        "FMT",
        "CLDR locale-aware formatters: `NumberFormat` (Western and Indian grouping, numbering systems, percent, compact, ISO 4217 currency and accounting), `ListFormat`, `DisplayNames`, `RelativeTimeFormat`, and `UnitFormat`.",
    ),
    (
        "msg",
        "src/msg",
        "MSG",
        "Message formatting and catalog parsing: ICU-style plural branches and named arguments, GNU gettext `.po` entries, and Project Fluent `.ftl` lines.\n\nAlso includes pre-compiled `CompiledMessage`, Unicode LDML 45+ MessageFormat 2.0, `Plural-Forms` evaluation, and zero-copy binary `.mo` catalogs.",
    ),
    (
        "codegen",
        "src/codegen",
        "CODEGEN",
        "Compile-time `#i18n.msg` cross-locale key, placeholder, and plural alignment validator and typed `.g.mbt` generator built on pure 4-target `moonast` packages.",
    ),
    (
        "laws",
        "src/laws",
        "PROVE",
        "Small functions with `where` clauses checked by `moon prove`: modulo bounds, clamped quality weights, fallback indexes and monotonic catalog growth.\n\nAlso proves CLDR parent fallback termination, `.mo` slice bounds, and non-negative plural operands.",
    ),
]

VARIANT_NOTES = {
    "PluralCategory.Zero": "no items at all",
    "PluralCategory.One": "exactly one item",
    "PluralCategory.Two": "a pair",
    "PluralCategory.Few": "a small handful",
    "PluralCategory.Many": "a larger group",
    "PluralCategory.Other": "the default category",
    "Refused.InvalidLocale": "the tag is empty or malformed",
    "Refused.ParseError": "a parser refused its input",
    "Refused.MissingKey": "a catalog lookup found no message",
    "MissingPolicy.Fallback": "try the root `und` locale before falling back to the key",
    "MissingPolicy.ReturnKey": "return the raw lookup key unchanged",
    "MissingPolicy.Pseudo": "return pseudo-localised text highlighting untranslated strings",
    "MissingPolicy.Raise": "raise `Refused::MissingKey`",
    "PseudoMode.Accented": "diacritic Latin substitution with ~35% length padding",
    "PseudoMode.BiDi": "RTL override wrapping for bidirectional layout checks",
    "NegotiateStrategy.Lookup": "RFC 4647 §3.4 single best match via CLDR parent chains",
    "NegotiateStrategy.BasicFiltering": "RFC 4647 §3.3.1 prefix filtering",
    "NegotiateStrategy.ExtendedFiltering": "RFC 4647 §3.3.2 wildcard subtag filtering",
    "MsgPart.Text": "literal unisolated text segment",
    "MsgPart.Isolated": "interpolated value eligible for UAX #9 FSI…PDI isolation",
    "MsgPart.MarkupOpen": "opening rich-UI markup event",
    "MsgPart.MarkupClose": "closing rich-UI markup event",
    "MsgValue.Str": "plain string value",
    "MsgValue.Int": "64-bit signed integer value",
    "MsgValue.Float": "IEEE-754 double value",
    "MsgValue.Decimal": "exact decimal string preserving trailing zeros",
    "MsgValue.Bool": "boolean value",
    "MsgValue.EpochNs": "UTC epoch timestamp in nanoseconds",
    "MsgValue.List": "ordered list of typed message values",
    "MsgValue.Custom": "user-defined `Formattable` value",
    "NumberStyle.Decimal": "standard decimal formatting",
    "NumberStyle.Percent": "percentage multiplied by 100 with localised `%`",
    "NumberStyle.Currency": "ISO 4217 currency code with locale minor digits and symbol",
    "Notation.Standard": "full expanded digits",
    "Notation.CompactShort": "short compact scale (`1.2M`, `1.2万`)",
    "Notation.CompactLong": "long compact scale (`1.2 million`)",
    "CurrencySign.Standard": "leading minus sign for negatives",
    "CurrencySign.Accounting": "accounting parentheses for negatives where used by the locale",
    "CurrencyDisplay.Symbol": "standard localised currency symbol",
    "CurrencyDisplay.NarrowSymbol": "narrowest currency symbol",
    "CurrencyDisplay.Code": "three-letter ISO 4217 currency code",
    "ListType.And": "conjunction list (`A, B, and C`)",
    "ListType.Or": "disjunction list (`A, B, or C`)",
    "ListType.Unit": "unit list (`A, B, C`)",
    "ListStyle.Long": "full wording",
    "ListStyle.Short": "abbreviated wording",
    "ListStyle.Narrow": "most compact wording",
    "DisplayNameKind.Language": "BCP 47 language code",
    "DisplayNameKind.Region": "ISO 3166 / UN M.49 region code",
    "DisplayNameKind.Script": "ISO 15924 script code",
    "DisplayNameKind.Currency": "ISO 4217 currency code",
    "NumericMode.Always": "always render a numeric offset (`1 day ago`, `1天前`)",
    "NumericMode.Auto": "use natural words when available (`yesterday`, `昨天`)",
}

TRAIT_METHOD_DOCS = {
    "Catalog.lookup": "Return the plain message stored under `key` for `locale`, or `None` when no entry matches.",
    "Catalog.lookup_plural": "Return the plural message stored under `key` for `locale` and one `PluralCategory`, or `None`.",
    "Catalog.lookup_context": "Return the context-qualified message stored under `ctx` and `key` for `locale`, defaulting to `lookup(locale, \"<ctx>\\u{0004}<key>\")`.",
    "Catalog.lookup_attr": "Return the Fluent attribute message stored under `key` and `attr` for `locale`, defaulting to `lookup(locale, \"<key>.<attr>\")`.",
    "Formattable.format_value": "Format this custom domain value as a localised string for `locale`.",
    "Formatter.format": "Format a typed `MsgValue` for `locale` with string key-value options.",
}

DECL = re.compile(
    r"^\s*(?:pub(?:\((?:all|open)\))?\s+)?(?:fn\s+([A-Za-z_]\w*::[A-Za-z_]\w*|[A-Za-z_]\w*)(?:\[[^\]]*\])?\s*\(|let\s+([A-Za-z_]\w*)\s*:|(struct|enum|suberror|trait)\s+([A-Za-z_]\w*))"
)


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def anchor(pkg, name):
    return f"api-{pkg}-{slug(name)}"


def item_anchor(pkg, name):
    return f"{pkg}-{slug(name)}"


def parse_docs(folder):
    """Map declaration names to the doc comment directly above them."""
    docs = {}
    for path in sorted((ROOT / folder).glob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        pending = []
        for raw in path.read_text(encoding="utf-8").splitlines():
            line = raw.rstrip()
            stripped = line.strip()
            if stripped == "///|":
                pending = []
                continue
            if stripped.startswith("///"):
                text = stripped[3:]
                if text.startswith(" "):
                    text = text[1:]
                pending.append(text)
                continue
            if stripped.startswith("#"):
                continue
            if stripped.startswith("priv "):
                pending = []
                continue
            match = DECL.match(line)
            if match:
                name = match.group(1) or match.group(2) or match.group(4)
                if pending:
                    docs[name] = "\n".join(pending).strip()
                pending = []
                continue
            if stripped:
                pending = []
    return docs


def parse_mbti(folder):
    """Parse one interface file into values, types, re-exports and impls."""
    lines = (ROOT / folder / "pkg.generated.mbti").read_text(encoding="utf-8").splitlines()
    values = []
    types = []
    reexports = []
    impls = {}
    derives = []
    block = None
    for raw in lines:
        line = raw.rstrip()
        s = line.strip()
        if not s or s.startswith("//"):
            continue
        if s.startswith("#alias(") or s.startswith("#callsite("):
            continue
        m = re.match(r"#derive\((.*)\)$", s)
        if m:
            derives = [part.strip().split(".")[-1] for part in m.group(1).split(",")]
            continue
        if block is not None:
            if s == "}":
                block["sig_lines"].append(line)
                types.append(block)
                block = None
            else:
                block["members"].append(s)
                block["sig_lines"].append(line)
            continue
        m = re.match(r"pub using @(\w+)\s*\{(.*)\}", s)
        if m:
            source = m.group(1)
            body = m.group(2).strip()
            parts = [p.strip() for p in re.split(r",\s*(?=(?:type|trait)\s|\w)", body) if p.strip()]
            for part in parts:
                kind = "value"
                name = part
                km = re.match(r"(type|trait)\s+(\w+)", part)
                if km:
                    kind = km.group(1)
                    name = km.group(2)
                reexports.append({"kind": kind, "name": name, "source": source})
            continue
        m = re.match(r"type\s+(\w+)$", s)
        if m:
            types.append(
                {
                    "kind": "type",
                    "name": m.group(1),
                    "members": [],
                    "sig_lines": [line],
                    "derives": derives,
                    "methods": [],
                    "impls": [],
                }
            )
            derives = []
            continue
        m = re.match(r"pub(?:\((all|open)\))?\s+(struct|enum|suberror|trait)\s+(\w+)\s*\{?$", s)
        if m:
            kind = m.group(2)
            name = m.group(3)
            if s.endswith("{"):
                block = {
                    "kind": kind,
                    "name": name,
                    "members": [],
                    "sig_lines": [line],
                    "derives": derives,
                    "methods": [],
                    "impls": [],
                }
            else:
                types.append(
                    {
                        "kind": kind,
                        "name": name,
                        "members": [],
                        "sig_lines": [line],
                        "derives": derives,
                        "methods": [],
                        "impls": [],
                    }
                )
            derives = []
            continue
        derives = []
        m = re.match(r"pub fn (\w+)::(\w+)\(", s)
        if m:
            owner = m.group(1)
            entry = {"kind": "method", "name": f"{owner}::{m.group(2)}", "sig": s, "owner": owner}
            existing = next((t for t in types if t["name"] == owner), None)
            if existing is not None:
                existing["methods"].append(entry)
            else:
                values.append(entry)
            continue
        m = re.match(r"pub fn (\w+)", s)
        if m:
            values.append({"kind": "fn", "name": m.group(1), "sig": s})
            continue
        m = re.match(r"pub let (\w+)\s*:", s)
        if m:
            values.append({"kind": "let", "name": m.group(1), "sig": s})
            continue
        m = re.match(r"pub impl (?:@\w+\.)?(\w+) for (\w+)", s)
        if m:
            impls.setdefault(m.group(2), []).append(m.group(1))
            continue
    for t in types:
        t["impls"] = impls.get(t["name"], [])
    return values, types, reexports


def inline_code(text):
    escaped = html.escape(text, quote=False)
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)


def prose(text):
    if not text:
        return ""
    chunks = [c.strip() for c in re.split(r"\n\s*\n", text.strip()) if c.strip()]
    out = []
    for chunk in chunks:
        joined = re.sub(r"\s*\n\s*", " ", chunk)
        out.append(f"<p>{inline_code(joined)}</p>")
    return "".join(out)


def signature(lines):
    text = "\n".join(lines)
    escaped = html.escape(text, quote=False)
    escaped = re.sub(
        r"^(pub(?:\((?:all|open)\))?\s+(?:fn|let|struct|enum|suberror|trait|using)|type(?=\s))",
        r'<span class="kw">\1</span>',
        escaped,
    )
    escaped = re.sub(
        r"^(#derive\([^)]*\))",
        r'<span class="kw">\1</span>',
        escaped,
    )
    escaped = escaped.replace(" -&gt; ", ' <span class="kw">-&gt;</span> ')
    return escaped


def render(check=False):
    nav = []
    body = []
    global_docs = {}
    package_docs = {}
    package_data = []
    for pkg, folder, code, intro in PACKAGES:
        docs = parse_docs(folder)
        package_docs[pkg] = docs
        for key, value in docs.items():
            global_docs.setdefault(key, value)
        values, types, reexports = parse_mbti(folder)
        package_data.append((pkg, folder, code, intro, docs, values, types, reexports))

    all_names = {}
    for pkg, folder, code, intro, docs, values, types, reexports in package_data:
        full = "moonbitstack/mooni18n" if pkg == "mooni18n" else f"moonbitstack/mooni18n/{pkg}"
        top_items = []
        for value in values:
            if value["kind"] in ("fn", "let"):
                top_items.append((value["name"], value["name"]))
        for t in types:
            top_items.append((t["name"], t["name"]))
        for reexport in reexports:
            if reexport["kind"] != "value":
                top_items.append((f'{reexport["kind"]} {reexport["name"]}', reexport["name"]))
        nav.append(f'      <div class="api-group"><a href="#pkg-{pkg}">{pkg}<small>{len(top_items)} items</small></a><ul>')
        for label, target in top_items:
            if reexport_kind(target, reexports):
                nav.append(f'        <li><a href="#pkg-{pkg}">{html.escape(label)}</a></li>')
            else:
                nav.append(f'        <li><a href="#{anchor(pkg, target)}">{html.escape(label)}</a></li>')
            all_names.setdefault(pkg, set()).add(target)
        nav.append("      </ul></div>")

        body.append(f'    <section class="api-pkg" id="pkg-{pkg}">')
        body.append(
            f'      <div class="api-pkg-head"><span class="route-code">{code}</span><h2>{pkg}</h2><code>{full}</code><a class="pkg-anchor" href="#pkg-{pkg}" aria-label="Permalink to {pkg} package">#</a></div>'
        )
        for para in intro.split("\n\n"):
            body.append(f'      <p class="api-pkg-intro">{inline_code(para)}</p>')

        rendered = set()
        for value in values:
            if value["kind"] not in ("fn", "let"):
                continue
            doc = docs.get(value["name"]) or global_docs.get(value["name"], "")
            if not doc:
                raise SystemExit(f"{pkg}: no docs for value {value['name']}")
            body.append(f'      <div class="api-entry" id="{anchor(pkg, value["name"])}">')
            body.append(
                f'        <h3><span class="api-kind">{value["kind"]}</span>{html.escape(value["name"])}<a class="entry-anchor" href="#{anchor(pkg, value["name"])}" aria-label="Permalink to {html.escape(value["name"])}">#</a></h3>'
            )
            body.append(f'        <pre class="sig">{signature([value["sig"]])}</pre>')
            body.append(f'        <div class="api-doc">{prose(doc)}</div>')
            body.append("      </div>")
            rendered.add(value["name"])

        if reexports:
            body.append('      <div class="api-entry">')
            body.append('        <h3><span class="api-kind">reexports</span>Re-exported items</h3>')
            body.append('        <ul class="reexports">')
            for item in reexports:
                kind = item["kind"]
                name = item["name"]
                doc = package_docs.get(item["source"], {}).get(name) or global_docs.get(name, "")
                first = doc.split("\n\n")[0].replace("\n", " ") if doc else ""
                doc_html = f"<small>{inline_code(first)}</small>" if first else ""
                body.append(
                    f'          <li><code>{kind} {html.escape(name)}</code>{doc_html}</li>'
                )
                rendered.add(name)
            body.append("        </ul>")
            body.append(
                '        <div class="api-doc"><p>These names are imported from the source packages listed in the interface file and are available under the facade package.</p></div>'
            )
            body.append("      </div>")

        for t in types:
            name = t["name"]
            doc = docs.get(name, "")
            if not doc:
                raise SystemExit(f"{pkg}: no docs for type {name}")
            body.append(f'      <div class="api-entry" id="{anchor(pkg, name)}">')
            body.append(
                f'        <h3><span class="api-kind">{t["kind"]}</span>{html.escape(name)}<a class="entry-anchor" href="#{anchor(pkg, name)}" aria-label="Permalink to {html.escape(name)}">#</a></h3>'
            )
            body.append(f'        <div class="api-doc">{prose(doc)}</div>')
            body.append(f'        <pre class="sig">{signature(t["sig_lines"])}</pre>')
            if t["derives"]:
                listed = ", ".join("<code>" + html.escape(d) + "</code>" for d in t["derives"])
                body.append(f'        <div class="api-doc"><p>Derives: {listed}.</p></div>')
            if t["impls"]:
                listed = ", ".join("<code>" + html.escape(i) + "</code>" for i in t["impls"])
                body.append(f'        <div class="api-doc"><p>Implements: {listed}.</p></div>')
            notes = []
            for member in t["members"]:
                m = re.match(r"([A-Z]\w*)", member)
                if not m:
                    continue
                vname = m.group(1)
                note = VARIANT_NOTES.get(f"{name}.{vname}")
                if note:
                    notes.append(f"<li>{html.escape(vname)}<small>{inline_code(note)}</small></li>")
            if notes:
                body.append(f'        <ul class="variants">{"".join(notes)}</ul>')
            for method in t["methods"]:
                mdoc = docs.get(method["name"]) or TRAIT_METHOD_DOCS.get(method["name"], "")
                if not mdoc:
                    raise SystemExit(f"{pkg}: no docs for method {method['name']}")
                body.append(f'        <div class="member" id="{anchor(pkg, method["name"])}">')
                body.append(f'          <pre class="sig">{signature([method["sig"]])}</pre>')
                body.append(f'          <div class="api-doc">{prose(mdoc)}</div>')
                body.append("        </div>")
                rendered.add(method["name"])
            if t["kind"] == "trait":
                for member in t["members"]:
                    matched = re.match(r"fn (\w+)\((.*)$", member)
                    if not matched:
                        continue
                    mname = f"{name}.{matched.group(1)}"
                    mdoc = TRAIT_METHOD_DOCS.get(mname, "")
                    if not mdoc:
                        raise SystemExit(f"{pkg}: no docs for trait method {mname}")
                    body.append(f'        <div class="member" id="{anchor(pkg, matched.group(1))}">')
                    body.append(
                        f'          <pre class="sig"><span class="kw">fn</span> {html.escape(matched.group(1))}({html.escape(matched.group(2))}</pre>'
                    )
                    body.append(f'          <div class="api-doc">{prose(mdoc)}</div>')
                    body.append("        </div>")
                    rendered.add(matched.group(1))
            body.append("      </div>")
            rendered.add(name)

        # Every public name in the interface file must be on the page.
        mbti_text = (ROOT / folder / "pkg.generated.mbti").read_text(encoding="utf-8")
        declared = set()
        for line in mbti_text.splitlines():
            s = line.strip()
            m = re.match(
                r"(?:pub(?:\((?:all|open)\))?\s+)?(?:fn|let|struct|enum|suberror|trait|type)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)",
                s,
            )
            if m and not s.startswith("typealias"):
                declared.add(m.group(1))
            m = re.match(r"pub using @\w+\s*\{(.*)\}", s)
            if m:
                for part in re.split(r",\s*(?=(?:type|trait)\s|\w)", m.group(1).strip()):
                    part = part.strip()
                    if not part:
                        continue
                    km = re.match(r"(?:type|trait)\s+(\w+)", part)
                    declared.add(km.group(1) if km else part)
        missing = sorted(name for name in declared if name not in rendered)
        if missing:
            raise SystemExit(f"{pkg}: API page leaves out {', '.join(missing)}")
        body.append("    </section>")

    template = TEMPLATE.read_text(encoding="utf-8")
    if "<!-- api-nav -->" not in template or "<!-- api-body -->" not in template:
        raise SystemExit("docs/api.template.html lost its placeholders")
    page = template.replace("<!-- api-nav -->", "\n".join(nav)).replace(
        "<!-- api-body -->", "\n".join(body)
    )
    page = page.replace("\r\n", "\n")
    if check:
        current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if current != page:
            raise SystemExit("docs/api.html is out of date: run python3 scripts/gen_api.py")
        print(f"{OUT.relative_to(ROOT)} is up to date ({len(package_data)} packages)")
        return
    OUT.write_text(page, encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)} ({len(package_data)} packages)")


def reexport_kind(name, reexports):
    return any(item["name"] == name and item["kind"] != "value" for item in reexports)


if __name__ == "__main__":
    try:
        render(check="--check" in sys.argv[1:])
    except BrokenPipeError:
        sys.exit(1)
