"""The texts of the comparison of bidi with ICU4C (Scripts/verify-icu4c.sh bidi): random texts from a fixed seed, made of
characters of every bidi class, brackets (also U+2329, U+232A and their canonical equivalents U+3008, U+3009), the
explicit embeddings, overrides and isolates, and supplementary characters. One text on each line, as hexadecimal code
points.

    python3 -I -B Verification/bidi_texts.py [count] > work/verify/bidi-texts.txt
"""
import os
import random
import sys

POOL = [
    (6, [0x61, 0x62, 0x5A, 0x4E2D, 0x10400]),          # L
    (5, [0x5D0, 0x5D1, 0x10900]),                       # R
    (5, [0x627, 0x628, 0x1EE00]),                       # AL
    (3, [0x31, 0x32, 0x1D7CE]),                         # EN
    (2, [0x2B, 0x2D]),                                  # ES
    (2, [0x24, 0x25]),                                  # ET
    (2, [0x660, 0x661]),                                # AN
    (2, [0x2C, 0x2E, 0x3A]),                            # CS
    (2, [0x300, 0x5B0]),                                # NSM
    (1, [0x200B, 0xAD]),                                # BN
    (1, [0x2029, 0x0A]),                                # B
    (1, [0x09]),                                        # S
    (4, [0x20]),                                        # WS
    (3, [0x21, 0x22, 0x1F600]),                         # ON
    (5, [0x28, 0x29, 0x5B, 0x5D, 0x7B, 0x7D, 0x2329, 0x232A, 0x3008, 0x3009]),  # brackets
    (2, [0x202A, 0x202B, 0x202C, 0x202D, 0x202E]),      # LRE RLE PDF LRO RLO
    (2, [0x2066, 0x2067, 0x2068, 0x2069]),              # LRI RLI FSI PDI
]


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 20000
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261121)
    weights = [w for w, _ in POOL]
    for _ in range(count):
        length = rng.randint(1, 24)
        text = [rng.choice(rng.choices(POOL, weights)[0][1]) for _ in range(length)]
        print(" ".join("%04X" % c for c in text))


main()
