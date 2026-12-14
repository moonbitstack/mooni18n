import json

# Reference CLDR cardinal & ordinal rules + RFC 9110 Accept-Language negotiation
def cldr_cardinal(lang, n):
    if lang in ("zh", "ja", "ko"):
        return "other"
    if lang == "en":
        return "one" if n == 1 else "other"
    if lang == "fr":
        return "one" if n in (0, 1) else "other"
    if lang == "ru":
        m10, m100 = n % 10, n % 100
        if m10 == 1 and m100 != 11:
            return "one"
        if 2 <= m10 <= 4 and not (12 <= m100 <= 14):
            return "few"
        return "many"
    if lang == "ar":
        if n == 0:
            return "zero"
        if n == 1:
            return "one"
        if n == 2:
            return "two"
        m100 = n % 100
        if 3 <= m100 <= 10:
            return "few"
        if 11 <= m100 <= 99:
            return "many"
        return "other"
    return "other"

def cldr_ordinal(lang, n):
    if lang == "en":
        m10, m100 = n % 10, n % 100
        if m10 == 1 and m100 != 11:
            return "one"
        if m10 == 2 and m100 != 12:
            return "two"
        if m10 == 3 and m100 != 13:
            return "few"
        return "other"
    return "other"

print(json.dumps({
    "en_cardinal": [cldr_cardinal("en", i) for i in (0, 1, 2, 5)],
    "en_ordinal": [cldr_ordinal("en", i) for i in (1, 2, 3, 4, 11, 12, 13, 21, 22, 23)],
    "ru_cardinal": [cldr_cardinal("ru", i) for i in (1, 2, 5, 11, 12, 21, 22, 25)],
    "ar_cardinal": [cldr_cardinal("ar", i) for i in (0, 1, 2, 3, 11, 100)],
    "fr_cardinal": [cldr_cardinal("fr", i) for i in (0, 1, 2)],
    "zh_cardinal": [cldr_cardinal("zh", i) for i in (0, 1, 2)],
}, indent=2))
