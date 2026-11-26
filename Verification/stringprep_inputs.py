"""The inputs of the comparison of StringPrep with ICU4C (Scripts/verify-icu4c.sh stringprep): every code point alone
(U+0000..U+323AF, U+E0000..U+E0FFF and the ends of the private use planes; no surrogates), then random texts of a
mix of Latin, Greek, Hebrew, Arabic, combining marks, Hangul, digits, spaces, mapped and prohibited code points. One
text on each line, as hexadecimal code points; a line that starts with "*" is checked with both options (with and
without USPREP_ALLOW_UNASSIGNED), the others only without.

    python3 -I -B Verification/stringprep_inputs.py 20000 > work/verify/stringprep-inputs.txt
"""
import os
import random
import sys

singles = list(range(0, 0xD800)) + list(range(0xE000, 0x323B0)) + list(range(0xE0000, 0xE1000)) + list(range(0xF0000, 0xF0100)) + list(range(0x10FF00, 0x110000))
for c in singles:
    print("%X" % c)
pools = [range(0x41, 0x7B), range(0xC0, 0x250), range(0x370, 0x400), range(0x5D0, 0x5EB), range(0x620, 0x64B), range(0x300, 0x370),
         range(0xAC00, 0xAC40), range(0x1100, 0x1120), range(0x30, 0x3A), range(0x660, 0x66A), [0x20, 0xA0, 0x3000, 0x200B, 0xAD, 0x34F, 0x1806,
         0x180B, 0xFE00, 0xFEFF, 0x200D, 0x200E, 0x202E, 0xFFFD, 0x221, 0x3F6, 0xE000, 0xF0000, 0xE0001, 0x2FF0, 0xFF21, 0x2160, 0x1E9E, 0xDF,
         0x130, 0x3A3, 0x2126, 0x212B, 0xFB01, 0x1D400, 0x1F600, 0x10400, 0x7F, 0x80, 0x9F, 0x2028, 0x340, 0x341, 0x1FBF, 0x1FC1]]
rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 141)
for _ in range(int(sys.argv[1])):
    text = []
    for _ in range(rng.randint(1, 8)):
        text.append(rng.choice(rng.choice(pools)))
    print("* " + " ".join("%X" % c for c in text))
