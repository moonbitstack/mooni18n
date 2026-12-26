///|
/// Time units accepted by `RelativeTimeFormat`.
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum RelativeUnit {
  Second
  Minute
  Hour
  Day
  Week
  Month
  Quarter
  Year
}

///|
/// Whether relative time uses natural words (`Auto`: `"yesterday"`, `"昨天"`)
/// or always formats numerically (`Always`: `"1 day ago"`, `"1天前"`).
#derive(Eq, Compare, Hash, @debug.Debug, ToJson, FromJson)
pub(all) enum NumericMode {
  Always
  Auto
}

///|
/// CLDR locale-aware relative time formatter (`"yesterday"`, `"3 minutes ago"`,
/// `"昨天"`, `"1天前"`, `"昨日"`, `"أمس"`). Implements `@spec.Formatter`.
#derive(Eq, @debug.Debug)
pub struct RelativeTimeFormat {
  locale : @spec.Locale
  numeric : NumericMode
}

///|
/// Create a `RelativeTimeFormat` for `locale` with `numeric` (`Always` default).
pub fn RelativeTimeFormat::new(
  locale : @spec.Locale,
  numeric~ : NumericMode = Always,
) -> RelativeTimeFormat {
  { locale, numeric, }
}

///|
fn rel_auto_word(lang : String, value : Int32, unit : RelativeUnit) -> String? {
  match (lang, unit, value) {
    ("en", Day, -1) => Some("yesterday")
    ("en", Day, 0) => Some("today")
    ("en", Day, 1) => Some("tomorrow")
    ("en", Week, -1) => Some("last week")
    ("en", Week, 0) => Some("this week")
    ("en", Week, 1) => Some("next week")
    ("en", Month, -1) => Some("last month")
    ("en", Month, 0) => Some("this month")
    ("en", Month, 1) => Some("next month")
    ("en", Year, -1) => Some("last year")
    ("en", Year, 0) => Some("this year")
    ("en", Year, 1) => Some("next year")
    ("zh", Day, -2) => Some("前天")
    ("zh", Day, -1) => Some("昨天")
    ("zh", Day, 0) => Some("今天")
    ("zh", Day, 1) => Some("明天")
    ("zh", Day, 2) => Some("后天")
    ("zh", Week, -1) => Some("上周")
    ("zh", Week, 0) => Some("本周")
    ("zh", Week, 1) => Some("下周")
    ("zh", Month, -1) => Some("上个月")
    ("zh", Month, 0) => Some("本月")
    ("zh", Month, 1) => Some("下个月")
    ("zh", Year, -1) => Some("去年")
    ("zh", Year, 0) => Some("今年")
    ("zh", Year, 1) => Some("明年")
    ("ja", Day, -1) => Some("昨日")
    ("ja", Day, 0) => Some("今日")
    ("ja", Day, 1) => Some("明日")
    ("ja", Week, -1) => Some("先週")
    ("ja", Week, 0) => Some("今週")
    ("ja", Week, 1) => Some("来週")
    ("ja", Year, -1) => Some("昨年")
    ("ja", Year, 0) => Some("今年")
    ("ja", Year, 1) => Some("来年")
    ("ar", Day, -1) => Some("أمس")
    ("ar", Day, 0) => Some("اليوم")
    ("ar", Day, 1) => Some("غدًا")
    ("de", Day, -1) => Some("gestern")
    ("de", Day, 0) => Some("heute")
    ("de", Day, 1) => Some("morgen")
    ("fr", Day, -1) => Some("hier")
    ("fr", Day, 0) => Some("aujourd’hui")
    ("fr", Day, 1) => Some("demain")
    ("es", Day, -1) => Some("ayer")
    ("es", Day, 0) => Some("hoy")
    ("es", Day, 1) => Some("mañana")
    ("ru", Day, -1) => Some("вчера")
    ("ru", Day, 0) => Some("сегодня")
    ("ru", Day, 1) => Some("завтра")
    _ => None
  }
}

///|
fn en_unit_word(unit : RelativeUnit, cat : @spec.PluralCategory) -> String {
  let sg = match unit {
    Second => "second"
    Minute => "minute"
    Hour => "hour"
    Day => "day"
    Week => "week"
    Month => "month"
    Quarter => "quarter"
    Year => "year"
  }
  if cat == One {
    sg
  } else {
    sg + "s"
  }
}

///|
fn zh_unit_word(unit : RelativeUnit) -> String {
  match unit {
    Second => "秒钟"
    Minute => "分钟"
    Hour => "小时"
    Day => "天"
    Week => "周"
    Month => "个月"
    Quarter => "个季度"
    Year => "年"
  }
}

///|
fn ja_unit_word(unit : RelativeUnit) -> String {
  match unit {
    Second => "秒"
    Minute => "分"
    Hour => "時間"
    Day => "日"
    Week => "週間"
    Month => "か月"
    Quarter => "四半期"
    Year => "年"
  }
}

