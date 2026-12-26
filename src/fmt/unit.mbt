///|
/// Common measurement units supported by `UnitFormat`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum MeasureUnit {
  Meter
  Kilometer
  Centimeter
  Gram
  Kilogram
  Second
  Minute
  Hour
  Celsius
  Fahrenheit
  Byte
  Kilobyte
  Megabyte
  Gigabyte
}

///|
/// Locale-aware physical and digital unit formatter (e.g. `"12.5 km"`,
/// `"12.5 公里"`, `"3.2 GB"`). Implements `@spec.Formatter`.
#derive(Eq, @debug.Debug)
pub struct UnitFormat {
  locale : @spec.Locale
  unit : MeasureUnit
  style : ListStyle
}

///|
/// Create a `UnitFormat` for `locale` and `unit` (`Short` style default).
pub fn UnitFormat::new(
  locale : @spec.Locale,
  unit : MeasureUnit,
  style~ : ListStyle = Short,
) -> UnitFormat {
  { locale, unit, style, }
}

///|
fn unit_suffix(
  lang : String,
  unit : MeasureUnit,
  style : ListStyle,
  cat : @spec.PluralCategory,
) -> String {
  if style == Short || style == Narrow {
    let sp = if style == Narrow { "" } else { " " }
    let sym = match unit {
      Meter => "m"
      Kilometer => "km"
      Centimeter => "cm"
      Gram => "g"
      Kilogram => "kg"
      Second => "s"
      Minute => "min"
      Hour => "h"
      Celsius => "°C"
      Fahrenheit => "°F"
      Byte => "B"
      Kilobyte => "kB"
      Megabyte => "MB"
      Gigabyte => "GB"
    }
    return sp + sym
  }
  match lang {
    "zh" =>
      match unit {
        Meter => "米"
        Kilometer => "公里"
        Centimeter => "厘米"
        Gram => "克"
        Kilogram => "千克"
        Second => "秒"
        Minute => "分钟"
        Hour => "小时"
        Celsius => "摄氏度"
        Fahrenheit => "华氏度"
        Byte => "字节"
        Kilobyte => "千字节"
        Megabyte => "兆字节"
        Gigabyte => "吉字节"
      }
    "ja" =>
      match unit {
        Meter => "メートル"
        Kilometer => "キロメートル"
        Centimeter => "センチメートル"
        Gram => "グラム"
        Kilogram => "キログラム"
        Second => "秒"
        Minute => "分"
        Hour => "時間"
        Celsius => "度"
        Fahrenheit => "華氏度"
        Byte => "バイト"
        Kilobyte => "キロバイト"
        Megabyte => "メガバイト"
        Gigabyte => "ギガバイト"
      }
    _ => {
      let sg = match unit {
        Meter => "meter"
        Kilometer => "kilometer"
        Centimeter => "centimeter"
        Gram => "gram"
        Kilogram => "kilogram"
        Second => "second"
        Minute => "minute"
        Hour => "hour"
        Celsius => "degree Celsius"
        Fahrenheit => "degree Fahrenheit"
        Byte => "byte"
        Kilobyte => "kilobyte"
        Megabyte => "megabyte"
        Gigabyte => "gigabyte"
      }
      " " + (if cat == One { sg } else { sg + "s" })
    }
  }
}

///|
/// Format a numeric measurement value with its localized unit label.
pub fn UnitFormat::format_unit(self : UnitFormat, value : Double) -> String {
  let nf = NumberFormat::new(self.locale)
  let num_str = nf.format_double(value)
  let op = @plural.PluralOperands::from_double(value)
  let cat = @plural.cardinal_operands(self.locale, op)
  num_str + unit_suffix(self.locale.language, self.unit, self.style, cat)
}

///|
pub impl @spec.Formatter for UnitFormat with fn format(
  self,
  locale,
  value,
  options,
) {
  let style : ListStyle = match options.get("style") {
    Some("long") => Long
    Some("narrow") => Narrow
    _ => self.style
  }
  let uf = UnitFormat::new(locale, self.unit, style~)
  match value {
    Int(n) => uf.format_unit(n.to_double())
    Float(x) => uf.format_unit(x)
    Decimal(d) =>
      try {
        let op = @plural.PluralOperands::parse(d[:])
        uf.format_unit(if d.has_prefix("-") { -op.n } else { op.n })
      } catch {
        _ => value.to_plain_string(locale)
      }
    _ => value.to_plain_string(locale)
  }
}
