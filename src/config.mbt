///|
/// Policy controlling how `translate` handles missing catalog keys.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum MissingPolicy {
  Fallback
  ReturnKey
  Pseudo
  Raise
}

///|
pub impl Show for MissingPolicy with fn output(self, logger) {
  match self {
    Fallback => logger.write_string("Fallback")
    ReturnKey => logger.write_string("ReturnKey")
    Pseudo => logger.write_string("Pseudo")
    Raise => logger.write_string("Raise")
  }
}

///|
/// Pseudo-localisation transform mode for UI truncation and RTL auditing.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum PseudoMode {
  Accented
  BiDi
}

///|
pub impl Show for PseudoMode with fn output(self, logger) {
  match self {
    Accented => logger.write_string("Accented")
    BiDi => logger.write_string("BiDi")
  }
}

///|
/// Runtime configuration for translation lookup, BiDi isolation, recursion
/// depth limits, and pseudo-localisation diagnostics.
#derive(Eq, @debug.Debug)
pub(all) struct I18nConfig {
  missing : MissingPolicy
  bidi_isolate : Bool
  max_depth : Int32
  pseudo_mode : PseudoMode
}

///|
/// Library preset for `I18nConfig`: `Fallback` on missing keys, UAX #9 BiDi
/// isolation enabled, max expansion depth 32, `Accented` pseudo mode.
pub let i18n_config : I18nConfig = {
  missing: Fallback,
  bidi_isolate: true,
  max_depth: 32,
  pseudo_mode: Accented,
}

///|
/// Resolve an `I18nConfig` through `@moonknob.Merge` (`Preset < Config < Flat`).
#callsite(autofill(loc))
pub fn resolve_i18n_config(
  config~ : I18nConfig = i18n_config,
  missing? : MissingPolicy,
  bidi_isolate? : Bool,
  max_depth? : Int32,
  pseudo_mode? : PseudoMode,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[I18nConfig] = Ignore,
  loc~ : SourceLoc,
) -> I18nConfig {
  let m = @moonknob.Merge::new(wins)
  let merged : I18nConfig = {
    missing: m.pick("missing", config.missing, missing),
    bidi_isolate: m.pick("bidi_isolate", config.bidi_isolate, bidi_isolate),
    max_depth: m.pick("max_depth", config.max_depth, max_depth),
    pseudo_mode: m.pick("pseudo_mode", config.pseudo_mode, pseudo_mode),
  }
  m.settle(clash, config, merged, "mooni18n: i18n_config and arguments", loc~)
}

///|
fn accent_char(ch : Char) -> Char {
  match ch {
    'a' => 'à'
    'b' => 'ƀ'
    'c' => 'ç'
    'd' => 'ď'
    'e' => 'é'
    'f' => 'ƒ'
    'g' => 'ğ'
    'h' => 'ĥ'
    'i' => 'î'
    'j' => 'ĵ'
    'k' => 'ķ'
    'l' => 'ĺ'
    'm' => 'ɱ'
    'n' => 'ñ'
    'o' => 'ö'
    'p' => 'þ'
    'q' => 'ʠ'
    'r' => 'ŕ'
    's' => 'š'
    't' => 'ţ'
    'u' => 'û'
    'v' => 'ṽ'
    'w' => 'ŵ'
    'x' => 'ẋ'
    'y' => 'ý'
    'z' => 'ž'
    'A' => 'À'
    'B' => 'Ɓ'
    'C' => 'Ç'
    'D' => 'Ď'
    'E' => 'É'
    'F' => 'Ƒ'
    'G' => 'Ğ'
    'H' => 'Ĥ'
    'I' => 'Î'
    'J' => 'Ĵ'
    'K' => 'Ķ'
    'L' => 'Ĺ'
    'M' => 'Ḿ'
    'N' => 'Ñ'
    'O' => 'Ö'
    'P' => 'Þ'
    'Q' => 'Ǫ'
    'R' => 'Ŕ'
    'S' => 'Š'
    'T' => 'Ţ'
    'U' => 'Û'
    'V' => 'Ṽ'
    'W' => 'Ŵ'
    'X' => 'Ẋ'
    'Y' => 'Ý'
    'Z' => 'Ž'
    _ => ch
  }
}

///|
/// Transform UI text into pseudo-localised text (`Accented` with ~35% length
/// expansion `[Àççéñţéď !!!]` or `BiDi` RTL override wrapping) while leaving
/// `{placeholder}`, `{$var}`, and `{#tag}` tokens completely intact.
pub fn pseudo_localize(
  text : StringView,
  mode~ : PseudoMode = Accented,
) -> String {
  let chars = text.to_owned().to_array()
  let body = StringBuilder()
  let mut text_len = 0
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' {
      let mut depth = 1
      let start = i
      i = i + 1
      while i < chars.length() && depth > 0 {
        if chars[i] == '{' {
          depth = depth + 1
        } else if chars[i] == '}' {
          depth = depth - 1
        }
        i = i + 1
      }
      for k = start; k < i; k = k + 1 {
        body.write_char(chars[k])
      }
      continue
    }
    body.write_char(accent_char(chars[i]))
    text_len = text_len + 1
    i = i + 1
  }
  let pad_count = (text_len * 35 + 99) / 100
  let pad = StringBuilder()
  if pad_count > 0 {
    pad.write_char(' ')
    for _k = 0; _k < pad_count; _k = _k + 1 {
      pad.write_char('!')
    }
  }
  match mode {
    Accented => "[" + body.to_string() + pad.to_string() + "]"
    BiDi => "\u{202e}[" + body.to_string() + pad.to_string() + "]\u{202c}"
  }
}

///|
/// Look up `key` in `catalog` for `locale`, format it with `args`, and enforce
/// `config.missing` (`Fallback`, `ReturnKey`, `Pseudo`, or `Raise`),
/// `config.bidi_isolate`, and `config.max_depth`.
pub fn translate(
  catalog : &@spec.Catalog,
  locale : @spec.Locale,
  key : String,
  args~ : Map[String, @spec.MsgValue] = Map([]),
  config~ : I18nConfig = i18n_config,
  registry? : @spec.FormatterRegistry,
) -> String raise @spec.Refused {
  match catalog.lookup(locale, key) {
    Some(pat) => {
      let cm = @msg.CompiledMessage::compile_icu(pat[:])
      cm.format(
        locale,
        args,
        registry?,
        bidi_isolate=config.bidi_isolate,
        max_depth=config.max_depth,
      )
    }
    None =>
      match config.missing {
        Fallback =>
          match catalog.lookup(@spec.Locale::und(), key) {
            Some(pat) => {
              let cm = @msg.CompiledMessage::compile_icu(pat[:])
              cm.format(
                locale,
                args,
                registry?,
                bidi_isolate=config.bidi_isolate,
                max_depth=config.max_depth,
              )
            }
            None => key
          }
        ReturnKey => key
        Pseudo => pseudo_localize(key[:], mode=config.pseudo_mode)
        Raise => raise @spec.Refused::MissingKey(key)
      }
  }
}
