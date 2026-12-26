///|
test "format icu replaces every placeholder spelling" {
  let en = @spec.Locale::parse("en")
  let args : Map[String, String] = Map([("name", "Leo"), ("city", "Shanghai")])
  assert_eq(@msg.format_icu(en, "Hello {name}", args), "Hello Leo")
  assert_eq(@msg.format_icu(en, "Hello { $name }", args), "Hello Leo")
  assert_eq(@msg.format_icu(en, "Hello { $\"name\" }", args), "Hello Leo")
  assert_eq(
    @msg.format_icu(en, "Hello {$name} from {city}", args),
    "Hello Leo from Shanghai",
  )
  assert_eq(@msg.format_icu(en, "No args", args), "No args")
  assert_eq(@msg.format_icu(en, "Keep {missing}", args), "Keep {missing}")
}

///|
test "format icu chooses plural branches per locale and count" {
  let en = @spec.Locale::parse("en")
  let ru = @spec.Locale::parse("ru")
  let ar = @spec.Locale::parse("ar")
  let pattern = "Found {count, plural, zero{no files} one{# file} two{# files} few{# files} many{# files} other{# files}}"
  assert_eq(@msg.format_icu(en, pattern, Map([]), count=0), "Found 0 files")
  assert_eq(@msg.format_icu(en, pattern, Map([]), count=1), "Found 1 file")
  assert_eq(@msg.format_icu(ru, pattern, Map([]), count=2), "Found 2 files")
  assert_eq(@msg.format_icu(ar, pattern, Map([]), count=0), "Found no files")
  assert_eq(@msg.format_icu(ar, pattern, Map([]), count=2), "Found 2 files")
  assert_eq(@msg.format_icu(ar, pattern, Map([]), count=11), "Found 11 files")
  assert_eq(@msg.format_icu(ar, pattern, Map([]), count=100), "Found 100 files")
  let without_count = @msg.format_icu(
    en,
    "Found {count, plural, one{# file} other{# files}}",
    Map([]),
  )
  assert_eq(without_count, "Found {count, plural, one{# file} other{# files}}")
  let with_args = @msg.format_icu(
    en,
    "Hi {name}, {n, plural, one{# box} other{# boxes}} for {city}",
    Map([("name", "Leo"), ("city", "Paris")]),
    count=4,
  )
  assert_eq(with_args, "Hi Leo, 4 boxes for Paris")
}

///|
test "format icu plural without other branch yields empty and prefers exact branch" {
  let en = @spec.Locale::parse("en")
  let fr = @spec.Locale::parse("fr")
  assert_eq(
    @msg.format_icu(en, "Only {count, plural, one{one}}", Map([]), count=2),
    "Only ",
  )
  assert_eq(
    @msg.format_icu(
      fr,
      "Count {count, plural, one{une} other{autres}}",
      Map([]),
      count=0,
    ),
    "Count une",
  )
  assert_eq(
    @msg.format_icu(
      fr,
      "Count {count, plural, one{une} other{autres}}",
      Map([]),
      count=5,
    ),
    "Count autres",
  )
}

///|
test "compiled icu supports escaping, offset, skeletons, and parts" {
  let en = @spec.Locale::parse("en-US")
  let de = @spec.Locale::parse("de-DE")
  let cm = @msg.CompiledMessage::compile_icu(
    "It''s '{literal}' — {ratio, number, percent} at {price, number, ::currency/EUR}",
  )
  assert_eq(cm.placeholders(), ["ratio", "price"])
  let args : Map[String, @spec.MsgValue] = Map([
    ("ratio", Float(0.75)),
    ("price", Float(12.5)),
  ])
  assert_eq(cm.format(en, args), "It's {literal} — 75% at €12.50")
  assert_eq(
    cm.format(de, args),
    "It's {literal} — 75\u{00a0}% at 12,50\u{00a0}€",
  )
  let party = @msg.CompiledMessage::compile_icu(
    "{n, plural, offset:1 =0{Nobody} =1{Only {host}} one{{host} and # other} other{{host} and # others}}",
  )
  assert_eq(
    party.format(en, Map([("n", Int(3L)), ("host", Str("Leo"))])),
    "Leo and 2 others",
  )
}

