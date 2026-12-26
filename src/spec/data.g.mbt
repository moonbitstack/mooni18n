// Generated CLDR v46 locale metadata tables: language/region aliases,
// likelySubtags, and non-truncating parentLocales.

///|
fn cldr_lang_alias(lang : String) -> (String, String?)? {
  match lang {
    "iw" => Some(("he", None))
    "in" => Some(("id", None))
    "ji" => Some(("yi", None))
    "jw" => Some(("jv", None))
    "mo" => Some(("ro", None))
    "sh" => Some(("sr", Some("Latn")))
    "tl" => Some(("fil", None))
    "tw" => Some(("ak", None))
    "bh" => Some(("bho", None))
    "cmn" => Some(("zh", None))
    "scc" => Some(("sr", None))
    "scr" => Some(("hr", None))
    "mol" => Some(("ro", None))
    "heb" => Some(("he", None))
    "ind" => Some(("id", None))
    "yid" => Some(("yi", None))
    _ => None
  }
}

///|
fn cldr_region_alias(region : String) -> String? {
  match region {
    "BU" => Some("MM")
    "DD" => Some("DE")
    "FX" => Some("FR")
    "TP" => Some("TL")
    "YU" => Some("RS")
    "ZR" => Some("CD")
    "SU" => Some("RU")
    "CS" => Some("RS")
    "UK" => Some("GB")
    "AN" => Some("CW")
    "QU" => Some("EU")
    "YD" => Some("YE")
    "NH" => Some("VU")
    "RH" => Some("ZW")
    "HV" => Some("BF")
    "840" => Some("US")
    "826" => Some("GB")
    "156" => Some("CN")
    "392" => Some("JP")
    "276" => Some("DE")
    "250" => Some("FR")
    "356" => Some("IN")
    "643" => Some("RU")
    "818" => Some("EG")
    _ => None
  }
}

