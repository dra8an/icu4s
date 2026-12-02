# Random names for the comparison of the alphabetic index with ICU4C: 1 to 6 characters from one or two scripts
# (Latin with diacritics, Greek, Cyrillic, Hebrew, Arabic, Devanagari, Thai with its leading vowels, Hangul syllables
# and jamo, kana, Han), at times with a combining mark, a digit, punctuation, a space or an emoji first; and some
# empty names. One on each line (NUL-free). Seeded.
# Each name is FCD: one whose marks would need canonical reordering across characters is written in NFD, as the
# collation monkey's strings (Verification/collation_monkey_strings.py). ICU4C's collation with normalization off (its
# default, which its AlphabeticIndex uses) defines its order only for FCD text; icu4s normalizes every text
# (known-differences.md, "Collation: text that is not FCD"). Found 2026-12-02 with MONKEY_SEED=20261206: "Ḡ़"
# (U+1E20 U+093C, the nukta of class 7 after the macron of class 230) sorted before "G़" in ICU4C.
# Usage: python3 -I -B Verification/alphaindex_monkey_names.py <count> > Verification/alphaindex-monkey-names.txt
import os
import random, sys, unicodedata

RANGES = [(0x41, 0x5A), (0x61, 0x7A), (0xC0, 0xFF), (0x100, 0x17F), (0x391, 0x3C9), (0x400, 0x45F), (0x5D0, 0x5EA), (0x627, 0x64A),
          (0x905, 0x939), (0xE01, 0xE2E), (0xE40, 0xE44), (0xAC00, 0xD7A3), (0x1100, 0x1112), (0x3041, 0x3096), (0x30A1, 0x30FA),
          (0x4E00, 0x9FA5), (0x10A0, 0x10FA), (0x531, 0x556), (0x1E00, 0x1EFF)]
FIRST = ["", "", "", "", "1", "9", "'", "(", " ", "-", "́", "😀", "_", "Æ", "Ø", "Å", "ß", "Ł", "Ĳ", "ǈ", "Ё", "Й", "ẞ"]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        if rng.random() < 0.02:
            name = ""
        else:
            low, high = rng.choice(RANGES)
            name = rng.choice(FIRST) + "".join(chr(rng.randint(low, high)) for _ in range(rng.randint(1, 6)))
            if rng.random() < 0.15: name += chr(rng.choice([0x301, 0x308, 0x30A, 0x93C]))
        name = name.replace("\n", "")
        # FCD when decomposing each character alone gives NFD (no reordering across characters).
        if "".join(unicodedata.normalize("NFD", c) for c in name) != unicodedata.normalize("NFD", name):
            name = unicodedata.normalize("NFD", name)
        if name not in seen:
            seen.add(name)
            print(name)

main()
