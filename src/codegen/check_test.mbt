///|
test "i18n.msg codegen validates aligned multi-locale bundle and emits valid MoonBit" {
  let src =
    #|#i18n.bundle(base="en")
    #|#i18n.msg(locale="en", key="greet", pattern="Hello {name}")
    #|#i18n.msg(locale="zh-Hans", key="greet", pattern="你好 {name}")
    #|#i18n.msg(locale="ru", key="greet", pattern="Привет {name}")
    #|#i18n.msg(locale="en", key="files", pattern="{count, plural, one{# file} other{# files}}", params="count:Int32")
    #|#i18n.msg(locale="zh-Hans", key="files", pattern="{count, plural, other{# 个文件}}")
    #|#i18n.msg(locale="ru", key="files", pattern="{count, plural, one{# файл} few{# файла} many{# файлов} other{# файлов}}")
    #|#i18n.msg(locale="en", key="badge", format="mf2", pattern="Hi {#b}{$user}{/b}")
    #|#i18n.msg(locale="zh-Hans", key="badge", format="mf2", pattern="你好 {#b}{$user}{/b}")
    #|#i18n.msg(locale="ru", key="badge", format="mf2", pattern="Привет {#b}{$user}{/b}")
    #|pub struct AppMessages {}
  let generated = @codegen.compile_source(src)
  assert_true(generated.contains("pub fn AppMessages::catalog()"))
  assert_true(generated.contains("pub fn AppMessages::greet("))
  assert_true(generated.contains("name~ : String"))
  assert_true(generated.contains("pub fn AppMessages::files("))
  assert_true(generated.contains("count~ : Int32"))
  assert_true(generated.contains("pub fn AppMessages::badge("))
  assert_true(generated.contains("@msg.format_mf2("))
}

///|
test "i18n.msg codegen rejects missing key, missing placeholder, and missing plural branch" {
  // Missing placeholder {name} in target locale
  let missing_ph =
    #|#i18n.bundle(base="en")
    #|#i18n.msg(locale="en", key="greet", pattern="Hello {name}")
    #|#i18n.msg(locale="zh-Hans", key="greet", pattern="你好")
    #|pub struct BadPh {}
  let ph_failed = try {
    let _ = @codegen.compile_source(missing_ph)
    false
  } catch {
    _ => true
  }
  assert_eq(ph_failed, true)
  // Missing key in target locale
  let missing_key =
    #|#i18n.bundle(base="en")
    #|#i18n.msg(locale="en", key="a", pattern="A")
    #|#i18n.msg(locale="en", key="b", pattern="B")
    #|#i18n.msg(locale="fr", key="a", pattern="A")
    #|pub struct BadKey {}
  let key_failed = try {
    let _ = @codegen.compile_source(missing_key)
    false
  } catch {
    _ => true
  }
  assert_eq(key_failed, true)
  // Missing Russian plural branch (`few` / `many`)
  let bad_ru =
    #|#i18n.bundle(base="en")
    #|#i18n.msg(locale="en", key="n", pattern="{count, plural, one{#} other{#}}")
    #|#i18n.msg(locale="ru", key="n", pattern="{count, plural, one{#} other{#}}")
    #|pub struct BadRu {}
  let ru_failed = try {
    let _ = @codegen.compile_source(bad_ru)
    false
  } catch {
    _ => true
  }
  assert_eq(ru_failed, true)
  // Unexpected extra placeholder in target locale
  let extra_ph =
    #|#i18n.bundle(base="en")
    #|#i18n.msg(locale="en", key="hi", pattern="Hello {name}")
    #|#i18n.msg(locale="fr", key="hi", pattern="Bonjour {name} {extra}")
    #|pub struct BadExtra {}
  let extra_failed = try {
    let _ = @codegen.compile_source(extra_ph)
    false
  } catch {
    _ => true
  }
  assert_eq(extra_failed, true)
}
