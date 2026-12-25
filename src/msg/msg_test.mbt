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
test "parse ftl and format ftl handle terms, attributes, and selectors" {
  let en = @spec.Locale::parse("en")
  let ftl =
    #|-brand = MoonStack
    #|emails =
    #|    { $count ->
    #|        [0] { -brand } has no unread emails.
    #|        [one] { -brand } has 1 unread email for { $user }.
    #|       *[other] { -brand } has { $count } unread emails for { $user }.
    #|    }
    #|    .title = Inbox ({ -brand })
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
}