///|
fn ar_rel_format(value : Int32, unit : RelativeUnit) -> String {
  let past = value < 0
  let abs_v = if past { -value } else { value }
  let prefix = if past { "قبل " } else { "خلال " }
  match (unit, abs_v) {
    (Day, 1) => prefix + "يوم واحد"
    (Day, 2) => prefix + "يومين"
    (Hour, 1) => prefix + "ساعة واحدة"
    (Hour, 2) => prefix + "ساعتين"
    (Minute, 1) => prefix + "دقيقة واحدة"
    (Minute, 2) => prefix + "دقيقتين"
    (Second, 1) => prefix + "ثانية واحدة"
    (Second, 2) => prefix + "ثانيتين"
    _ => {
      let few = abs_v >= 3 && abs_v <= 10
      let u = match unit {
        Second => if few { "ثوانٍ" } else { "ثانية" }
        Minute => if few { "دقائق" } else { "دقيقة" }
        Hour => if few { "ساعات" } else { "ساعة" }
        Day => if few { "أيام" } else { "يوم" }
        Week => if few { "أسابيع" } else { "أسبوع" }
        Month => if few { "أشهر" } else { "شهر" }
        Quarter => if few { "أرباع سنة" } else { "ربع سنة" }
        Year => if few { "سنوات" } else { "سنة" }
      }
      prefix + abs_v.to_string() + " " + u
    }
  }
}

///|
/// Format a signed integer delta `value` (negative = past, positive = future)
/// in `unit` for this locale.
pub fn RelativeTimeFormat::format_rel(
  self : RelativeTimeFormat,
  value : Int32,
  unit : RelativeUnit,
) -> String {
  let lang = self.locale.language
  if self.numeric == Auto {
    if rel_auto_word(lang, value, unit) is Some(w) {
      return w
    }
  }
  let past = value < 0
  let abs_v = if past { -value } else { value }
  let cat = @plural.cardinal(self.locale, abs_v)
  match lang {
    "zh" =>
      abs_v.to_string() +
      zh_unit_word(unit) +
      (if past { "前" } else { "后" })
    "ja" =>
      abs_v.to_string() +
      " " +
      ja_unit_word(unit) +
      (if past { "前" } else { "後" })
    "ar" => ar_rel_format(value, unit)
    "de" => {
      let u = match unit {
        Second => if cat == One { "Sekunde" } else { "Sekunden" }
        Minute => if cat == One { "Minute" } else { "Minuten" }
        Hour => if cat == One { "Stunde" } else { "Stunden" }
        Day => if cat == One { "Tag" } else { "Tagen" }
        Week => if cat == One { "Woche" } else { "Wochen" }
        Month => if cat == One { "Monat" } else { "Monaten" }
        Quarter => if cat == One { "Quartal" } else { "Quartalen" }
        Year => if cat == One { "Jahr" } else { "Jahren" }
      }
      (if past { "vor " } else { "in " }) + abs_v.to_string() + " " + u
    }
    "fr" => {
      let u = match unit {
        Second => if cat == One { "seconde" } else { "secondes" }
        Minute => if cat == One { "minute" } else { "minutes" }
        Hour => if cat == One { "heure" } else { "heures" }
        Day => if cat == One { "jour" } else { "jours" }
        Week => if cat == One { "semaine" } else { "semaines" }
        Month => "mois"
        Quarter => if cat == One { "trimestre" } else { "trimestres" }
        Year => if cat == One { "an" } else { "ans" }
      }
      (if past { "il y a " } else { "dans " }) + abs_v.to_string() + " " + u
    }
    _ => {
      let u = en_unit_word(unit, cat)
      if past {
        abs_v.to_string() + " " + u + " ago"
      } else {
        "in " + abs_v.to_string() + " " + u
      }
    }
  }
}

///|
fn parse_rel_unit(s : String) -> RelativeUnit {
  match @moonucd.lower(s[:]) {
    "second" | "seconds" | "s" => Second
    "minute" | "minutes" | "min" => Minute
    "hour" | "hours" | "h" => Hour
    "week" | "weeks" | "w" => Week
    "month" | "months" => Month
    "quarter" | "quarters" => Quarter
    "year" | "years" | "y" => Year
    _ => Day
  }
}

///|
pub impl @spec.Formatter for RelativeTimeFormat with fn format(
  self,
  locale,
  value,
  options,
) {
  let numeric : NumericMode = match options.get("numeric") {
    Some("auto") => Auto
    Some("always") => Always
    _ => self.numeric
  }
  let unit = parse_rel_unit(options.get("unit").unwrap_or("day"))
  let rtf = RelativeTimeFormat::new(locale, numeric~)
  match value.as_int32() {
    Some(n) => rtf.format_rel(n, unit)
    None => value.to_plain_string(locale)
  }
}