///|
fn cldr_likely_subtags(key : String) -> (String, String, String)? {
  match key {
    "und" => Some(("en", "Latn", "US"))
    "und-Hans" => Some(("zh", "Hans", "CN"))
    "und-Hant" => Some(("zh", "Hant", "TW"))
    "und-Latn" => Some(("en", "Latn", "US"))
    "und-Cyrl" => Some(("ru", "Cyrl", "RU"))
    "und-Arab" => Some(("ar", "Arab", "EG"))
    "und-Jpan" => Some(("ja", "Jpan", "JP"))
    "und-Kore" => Some(("ko", "Kore", "KR"))
    "und-Deva" => Some(("hi", "Deva", "IN"))
    "und-Hebr" => Some(("he", "Hebr", "IL"))
    "und-Grek" => Some(("el", "Grek", "GR"))
    "und-Thai" => Some(("th", "Thai", "TH"))
    "und-CN" => Some(("zh", "Hans", "CN"))
    "und-TW" => Some(("zh", "Hant", "TW"))
    "und-HK" => Some(("zh", "Hant", "HK"))
    "und-MO" => Some(("zh", "Hant", "MO"))
    "und-SG" => Some(("zh", "Hans", "SG"))
    "und-JP" => Some(("ja", "Jpan", "JP"))
    "und-KR" => Some(("ko", "Kore", "KR"))
    "und-RU" => Some(("ru", "Cyrl", "RU"))
    "und-EG" => Some(("ar", "Arab", "EG"))
    "und-DE" => Some(("de", "Latn", "DE"))
    "und-FR" => Some(("fr", "Latn", "FR"))
    "und-GB" => Some(("en", "Latn", "GB"))
    "und-US" => Some(("en", "Latn", "US"))
    "und-IN" => Some(("hi", "Deva", "IN"))
    "und-BR" => Some(("pt", "Latn", "BR"))
    "und-ES" => Some(("es", "Latn", "ES"))
    "und-IT" => Some(("it", "Latn", "IT"))
    "zh" => Some(("zh", "Hans", "CN"))
    "zh-Hans" => Some(("zh", "Hans", "CN"))
    "zh-Hant" => Some(("zh", "Hant", "TW"))
    "zh-CN" => Some(("zh", "Hans", "CN"))
    "zh-SG" => Some(("zh", "Hans", "SG"))
    "zh-TW" => Some(("zh", "Hant", "TW"))
    "zh-HK" => Some(("zh", "Hant", "HK"))
    "zh-MO" => Some(("zh", "Hant", "MO"))
    "en" => Some(("en", "Latn", "US"))
    "ja" => Some(("ja", "Jpan", "JP"))
    "ko" => Some(("ko", "Kore", "KR"))
    "ar" => Some(("ar", "Arab", "EG"))
    "ru" => Some(("ru", "Cyrl", "RU"))
    "uk" => Some(("uk", "Cyrl", "UA"))
    "be" => Some(("be", "Cyrl", "BY"))
    "bg" => Some(("bg", "Cyrl", "BG"))
    "sr" => Some(("sr", "Cyrl", "RS"))
    "sr-Latn" => Some(("sr", "Latn", "RS"))
    "sr-ME" => Some(("sr", "Latn", "ME"))
    "bs" => Some(("bs", "Latn", "BA"))
    "bs-Cyrl" => Some(("bs", "Cyrl", "BA"))
    "hr" => Some(("hr", "Latn", "HR"))
    "sl" => Some(("sl", "Latn", "SI"))
    "cs" => Some(("cs", "Latn", "CZ"))
    "sk" => Some(("sk", "Latn", "SK"))
    "pl" => Some(("pl", "Latn", "PL"))
    "de" => Some(("de", "Latn", "DE"))
    "fr" => Some(("fr", "Latn", "FR"))
    "es" => Some(("es", "Latn", "ES"))
    "es-419" => Some(("es", "Latn", "419"))
    "pt" => Some(("pt", "Latn", "BR"))
    "pt-PT" => Some(("pt", "Latn", "PT"))
    "it" => Some(("it", "Latn", "IT"))
    "nl" => Some(("nl", "Latn", "NL"))
    "sv" => Some(("sv", "Latn", "SE"))
    "da" => Some(("da", "Latn", "DK"))
    "no" => Some(("no", "Latn", "NO"))
    "nb" => Some(("nb", "Latn", "NO"))
    "nn" => Some(("nn", "Latn", "NO"))
    "fi" => Some(("fi", "Latn", "FI"))
    "et" => Some(("et", "Latn", "EE"))
    "lt" => Some(("lt", "Latn", "LT"))
    "lv" => Some(("lv", "Latn", "LV"))
    "ro" => Some(("ro", "Latn", "RO"))
    "hu" => Some(("hu", "Latn", "HU"))
    "el" => Some(("el", "Grek", "GR"))
    "he" => Some(("he", "Hebr", "IL"))
    "yi" => Some(("yi", "Hebr", "001"))
    "fa" => Some(("fa", "Arab", "IR"))
    "ur" => Some(("ur", "Arab", "PK"))
    "hi" => Some(("hi", "Deva", "IN"))
    "bn" => Some(("bn", "Beng", "BD"))
    "gu" => Some(("gu", "Gujr", "IN"))
    "mr" => Some(("mr", "Deva", "IN"))
    "kn" => Some(("kn", "Knda", "IN"))
    "ta" => Some(("ta", "Taml", "IN"))
    "te" => Some(("te", "Telu", "IN"))
    "ml" => Some(("ml", "Mlym", "IN"))
    "pa" => Some(("pa", "Guru", "IN"))
    "pa-PK" => Some(("pa", "Arab", "PK"))
    "pa-Arab" => Some(("pa", "Arab", "PK"))
    "uz" => Some(("uz", "Latn", "UZ"))
    "uz-AF" => Some(("uz", "Arab", "AF"))
    "uz-Arab" => Some(("uz", "Arab", "AF"))
    "az" => Some(("az", "Latn", "AZ"))
    "az-IR" => Some(("az", "Arab", "IR"))
    "az-Arab" => Some(("az", "Arab", "IR"))
    "th" => Some(("th", "Thai", "TH"))
    "vi" => Some(("vi", "Latn", "VN"))
    "id" => Some(("id", "Latn", "ID"))
    "ms" => Some(("ms", "Latn", "MY"))
    "tr" => Some(("tr", "Latn", "TR"))
    "cy" => Some(("cy", "Latn", "GB"))
    "ga" => Some(("ga", "Latn", "IE"))
    "ca" => Some(("ca", "Latn", "ES"))
    "eu" => Some(("eu", "Latn", "ES"))
    "af" => Some(("af", "Latn", "ZA"))
    "hy" => Some(("hy", "Armn", "AM"))
    "ka" => Some(("ka", "Geor", "GE"))
    "km" => Some(("km", "Khmr", "KH"))
    "lo" => Some(("lo", "Laoo", "LA"))
    "my" => Some(("my", "Mymr", "MM"))
    "am" => Some(("am", "Ethi", "ET"))
    "fil" => Some(("fil", "Latn", "PH"))
    "zu" => Some(("zu", "Latn", "ZA"))
    "sw" => Some(("sw", "Latn", "TZ"))
    "is" => Some(("is", "Latn", "IS"))
    _ => None
  }
}

