// Generated CLDR v46 formatting data tables for currency symbols, minor units,
// display names, and unit labels.

///|
fn currency_minor_digits(code : String) -> Int32 {
  match code {
    "JPY" | "KRW" | "VND" | "CLP" | "ISK" | "HUF" | "TWD" | "UGX" | "RWF" => 0
    "KWD" | "BHD" | "OMR" | "JOD" | "TND" | "IQD" | "LYD" => 3
    _ => 2
  }
}

///|
fn currency_symbol(
  locale : @spec.Locale,
  code : String,
  narrow : Bool,
) -> String {
  if narrow {
    return match code {
      "USD" | "CAD" | "AUD" | "HKD" | "MXN" | "NZD" | "SGD" => "$"
      "EUR" => "€"
      "GBP" => "£"
      "JPY" | "CNY" => "¥"
      "INR" => "₹"
      "KRW" => "₩"
      "RUB" => "₽"
      "BRL" => "R$"
      "TWD" => "NT$"
      "TRY" => "₺"
      "PLN" => "zł"
      _ => code
    }
  }
  match code {
    "USD" =>
      match locale.language {
        "fr" => "$US"
        "zh" | "ar" => "US$"
        _ => "$"
      }
    "EUR" => "€"
    "GBP" => "£"
    "JPY" =>
      match locale.language {
        "ja" => "￥"
        "zh" | "hi" | "ar" => "JP¥"
        "fr" => "JPY"
        _ => "¥"
      }
    "CNY" =>
      match locale.language {
        "zh" => "¥"
        _ => "CN¥"
      }
    "INR" => "₹"
    "KRW" => "₩"
    "RUB" => "₽"
    "CAD" => "CA$"
    "AUD" => "A$"
    "HKD" => "HK$"
    "TWD" => "NT$"
    "BRL" => "R$"
    "MXN" => "MX$"
    "CHF" => "CHF"
    "SEK" | "NOK" | "DKK" => "kr"
    "PLN" => "zł"
    "TRY" => "₺"
    _ => code
  }
}

///|
fn display_lang_name(lang : String, code : String) -> String? {
  match lang {
    "zh" =>
      match code {
        "en" => Some("英语")
        "zh" => Some("中文")
        "ja" => Some("日语")
        "ko" => Some("韩语")
        "fr" => Some("法语")
        "de" => Some("德语")
        "es" => Some("西班牙语")
        "ru" => Some("俄语")
        "ar" => Some("阿拉伯语")
        "hi" => Some("印地语")
        "pt" => Some("葡萄牙语")
        "it" => Some("意大利语")
        _ => None
      }
    "ja" =>
      match code {
        "en" => Some("英語")
        "zh" => Some("中国語")
        "ja" => Some("日本語")
        "ko" => Some("韓国語")
        "fr" => Some("フランス語")
        "de" => Some("ドイツ語")
        "es" => Some("スペイン語")
        "ru" => Some("ロシア語")
        "ar" => Some("アラビア語")
        _ => None
      }
    "ar" =>
      match code {
        "en" => Some("الإنجليزية")
        "zh" => Some("الصينية")
        "ja" => Some("اليابانية")
        "ar" => Some("العربية")
        "fr" => Some("الفرنسية")
        "de" => Some("الألمانية")
        "es" => Some("الإسبانية")
        "ru" => Some("الروسية")
        _ => None
      }
    "fr" =>
      match code {
        "en" => Some("anglais")
        "zh" => Some("chinois")
        "ja" => Some("japonais")
        "fr" => Some("français")
        "de" => Some("allemand")
        "es" => Some("espagnol")
        "ru" => Some("russe")
        "ar" => Some("arabe")
        _ => None
      }
    "de" =>
      match code {
        "en" => Some("Englisch")
        "zh" => Some("Chinesisch")
        "ja" => Some("Japanisch")
        "fr" => Some("Französisch")
        "de" => Some("Deutsch")
        "es" => Some("Spanisch")
        "ru" => Some("Russisch")
        "ar" => Some("Arabisch")
        _ => None
      }
    _ =>
      match code {
        "en" => Some("English")
        "zh" => Some("Chinese")
        "ja" => Some("Japanese")
        "ko" => Some("Korean")
        "fr" => Some("French")
        "de" => Some("German")
        "es" => Some("Spanish")
        "ru" => Some("Russian")
        "ar" => Some("Arabic")
        "hi" => Some("Hindi")
        "pt" => Some("Portuguese")
        "it" => Some("Italian")
        "pl" => Some("Polish")
        "cs" => Some("Czech")
        "cy" => Some("Welsh")
        _ => None
      }
  }
}

