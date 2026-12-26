///|
pub using @spec {
  negotiate_locale,
  negotiate_with,
  trait Catalog,
  trait Formattable,
  trait Formatter,
  type Bundle,
  type CatalogChain,
  type FormatterRegistry,
  type Locale,
  type MapCatalog,
  type MsgPart,
  type MsgValue,
  type NegotiateStrategy,
  type PluralCategory,
  type Refused,
}

///|
pub using @plural {
  cardinal,
  cardinal_decimal,
  cardinal_operands,
  ordinal,
  ordinal_operands,
  plural_categories,
  plural_range,
  plural_range_operands,
  type PluralOperands,
}

///|
pub using @msg {
  bidi_isolate_str,
  default_registry,
  dgettext,
  encode_mo,
  format_ftl,
  format_ftl_attr,
  format_ftl_values,
  format_icu,
  format_icu_parts,
  format_icu_values,
  format_mf2,
  format_mf2_parts,
  locale_is_rtl,
  npgettext,
  parse_ftl,
  parse_mf2,
  parse_plural_forms_header,
  parse_po,
  pgettext,
  type CompiledMessage,
  type Mf2Message,
  type MoCatalog,
  type PoCatalog,
  type PoPluralExpr,
}

///|
pub using @fmt {
  type CurrencyDisplay,
  type CurrencySign,
  type DisplayNameKind,
  type DisplayNames,
  type ListFormat,
  type ListStyle,
  type ListType,
  type MeasureUnit,
  type Notation,
  type NumberFormat,
  type NumberStyle,
  type NumericMode,
  type RelativeTimeFormat,
  type RelativeUnit,
  type UnitFormat,
}
