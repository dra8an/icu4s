# Random domain names for the comparison of UTS #46 with ICU4C: hexadecimal code points on each line. Each name has
# labels of random pieces: ASCII letters, digits and hyphens (also at the ends and as "xn--" with valid and broken
# Punycode), upper case and fullwidth letters, letters of many scripts, right-to-left labels (Hebrew, Arabic, their
# digits, marks) for the bidi rule, the deviations (ß, ς, ZWJ, ZWNJ), the contextual characters (middle dot, Greek keraia,
# Hebrew geresh and gershayim, katakana middle dot, Arabic-Indic and extended digits, virama before ZWNJ), leading
# combining marks, symbols and disallowed characters, label separators (., U+3002, U+FF0E, U+FF61), empty and long
# labels. Seeded.
# Usage: python3 -I -B Verification/idna_monkey_inputs.py <count> > Verification/idna-monkey-inputs.txt
import os
import random, sys

def r(a, b): return list(range(a, b + 1))

POOLS = [
    [ord(c) for c in "abcdefghijklmnopqrstuvwxyz0123456789"] * 3 + [ord("-")] * 4,
    [ord(c) for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ"] + r(0xFF21, 0xFF3A) + r(0xFF41, 0xFF5A) + r(0xFF10, 0xFF19),
    r(0xC0, 0xFF) + r(0x100, 0x17F) + r(0x3B1, 0x3C9) + r(0x430, 0x44F) + r(0x4E00, 0x4E40) + r(0x3041, 0x3093) + r(0xAC00, 0xAC40) + r(0x0E01, 0x0E2E) + r(0x905, 0x939),
    r(0x5D0, 0x5EA) + r(0x627, 0x64A) + r(0x660, 0x669) + r(0x6F0, 0x6F9) + r(0x5B0, 0x5B9) + [0x64B, 0x64E, 0x670, 0x200F, 0x200E],
    [0xDF, 0x3C2, 0x200D, 0x200C, 0x200C, 0x94D, 0xB7, 0x375, 0x5F3, 0x5F4, 0x30FB, 0x303, 0x301, 0x300, 0x20DD, 0x1F600, 0x2764, 0x24B6, 0xAD, 0x34F, 0xFE00, 0x180B],
    [0x2E, 0x3002, 0xFF0E, 0xFF61],
    [0x20, 0x21, 0x2F, 0x40, 0x5F, 0x7E, 0x2044, 0x2215, 0xFFFD, 0x10FFFD, 0xE0041, 0x2488, 0x2474, 0x2100, 0x2153, 0x1D400, 0x200B, 0x2060],
]
PUNY = ["xn--", "xn--bcher-kva", "xn--nxasmq6b", "xn--zca", "xn--a", "xn--ls8h", "xn--55qx5d", "xn--mgbh0fb", "xn--ss-", "xn--0", "xn--zz-zz", "xn--ab-fsf", "xn--rhqv96g"]

def label(rng):
    if rng.random() < 0.12:
        return [ord(c) for c in rng.choice(PUNY)]
    n = rng.choice([0, 1, 2, 3, 5, 8, 12, 64]) if rng.random() < 0.15 else rng.randint(1, 10)
    pool = rng.choice(POOLS[:5])
    return [rng.choice(pool if rng.random() < 0.75 else rng.choice(POOLS)) for _ in range(n)]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    for _ in range(count):
        name = []
        for k in range(rng.randint(1, 4)):
            if k: name.append(rng.choice(POOLS[5]))
            name += label(rng)
        if rng.random() < 0.1: name.append(0x2E)
        line = " ".join("%04X" % c for c in name)
        if line and line not in seen:
            seen.add(line)
            print(line)

main()