///|
fn cldr_parent_locale(tag : String) -> String? {
  match tag {
    // Traditional Chinese: never truncate to Simplified `zh`
    "zh-Hant" => Some("und")
    "zh-Hant-TW" => Some("zh-Hant")
    "zh-Hant-HK" => Some("zh-Hant")
    "zh-Hant-MO" => Some("zh-Hant-HK")
    "zh-TW" => Some("zh-Hant")
    "zh-HK" => Some("zh-Hant-HK")
    "zh-MO" => Some("zh-Hant-HK")
    // Non-default scripts break at `und`
    "sr-Latn" => Some("und")
    "bs-Cyrl" => Some("und")
    "az-Cyrl" => Some("und")
    "az-Arab" => Some("und")
    "pa-Arab" => Some("und")
    "uz-Arab" => Some("und")
    "uz-Cyrl" => Some("und")
    "ff-Adlm" => Some("und")
    "vai-Latn" => Some("und")
    "yue-Hans" => Some("und")
    // Commonwealth / European English
    "en-150" => Some("en-001")
    "en-AU"
    | "en-CA"
    | "en-GB"
    | "en-HK"
    | "en-IE"
    | "en-IN"
    | "en-MY"
    | "en-NZ"
    | "en-SG"
    | "en-ZA" => Some("en-001")
    "en-AT"
    | "en-BE"
    | "en-CH"
    | "en-DE"
    | "en-DK"
    | "en-FI"
    | "en-NL"
    | "en-SE"
    | "en-SI" => Some("en-150")
    "en-001" => Some("en")
    // Latin American Spanish
    "es-AR"
    | "es-BO"
    | "es-BR"
    | "es-BZ"
    | "es-CL"
    | "es-CO"
    | "es-CR"
    | "es-CU"
    | "es-DO"
    | "es-EC"
    | "es-GT"
    | "es-HN"
    | "es-MX"
    | "es-NI"
    | "es-PA"
    | "es-PE"
    | "es-PR"
    | "es-PY"
    | "es-SV"
    | "es-US"
    | "es-UY"
    | "es-VE" => Some("es-419")
    "es-419" => Some("es")
    // European / African Portuguese
    "pt-AO"
    | "pt-CH"
    | "pt-CV"
    | "pt-GQ"
    | "pt-GW"
    | "pt-LU"
    | "pt-MO"
    | "pt-MZ"
    | "pt-ST"
    | "pt-TL" => Some("pt-PT")
    "pt-PT" => Some("pt")
    // Norwegian
    "nb" | "nn" => Some("no")
    _ => None
  }
}
