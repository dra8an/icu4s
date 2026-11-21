"""The inputs of the comparison of spoof checking with ICU4C (Scripts/verify-icu4c.sh spoof), from a fixed seed: random
identifiers of letters of many scripts, digits of several sets, marks (also U+0307 after i, j, l), invisible characters
and supplementary letters, one on each line as hexadecimal code points; and pairs "id1/id2" for areConfusable: each
identifier against a variant where some characters are replaced by characters that confusables.txt maps to them, and
random pairs.

    python3 -I -B Verification/spoof_inputs.py [count] > work/verify/spoof-inputs.txt
"""
import random
import sys

CONFUSABLES = "experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/confusables.txt"
POOLS = [
    list(range(0x61, 0x7B)) + list(range(0x41, 0x5B)),          # Latin
    list(range(0x430, 0x450)),                                  # Cyrillic
    list(range(0x3B1, 0x3CA)),                                  # Greek
    list(range(0x4E00, 0x4E20)),                                # Han
    list(range(0x3042, 0x3060)) + list(range(0x30A2, 0x30C0)),  # Hiragana, Katakana
    list(range(0xAC00, 0xAC20)),                                # Hangul
    list(range(0x627, 0x640)),                                  # Arabic
    list(range(0x5D0, 0x5EB)),                                  # Hebrew
    list(range(0x30, 0x3A)) + list(range(0x660, 0x66A)) + list(range(0x966, 0x970)) + list(range(0xFF10, 0xFF1A)) + list(range(0x1D7CE, 0x1D7D8)),
    [0x300, 0x301, 0x307, 0x308, 0x323, 0x5B0, 0x64B],          # marks
    [0x2D, 0x5F, 0x2E, 0x20, 0x27, 0xB7],                       # common
    [0x200B, 0x200C, 0x200D, 0xAD, 0x2060],                     # invisible, default ignorable
    [0x69, 0x6A, 0x6C, 0x131, 0x237, 0x456, 0x458],             # dotted letters for hidden overlay
    list(range(0x10400, 0x10420)) + list(range(0x1D400, 0x1D420)),  # Deseret, mathematical letters
    [0x13A0, 0x13A1, 0x13A2, 0x1F600, 0x2135, 0xFB01, 0x2160],  # Cherokee, emoji, others
]


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 5000
    rng = random.Random(20261121)
    reverse = {}
    for line in open(CONFUSABLES, encoding="utf-8-sig"):
        data = line.split("#", 1)[0].strip()
        fields = [f.strip() for f in data.split(";")] if data else []
        if len(fields) >= 3 and fields[2] == "MA":
            target = [int(x, 16) for x in fields[1].split()]
            if len(target) == 1:
                reverse.setdefault(target[0], []).append(int(fields[0], 16))
    ids = []
    for _ in range(count):
        pools = rng.sample(POOLS, rng.choice([1, 1, 1, 2, 2, 3]))
        ids.append([rng.choice(rng.choice(pools)) for _ in range(rng.randint(1, 12))])
    for text in ids:
        print(" ".join("%X" % c for c in text))
    for i, text in enumerate(ids):
        variant = [rng.choice(reverse[c]) if c in reverse and rng.random() < 0.6 else c for c in text]
        print(" ".join("%X" % c for c in text) + "/" + " ".join("%X" % c for c in variant))
        other = ids[(i * 7 + 3) % len(ids)]
        print(" ".join("%X" % c for c in text) + "/" + " ".join("%X" % c for c in other))


main()