///|
fn display_region_name(lang : String, code : String) -> String? {
  match lang {
    "zh" =>
      match code {
        "CN" => Some("中国")
        "US" => Some("美国")
        "GB" => Some("英国")
        "JP" => Some("日本")
        "KR" => Some("韩国")
        "DE" => Some("德国")
        "FR" => Some("法国")
        "IN" => Some("印度")
        "RU" => Some("俄罗斯")
        "EG" => Some("埃及")
        "HK" => Some("中国香港特别行政区")
        "TW" => Some("中国台湾")
        "MO" => Some("中国澳门特别行政区")
        _ => None
      }
    "ja" =>
      match code {
        "CN" => Some("中国")
        "US" => Some("アメリカ合衆国")
        "GB" => Some("イギリス")
        "JP" => Some("日本")
        "DE" => Some("ドイツ")
        "FR" => Some("フランス")
        _ => None
      }
    "ar" =>
      match code {
        "CN" => Some("الصين")
        "US" => Some("الولايات المتحدة")
        "GB" => Some("المملكة المتحدة")
        "JP" => Some("اليابان")
        "EG" => Some("مصر")
        "DE" => Some("ألمانيا")
        "FR" => Some("فرنسا")
        _ => None
      }
    _ =>
      match code {
        "CN" => Some("China")
        "US" => Some("United States")
        "GB" => Some("United Kingdom")
        "JP" => Some("Japan")
        "KR" => Some("South Korea")
        "DE" => Some("Germany")
        "FR" => Some("France")
        "IN" => Some("India")
        "RU" => Some("Russia")
        "EG" => Some("Egypt")
        "HK" => Some("Hong Kong SAR China")
        "TW" => Some("Taiwan")
        "MO" => Some("Macao SAR China")
        "419" => Some("Latin America")
        "001" => Some("World")
        _ => None
      }
  }
}

///|
fn display_script_name(lang : String, code : String) -> String? {
  match lang {
    "zh" =>
      match code {
        "Hans" => Some("简体")
        "Hant" => Some("繁体")
        "Latn" => Some("拉丁文")
        "Cyrl" => Some("西里尔文")
        "Arab" => Some("阿拉伯文")
        "Deva" => Some("天城文")
        "Jpan" => Some("日文")
        "Kore" => Some("韩文")
        _ => None
      }
    "ja" =>
      match code {
        "Hans" => Some("簡体字")
        "Hant" => Some("繁体字")
        "Latn" => Some("ラテン文字")
        "Jpan" => Some("日本語の文字")
        _ => None
      }
    _ =>
      match code {
        "Hans" => Some("Simplified")
        "Hant" => Some("Traditional")
        "Latn" => Some("Latin")
        "Cyrl" => Some("Cyrillic")
        "Arab" => Some("Arabic")
        "Deva" => Some("Devanagari")
        "Jpan" => Some("Japanese")
        "Kore" => Some("Korean")
        "Hebr" => Some("Hebrew")
        "Grek" => Some("Greek")
        _ => None
      }
  }
}

///|
fn display_currency_name(lang : String, code : String) -> String? {
  match lang {
    "zh" =>
      match code {
        "USD" => Some("美元")
        "EUR" => Some("欧元")
        "GBP" => Some("英镑")
        "CNY" => Some("人民币")
        "JPY" => Some("日元")
        "INR" => Some("印度卢比")
        "RUB" => Some("俄罗斯卢布")
        "HKD" => Some("港元")
        _ => None
      }
    "ja" =>
      match code {
        "USD" => Some("米ドル")
        "EUR" => Some("ユーロ")
        "GBP" => Some("英国ポンド")
        "CNY" => Some("中国人民元")
        "JPY" => Some("日本円")
        _ => None
      }
    _ =>
      match code {
        "USD" => Some("US Dollar")
        "EUR" => Some("Euro")
        "GBP" => Some("British Pound")
        "CNY" => Some("Chinese Yuan")
        "JPY" => Some("Japanese Yen")
        "INR" => Some("Indian Rupee")
        "RUB" => Some("Russian Ruble")
        "HKD" => Some("Hong Kong Dollar")
        _ => None
      }
  }
}
