"""Writes the cases for the comparison of the converters with ICU4C (Verification/oracle/icu_convert.cpp and
"icu4s-verify convert"): for each converter, inputs in both directions, with each callback, all at once and in pieces.

    python3 converter_cases.py <converter>... > cases.txt
    python3 converter_cases.py --back <ICU4C's output for cases.txt> > more-cases.txt

The second form makes cases for the way back: what ICU4C wrote from Unicode, as input to Unicode, whole and with
one byte changed, left out, or cut off. So a converter with states (UTF-7, BOCU-1, SCSU) gets valid input in its
own form, which bytes by chance do not give.

A line: the converter, "to" or "from", the callback, the size of the pieces, the input in hex.
The inputs are made with a fixed seed, so the file is the same each time.
"""
import os
import random
import sys

TO_CALLBACKS = ["?", ".", "0", "&", "&C", "&D", "&X", "?i", "0i"]
FROM_CALLBACKS = ["?", ".", "0", "&", "&C", "&D", "&X", "&J", "&U", "&S", "?i", "0i"]

# Texts with characters of every length in UTF-8 and UTF-16, and characters that the callbacks treat in their own way.
TEXTS = [
    "", "a", "abc", "Grüße", "naïve café", "€100", "日本語のテキスト", "한국어", "Привет, мир", "שלום", "مرحبا",
    "\U0001F600", "a\U0001F600b\U00010000c\U0010FFFF", "\u0000\u007F\u0080߿ࠀ￿", "﻿abc", "ab￾cd", "x­y​z️",
    "\u001A�", "line1\r\nline2\ttab", "~+-/\\&=;", "Ą́", "ÿĀſ", "퟿", "\U000E0001tag",
    # Indic scripts, for ISCII: with nukta, halant, ZWJ and ZWNJ, dandas, and a change of script after a line feed.
    "नमस्ते दुनिया। क़ ॐ ॥", "क्\u200dष क्\u200cष", "বাংলা\nਪੰਜਾਬੀ ਕੰਮ ਕੱਲ ੳ", "ગુજરાતી ଓଡ଼ିଆ", "தமிழ் తెలుగు ಕನ್ನಡ മലയാളം",
]


def units(text):
    data = text.encode("utf-16-be", "surrogatepass")
    return [int.from_bytes(data[i:i + 2], "big") for i in range(0, len(data), 2)]


def back(path):
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261118)
    out = []
    seen = set()
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        if len(fields) < 6 or fields[1] != "from" or fields[2] != "?" or fields[3] != "0" or not fields[5] or (fields[0], fields[5]) in seen:
            continue
        seen.add((fields[0], fields[5]))
        data = bytes.fromhex(fields[5])
        inputs = [data]
        changed = bytearray(data)
        changed[rng.randrange(len(changed))] = rng.randint(0, 255)
        inputs.append(bytes(changed))
        if len(data) > 1:
            at = rng.randrange(len(data))
            inputs += [data[:at] + data[at + 1:], data[:rng.randint(1, len(data) - 1)]]
        for one in inputs:
            for callback in TO_CALLBACKS:
                for step in (0, 1, 2, 3):
                    if step == 0 or (callback in ("?", ".", "&") and len(one) > step):
                        out.append("\t".join([fields[0], "to", callback, str(step), one.hex()]))
    print("\n".join(dict.fromkeys(out)))