///|
test "mf2 LDML 45+ declarations, multi-selector specificity, markup, and errors" {
  let en = @spec.Locale::parse("en-US")
  let de = @spec.Locale::parse("de-DE")
  // .input, .local, :number, markup parts
  let src =
    #|.input {$count :number}
    #|.local $label = {|items|}
    #|{{You have {#strong}{$count}{/strong} {$label}.}}
  let parts = @msg.format_mf2_parts(en, src[:], Map([("count", Int(1234L))]))
  assert_eq(parts, [
    Text("You have "),
    MarkupOpen(name="strong", options=[]),
    Isolated("1,234"),
    MarkupClose(name="strong"),
    Text(" "),
    Isolated("items"),
    Text("."),
  ])
  assert_eq(
    @msg.format_mf2(de, src[:], Map([("count", Int(1234L))])),
    "You have 1.234 items.",
  )
  // Multi-selector .match specificity: exact > category > *, independent of source order
  let match_src =
    #|.input {$count :number}
    #|.match $gender $count
    #|* * {{Fallback {$count}}}
    #|female other {{She has {$count} items}}
    #|female one {{She has 1 item}}
    #|female 0 {{She has nothing}}
  assert_eq(
    @msg.format_mf2(
      en,
      match_src[:],
      Map([("gender", Str("female")), ("count", Int(0L))]),
    ),
    "She has nothing",
  )
  assert_eq(
    @msg.format_mf2(
      en,
      match_src[:],
      Map([("gender", Str("female")), ("count", Int(1L))]),
    ),
    "She has 1 item",
  )
  assert_eq(
    @msg.format_mf2(
      en,
      match_src[:],
      Map([("gender", Str("female")), ("count", Int(5L))]),
    ),
    "She has 5 items",
  )
  assert_eq(
    @msg.format_mf2(
      en,
      match_src[:],
      Map([("gender", Str("other")), ("count", Int(5L))]),
    ),
    "Fallback 5",
  )
  // u:dir and u:locale
  assert_eq(
    @msg.format_mf2(
      en,
      "User: {$u :string u:dir=ltr}",
      Map([("u", Str("Leo"))]),
    ),
    "User: \u{2066}Leo\u{2069}",
  )
  assert_eq(
    @msg.format_mf2(
      en,
      "{$n :number u:locale=de-DE}",
      Map([("n", Decimal("1234.5"))]),
    ),
    "1.234,5",
  )
  // Data-model & syntax errors rejected with Refused::ParseError
  let bad_cases = [
    ".match $x\n1 {{only one}}", // missing * fallback
     ".match $x $y\n* {{mismatch}}", // key count mismatch
     ".input {$x}\n.input {$x}\n{{dup}}", // duplicate declaration
     ".local $x = {$x}\n{{cycle}}", // self-reference
     "{$x :number a=1 a=2}", // duplicate option
     ".match $x\n* {{a}}\n* {{b}}", // duplicate variant
     "Unclosed {$x", // syntax error
  ]
  for bad in bad_cases {
    let rejected = try {
      let _ = @msg.parse_mf2(bad[:])
      false
    } catch {
      _ => true
    }
    assert_eq(rejected, true)
  }
}

///|
test "parse po reads multiline comments escapes and final entry" {
  let zh = @spec.Locale::parse("zh-Hans")
  let source = "# header comment\nmsgid \"greeting\"\nmsgstr \"你好\"\n\nmsgid \"\"\n\"multi \"\n\"line\\nnext\"\nmsgstr \"\"\n\"多行\\n下一行\"\n\n# trailing\nmsgid \"quote\"\nmsgstr \"say \\\"hi\\\"\""
  let cat = @msg.parse_po(zh, source)
  assert_eq(@spec.Catalog::lookup(cat, zh, "greeting"), Some("你好"))
  assert_eq(
    @spec.Catalog::lookup(cat, zh, "multi line\nnext"),
    Some("多行\n下一行"),
  )
  assert_eq(@spec.Catalog::lookup(cat, zh, "quote"), Some("say \"hi\""))
  assert_eq(@spec.Catalog::lookup(cat, zh, "missing"), None)
  let empty = @msg.parse_po(zh, "msgid \"only\"\nmsgstr \"\"\n")
  assert_eq(@spec.Catalog::lookup(empty, zh, "only"), None)
}

