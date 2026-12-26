import gettext
import io
import json
import struct


# Reference CLDR cardinal & ordinal rules + GNU gettext .mo binary verifier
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


def build_mo(entries, little_endian=True):
    enc = "<" if little_endian else ">"
    pairs = sorted((k.encode("utf-8"), v.encode("utf-8")) for k, v in entries)
    n = len(pairs)
    orig_off = 28
    trans_off = orig_off + n * 8
    cursor = trans_off + n * 8
    orig_meta, trans_meta = [], []
    for k, _ in pairs:
        orig_meta.append((len(k), cursor))
        cursor += len(k) + 1
    for _, v in pairs:
        trans_meta.append((len(v), cursor))
        cursor += len(v) + 1
    buf = bytearray()
    buf += struct.pack(enc + "7I", 0x950412DE, 0, n, orig_off, trans_off, 0, 0)
    for ln, off in orig_meta:
        buf += struct.pack(enc + "2I", ln, off)
    for ln, off in trans_meta:
        buf += struct.pack(enc + "2I", ln, off)
    for k, _ in pairs:
        buf += k + b"\x00"
    for _, v in pairs:
        buf += v + b"\x00"
    return bytes(buf)


# Cross-verify GNU .mo wire layout against Python stdlib gettext.GNUTranslations (LE & BE)
ru_hdr = (
    "Content-Type: text/plain; charset=UTF-8\n"
    "Plural-Forms: nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : "
    "n%10>=2 && n%10<=4 && (n%100<12 || n%100>14) ? 1 : 2);\n"
)
mo_entries = [
    ("", ru_hdr),
    ("hello", "привет"),
    ("menu\x04open", "открыть"),
    ("file\x00files", "файл\x00файла\x00файлов"),
]
for le in (True, False):
    tr = gettext.GNUTranslations(io.BytesIO(build_mo(mo_entries, little_endian=le)))
    assert tr.gettext("hello") == "привет"
    assert tr.pgettext("menu", "open") == "открыть"
    assert tr.ngettext("file", "files", 1) == "файл"
    assert tr.ngettext("file", "files", 3) == "файла"
    assert tr.ngettext("file", "files", 11) == "файлов"

print(
    json.dumps(
        {
            "en_cardinal": [cldr_cardinal("en", i) for i in (0, 1, 2, 5)],
            "en_ordinal": [
                cldr_ordinal("en", i) for i in (1, 2, 3, 4, 11, 12, 13, 21, 22, 23)
            ],
            "ru_cardinal": [cldr_cardinal("ru", i) for i in (1, 2, 5, 11, 12, 21, 22, 25)],
            "ar_cardinal": [cldr_cardinal("ar", i) for i in (0, 1, 2, 3, 11, 100)],
            "fr_cardinal": [cldr_cardinal("fr", i) for i in (0, 1, 2)],
            "zh_cardinal": [cldr_cardinal("zh", i) for i in (0, 1, 2)],
            "mo_stdlib_le_be_ok": True,
        },
        indent=2,
    )
)
