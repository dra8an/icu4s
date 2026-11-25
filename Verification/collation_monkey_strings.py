# Random strings for the comparison of collation with ICU4C: each piece a random member of a random pool, the pools
# chosen for what tailorings and options read: Latin letters and the pieces of contractions (ch, ll, dz, cs, ng, aa),
# accents and marks (secondary level, backwards secondary), case pairs (case first, case level), digits (numeric),
# spaces, punctuation and symbols (shifted), Greek, Cyrillic, Arabic, Hebrew, Devanagari, Thai and Lao with their
# prevowels, Hangul syllables and jamo, kana with voicing marks, Han, supplementary characters, ignorables. No CR or LF.
# Each string is FCD: one whose marks would need canonical reordering is written in NFD. ICU4C's collation with
# normalization off (its default) defines its result only for FCD text; icu4s normalizes every text (known-differences.md).
# Seeded: the same strings each run.
# Usage: python3 -I -B Verification/collation_monkey_strings.py <count> > Verification/collation-monkey-strings.txt
import os
import random, sys, unicodedata

def r(a, b): return list(range(a, b + 1))

POOLS = [
    [ord(c) for c in "abcdefghijklmnopqrstuvwxyz"], [ord(c) for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ"],
    r(0xC0, 0xFF) + r(0x100, 0x17F) + r(0x1E00, 0x1EFF),
    [0x300, 0x301, 0x302, 0x303, 0x304, 0x306, 0x307, 0x308, 0x30A, 0x30B, 0x30C, 0x323, 0x327, 0x328, 0x331, 0x334, 0x338],
    [ord(c) for c in "0123456789"] + r(0x660, 0x669) + r(0x966, 0x96F) + r(0xFF10, 0xFF19),
    [0x20, 0x2D, 0x2E, 0x2C, 0x27, 0x5F, 0x21, 0x40, 0x23, 0x24, 0x25, 0x26, 0x2A, 0x2B, 0x3D, 0x20AC, 0xA3, 0xA5, 0x2022, 0xAD, 0x2010, 0x2014, 0x3001, 0x3002],
    r(0x391, 0x3A9) + r(0x3B1, 0x3C9) + r(0x400, 0x45F) + r(0x490, 0x4FF),
    r(0x621, 0x64A) + r(0x64B, 0x655) + r(0x5D0, 0x5EA) + r(0x5B0, 0x5C2),
    r(0x905, 0x939) + r(0x93E, 0x94D) + r(0x958, 0x95F) + r(0x980, 0x9FF),
    r(0xE01, 0xE2E) + r(0xE30, 0xE4E) + r(0xE40, 0xE44) * 3 + r(0xE81, 0xEB0) + r(0xEC0, 0xEC4),
    r(0xAC00, 0xD7A3)[::37] + r(0x1100, 0x1112) + r(0x1161, 0x1175) + r(0x11A8, 0x11C2) + r(0x3131, 0x318E),
    r(0x3041, 0x3096) + r(0x30A1, 0x30FA) + [0x3099, 0x309A, 0x309B, 0x309C, 0x30FC, 0x309D, 0x309E, 0x30FD, 0x30FE] + r(0xFF66, 0xFF9F),
    r(0x4E00, 0x9FFF)[::97] + r(0x3400, 0x4DBF)[::211] + r(0x20000, 0x2A6DF)[::997] + r(0xF900, 0xFAD9)[::17],
    r(0x10400, 0x1044F) + r(0x1F600, 0x1F64F) + r(0x1D400, 0x1D4FF)[::7] + [0x1F1E6, 0x1F1FA, 0x1F3FB, 0x200D, 0xFE0F],
    [0x0, 0x1, 0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF, 0xE0001, 0xFFFE, 0xFFFF][2:] + r(0x531, 0x587) + r(0x10D0, 0x10FA),
]
STRINGS = ["ch", "Ch", "CH", "ll", "Ll", "dz", "dž", "cs", "ng", "aa", "Aa", "ij", "ss", "ß", "æ", "ø", "å", "ä", "ö", "ü", "ő", "ű", "ñ", "ç", "ł", "ś", "ź", "ż",
           "เก", "ເກ", "ガ", "か゚", "각", "क्ष", "ال"]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    for _ in range(count):
        out = []
        for _ in range(rng.randint(1, 10)):
            out.append(rng.choice(STRINGS) if rng.random() < 0.2 else chr(rng.choice(rng.choice(POOLS))))
        text = "".join(out)
        # FCD when decomposing each character alone gives NFD (no reordering across characters).
        if "".join(unicodedata.normalize("NFD", c) for c in text) != unicodedata.normalize("NFD", text):
            text = unicodedata.normalize("NFD", text)
        print(text)

main()