def main():
    if sys.argv[1] == "--back":
        back(sys.argv[2])
        return
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261117)
    out = []
    unit_inputs = [units(text) for text in TEXTS]
    # Surrogates with no partner, in every place; a lead surrogate at the end.
    unit_inputs += [[0xD800], [0xDC00], [0x61, 0xD800], [0x61, 0xDC00, 0x62], [0xD800, 0x61], [0xD800, 0xD800, 0xDC00], [0xDC00, 0xD800],
                    [0xDBFF, 0xDFFF], [0xD83D, 0x61, 0xDE00], [0x61, 0xD83D], [0xFFFF, 0xFFFE, 0xFDD0]]
    for _ in range(60):
        length = rng.randint(1, 12)
        unit_inputs.append([rng.choice([rng.randint(0, 0x7F), rng.randint(0x80, 0x7FF), rng.randint(0x800, 0xFFFF), rng.randint(0xD800, 0xDFFF),
                                        rng.randint(0, 0xFFFF)]) for _ in range(length)])
    # Runs of text in one script after another, for the converters that compress (SCSU, BOCU-1): more scripts than
    # SCSU has windows, scripts above U+FFFF, ideographs between letters, private use characters.
    blocks = [0x41, 0xC0, 0x100, 0x250, 0x370, 0x400, 0x530, 0x5D0, 0x620, 0x900, 0xE00, 0x10A0, 0x1E00, 0x2000, 0x20A0, 0x2100, 0x2500, 0x3040, 0x30A0,
              0x3400, 0x4E00, 0x9F00, 0xAC00, 0xD7A0, 0xE000, 0xF200, 0xF300, 0xFB00, 0xFF00, 0xFF60, 0xFFF0, 0x10330, 0x10400, 0x1D400, 0x1F600, 0x20000,
              0x2FA00, 0xE0020, 0xF0000, 0x10FF80]
    for _ in range(160):
        text = []
        for _ in range(rng.randint(1, 5)):
            block = rng.choice(blocks)
            for _ in range(rng.randint(1, 5)):
                c = block + rng.randint(0, 0x5F)
                if 0xD800 <= c <= 0xDFFF:
                    c = 0xD7A3
                text.append(rng.choice([c, c, c, 0x20, 0x2E, 0x0A]))
        unit_inputs.append(units("".join(chr(c) for c in text)))
    byte_inputs = []
    for text in TEXTS:
        for encoding in ("utf-8", "utf-16-be", "utf-16-le", "utf-16", "utf-32-be", "utf-32-le", "utf-32", "latin-1", "utf-7"):
            try:
                byte_inputs.append(text.encode(encoding, "surrogatepass"))
            except UnicodeError:
                pass
    # Bytes that are not valid UTF-8, in the forms that matter: a lead byte alone, a trail byte alone, a longer
    # form of a shorter character, a surrogate, a number above U+10FFFF, 5 and 6 bytes, a character cut short.
    byte_inputs += [bytes.fromhex(text) for text in (
        "80", "bf", "c0", "c1", "c2", "c080", "c1bf", "e0", "e080", "e08080", "e09f80", "e0a080", "eda080", "edbfbf", "ed9fbf", "eda0bdedb880",
        "f0", "f08080", "f0808080", "f08f8080", "f0908080", "f48fbfbf", "f4908080", "f5808080", "f8808080", "f888808080", "fc8480808080", "fe", "ff",
        "61c2", "61e282", "61f09f98", "c2c2a9", "e2e282ac", "f09ff09f9880", "e28261", "c261", "f09f9861", "efbbbf61", "fffe6100", "feff0061",
        "0000feff00000061", "fffe000061000000", "d800", "00d8", "d800dc00", "dc00d800", "0061d8", "000000", "00110000", "0000d800", "ffffffff",
        "2b414b792d", "2b2d", "2b", "2b41", "2b414b79", "612b", "7e7b", "1b2442", "0e0f", "802d",
    )]
    for _ in range(120):
        byte_inputs.append(bytes(rng.randint(0, 255) for _ in range(rng.randint(1, 10))))
    for _ in range(60):
        # Valid UTF-8 with one byte changed, one byte less, or cut.
        data = bytearray("".join(rng.choice(["a", "é", "€", "\U0001F600", "日"]) for _ in range(rng.randint(1, 5))).encode("utf-8"))
        choice = rng.randint(0, 2)
        if choice == 0:
            data[rng.randrange(len(data))] = rng.randint(0, 255)
        elif choice == 1:
            del data[rng.randrange(len(data))]
        else:
            data = data[:rng.randint(1, len(data))]
        byte_inputs.append(bytes(data))
    # Texts of the characters that matter in UTF-7 and in IMAP mailbox names: the signs that start and end base64
    # text, base64 characters, and characters that are not legal there.
    for _ in range(300):
        byte_inputs.append(bytes(rng.choice(b"++--&&,/AQgwZz09 a~\\\r\x00\x7f\x80!=") for _ in range(rng.randint(1, 14))))
    for _ in range(60):
        unit_inputs.append([rng.choice([0x2B, 0x2D, 0x26, 0x2C, 0x2F, 0x41, 0x7E, 0x5C, 0x20, 0x0D, 0x21, 0x3D, 0xE9, 0x20AC, 0xD83D, 0xDE00, 0x7F, 0x1F])
                            for _ in range(rng.randint(1, 10))])
    for converter in sys.argv[1:]:
        for data in byte_inputs:
            for callback in TO_CALLBACKS:
                for step in (0, 1, 2, 3):
                    if step == 0 or (callback in ("?", ".", "&") and len(data) > step):
                        out.append("\t".join([converter, "to", callback, str(step), data.hex()]))
        for data in unit_inputs:
            for callback in FROM_CALLBACKS:
                for step in (0, 1, 2, 3):
                    if step == 0 or (callback in ("?", ".", "&") and len(data) > step):
                        out.append("\t".join([converter, "from", callback, str(step), "".join("%04x" % unit for unit in data)]))
    print("\n".join(dict.fromkeys(out)))


main()