///|
test "po Plural-Forms C-expression evaluator and pgettext/npgettext/dgettext" {
  let pl = @spec.Locale::parse("pl")
  let po_src =
    #|msgid ""
    #|msgstr ""
    #|"Content-Type: text/plain; charset=UTF-8\n"
    #|"Plural-Forms: nplurals=3; plural=(n==1 ? 0 : n%10>=2 && n%10<=4 && (n%100<12 || n%100>14) ? 1 : 2);\n"
    #|
    #|#, fuzzy
    #|msgid "draft"
    #|msgstr "szkic"
    #|
    #|msgctxt "nav"
    #|msgid "file"
    #|msgid_plural "files"
    #|msgstr[0] "plik"
    #|msgstr[1] "pliki"
    #|msgstr[2] "plików"
  let cat = @msg.PoCatalog::parse(pl, po_src[:])
  // Fuzzy skipped by default
  assert_eq(cat.gettext("draft"), "draft")
  assert_eq(cat.npgettext("nav", "file", "files", 1L), "plik")
  assert_eq(cat.npgettext("nav", "file", "files", 3L), "pliki")
  assert_eq(cat.npgettext("nav", "file", "files", 5L), "plików")
  assert_eq(cat.npgettext("nav", "file", "files", 12L), "plików")
  assert_eq(cat.npgettext("nav", "file", "files", 22L), "pliki")
  // Helpers pgettext / npgettext / dgettext
  assert_eq(@msg.pgettext(cat, pl, "nav", "file"), "plik")
  assert_eq(@msg.npgettext(cat, pl, "nav", "file", "files", 2), "pliki")
  let bundle = @spec.Bundle::new()
  bundle.register_domain("admin", cat)
  assert_eq(@msg.dgettext(bundle, "admin", pl, "nav\u{0004}file"), "plik")
  // Division-by-zero safe in C expr
  let div0 = @msg.PoPluralExpr::parse("n / 0 + n % 0 + (!0)")
  assert_eq(div0.eval(7L), 1)
}

///|
test "zero-copy binary MoCatalog LE, BE, plurals, and strict bounds validation" {
  let ru_hdr = "Content-Type: text/plain; charset=UTF-8\nPlural-Forms: nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<12 || n%100>14) ? 1 : 2);\n"
  let entries = [
    ("", ru_hdr),
    ("hello", "привет"),
    ("menu\u{0004}open", "открыть"),
    ("file\u{0000}files", "файл\u{0000}файла\u{0000}файлов"),
  ]
  for le in [true, false] {
    let raw = @msg.encode_mo(entries, little_endian=le)
    let mo = @msg.MoCatalog::from_bytes(raw[:])
    assert_eq(mo.is_little_endian(), le)
    assert_eq(mo.len(), 4)
    assert_eq(mo.nplurals(), 3)
    assert_eq(mo.gettext("hello"), Some("привет"))
    assert_eq(mo.pgettext("menu", "open"), Some("открыть"))
    assert_eq(mo.ngettext("file", "files", 1L), Some("файл"))
    assert_eq(mo.ngettext("file", "files", 3L), Some("файла"))
    assert_eq(mo.ngettext("file", "files", 11L), Some("файлов"))
    assert_eq(mo.gettext("missing"), None)
  }
  // Corrupt & truncated inputs must raise Refused::ParseError with zero OOB panics
  let trunc = Bytes::make(12, b'\x00')
  let bad_magic = Bytes::make(28, b'\xff')
  let oob_tbl : Array[Byte] = [
    b'\xde', b'\x12', b'\x04', b'\x95', // LE magic
     b'\x00', b'\x00', b'\x00', b'\x00', // rev 0
     b'\x01', b'\x00', b'\x00', b'\x00', // 1 string
     b'\x1c', b'\x00', b'\x00', b'\x00', // orig_off = 28 (past 28-byte buffer!)
     b'\x1c', b'\x00', b'\x00', b'\x00', // trans_off = 28
     b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
  ]
  for bad in [trunc, bad_magic, Bytes::from_array(oob_tbl)] {
    let refused = try {
      let _ = @msg.MoCatalog::from_bytes(bad[:])
      false
    } catch {
      _ => true
    }
    assert_eq(refused, true)
  }
}

///|
test "parse ftl trims comments ignores non entries and keeps inner equals" {
  let en = @spec.Locale::parse("en")
  let source = "# comment\nwelcome = Hello { $name }\n\nnot an entry\n  spaced   =   value  \nmath = a = b\n"
  let cat = @msg.parse_ftl(en, source)
  assert_eq(@spec.Catalog::lookup(cat, en, "welcome"), Some("Hello { $name }"))
  assert_eq(@spec.Catalog::lookup(cat, en, "spaced"), Some("value"))
  assert_eq(@spec.Catalog::lookup(cat, en, "math"), Some("a = b"))
  assert_eq(@spec.Catalog::lookup(cat, en, "missing"), None)
  assert_eq(@spec.Catalog::lookup(cat, en, ""), None)
}

