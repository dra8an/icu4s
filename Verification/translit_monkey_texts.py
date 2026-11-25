# Random texts for the comparison of transliteration with ICU4C: each piece a random member of a random pool, the pools
# the scripts that ICU4C's transliterators read and write (Latin with accents, Greek with accents, Cyrillic, Armenian,
# Georgian, Hebrew with points, Arabic with marks, Syriac, Thaana, the Indic scripts with signs and viramas, Thai, Hangul
# syllables and jamo, kana with voicing and the long mark, Han, Ethiopic, Canadian syllabics, Ogham, Runic), with
# digits, spaces, punctuation, case and marks. No backslash, CR or LF; no "#" first. Seeded: the same texts each run.
# Usage: python3 -I -B Verification/translit_monkey_texts.py <count> > Verification/translit-monkey-texts.txt
import os
import random, sys

def r(a, b): return list(range(a, b + 1))

POOLS = [
    [ord(c) for c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"] * 2 + r(0xC0, 0xFF) + r(0x100, 0x17F) + r(0x1E00, 0x1EFF)[::3],
    [0x300, 0x301, 0x302, 0x303, 0x304, 0x306, 0x307, 0x308, 0x30A, 0x30C, 0x323, 0x327, 0x328, 0x331],
    [0x20] * 6 + [ord(c) for c in ".,;:!?'-()\"/0123456789"] + [0x2019, 0x201C, 0x201D, 0x2014, 0x2026, 0xB7],
    r(0x386, 0x3CE) + r(0x1F00, 0x1FFC)[::2],
    r(0x400, 0x45F) + r(0x460, 0x4FF)[::2],
    r(0x531, 0x556) + r(0x561, 0x587) + r(0x10A0, 0x10C5) + r(0x10D0, 0x10FA),
    r(0x5D0, 0x5EA) + r(0x5B0, 0x5C7) + r(0x621, 0x64A) + r(0x64B, 0x652) + r(0x660, 0x669) + r(0x671, 0x6D3)[::3],
    r(0x710, 0x72F) + r(0x780, 0x7B1),
    r(0x900, 0x97F) + r(0x980, 0x9FF)[::2] + r(0xA00, 0xA7F)[::2] + r(0xA80, 0xAFF)[::2] + r(0xB00, 0xB7F)[::2],
    r(0xB80, 0xBFF)[::2] + r(0xC00, 0xC7F)[::2] + r(0xC80, 0xCFF)[::2] + r(0xD00, 0xD7F)[::2],
    r(0xE01, 0xE5B),
    r(0xAC00, 0xD7A3)[::53] + r(0x1100, 0x1112) + r(0x1161, 0x1175) + r(0x11A8, 0x11C2) + r(0x3131, 0x318E),
    r(0x3041, 0x3096) + r(0x30A1, 0x30FA) + [0x3099, 0x309A, 0x30FC, 0x309D, 0x30FE, 0x3001, 0x3002] + r(0xFF66, 0xFF9D),
    r(0x4E00, 0x9FFF)[::151],
    r(0x1200, 0x137C)[::3] + r(0x1400, 0x167F)[::5] + r(0x1680, 0x169C) + r(0x16A0, 0x16F0),
]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    print("# Verification/translit_monkey_texts.py %d: random texts (the comparison of transliteration with ICU4C)" % count)
    for _ in range(count):
        pool = rng.choice(POOLS)   # mostly one script, as real text, with others mixed in
        out = []
        for _ in range(rng.randint(3, 25)):
            out.append(chr(rng.choice(pool if rng.random() < 0.7 else rng.choice(POOLS))))
        text = "".join(out)
        print(text if text[0] != "#" else " " + text)

main()