///|
test "po catalog lookup falls back from regional tag to language" {
  let en = @spec.Locale::parse("en")
  let en_gb = @spec.Locale::parse("en-GB")
  let po = @msg.parse_po(en, "msgid \"color\"\nmsgstr \"color\"\n")
  assert_eq(@spec.Catalog::lookup(po, en_gb, "color"), Some("color"))
  let gb_po = @msg.parse_po(en, "msgid \"color\"\nmsgstr \"colour\"\n")
  assert_eq(@spec.Catalog::lookup(gb_po, en_gb, "color"), Some("colour"))
}

///|
test "format icu supports exact =N, select, selectordinal, and multiple blocks" {
  let en = @spec.Locale::parse("en")
  let pat = "{gender, select, female{She} male{He} other{They}} finished {rank, selectordinal, one{#st} two{#nd} few{#rd} other{#th}} with {n, plural, =0{no errors} one{# error} other{# errors}}."
  let out1 = @msg.format_icu(
    en,
    pat,
    Map([("gender", "female"), ("rank", "2"), ("n", "0")]),
  )
  assert_eq(out1, "She finished 2nd with no errors.")
  let out2 = @msg.format_icu(
    en,
    pat,
    Map([("gender", "male"), ("rank", "11"), ("n", "3")]),
  )
  assert_eq(out2, "He finished 11th with 3 errors.")
}

///|
test "parse po reads msgctxt and indexed plural forms" {
  let ru = @spec.Locale::parse("ru")
  let po_src =
    #|msgctxt "menu"
    #|msgid "file"
    #|msgid_plural "files"
    #|msgstr[0] "файл"
    #|msgstr[1] "файла"
    #|msgstr[2] "файлов"
  let cat = @msg.parse_po(ru, po_src)
  let key = "menu\u{0004}file"
  assert_eq(@spec.Catalog::lookup(cat, ru, key), Some("файл"))
  assert_eq(@spec.Catalog::lookup_plural(cat, ru, key, One), Some("файл"))
  assert_eq(@spec.Catalog::lookup_plural(cat, ru, key, Few), Some("файла"))
  assert_eq(
    @spec.Catalog::lookup_plural(cat, ru, key, Many),
    Some("файлов"),
  )
}

///|
test "parse ftl and format ftl handle terms, attributes, selectors, params, cycles, and bidi" {
  let en = @spec.Locale::parse("en")
  let ar = @spec.Locale::parse("ar")
  let ftl =
    #|-brand = MoonStack
    #|-product =
    #|    { $case ->
    #|        [accusative] Firefoxu
    #|       *[nominative] Firefox
    #|    }
    #|emails =
    #|    { $count ->
    #|        [0] { -brand } has no unread emails.
    #|        [one] { -brand } has 1 unread email for { $user }.
    #|       *[other] { -brand } has { $count } unread emails for { $user }.
    #|    }
    #|    .title = Inbox ({ -brand })
    #|    .aria = Unread mail for { $user }
    #|about = About { -product(case: "accusative") }
    #|loop-a = { loop-b }
    #|loop-b = { loop-a }
  let cat = @msg.parse_ftl(en, ftl)
  let args = Map([("user", "Leo")])
  assert_eq(
    @msg.format_ftl(en, cat, "emails", args, count=0),
    "MoonStack has no unread emails.",
  )
  assert_eq(
    @msg.format_ftl(en, cat, "emails", args, count=1),
    "MoonStack has 1 unread email for Leo.",
  )
  assert_eq(
    @msg.format_ftl(en, cat, "emails", args, count=5),
    "MoonStack has 5 unread emails for Leo.",
  )
  assert_eq(@msg.format_ftl(en, cat, "emails.title", args), "Inbox (MoonStack)")
  // Parameterized term call
  assert_eq(@msg.format_ftl(en, cat, "about", Map([])), "About Firefoxu")
  // Attribute lookup with default FSI..PDI bidi isolation
  assert_eq(
    @msg.format_ftl_attr(en, cat, "emails", "aria", Map([("user", Str("Leo"))])),
    Some("Unread mail for \u{2068}Leo\u{2069}"),
  )
  // Cycle guard never hangs
  let cyc = @msg.format_ftl(en, cat, "loop-a", Map([]))
  assert_true(cyc.contains("loop-a"))
  // Arabic RTL context automatically isolates LTR username with FSI..PDI
  let ar_cat = @msg.parse_ftl(ar, "welcome = مرحبا { $user }!\n")
  assert_eq(
    @msg.format_ftl(ar, ar_cat, "welcome", Map([("user", "Leo")])),
    "مرحبا \u{2068}Leo\u{2069}!",
  )
}
