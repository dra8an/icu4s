# Random texts for the comparison of segmentation with ICU4C, made as ICU4C's monkey tests make theirs (rbbitst.cpp's
# TestMonkey: RBBICharMonkey, RBBIWordMonkey, RBBISentMonkey, RBBILineMonkey): each character is a random member of a
# random class of the break properties (Grapheme_Cluster_Break, Word_Break, Sentence_Break, Line_Break), read from ICU4C's
# ppucd.txt with the rules of its PreparsedUCD (a block's values for its code points, the defaults for its unassigned
# ones). Left out: surrogates, the scripts that ICU4C breaks with dictionaries (the ranges that Tests/PortedTests/SegmentationTests.swift
# leaves out, and every code point of those scripts in ppucd.txt), and "\" (the texts file's escapes). Seeded: the same texts each run.
# Usage: python3 -I -B Verification/segment_monkey_texts.py <ppucd.txt> <count> > Verification/segment-monkey-texts.txt
import os
import random, sys

PROPS = ["GCB", "WB", "SB", "lb"]
# The scripts that ICU4C breaks into words or lines with dictionaries (Han, Hiragana, Katakana, Thai, Lao, Khmer, Myanmar).
DICTIONARY_SCRIPTS = {"Hani", "Hira", "Kana", "Thai", "Laoo", "Khmr", "Mymr"}

def dictionary(c):
    ranges = [(0x0E00, 0x0EFF), (0x1000, 0x109F), (0x1780, 0x17FF), (0x19E0, 0x19FF), (0xA9E0, 0xA9FF), (0xAA60, 0xAA7F), (0x3040, 0x30FF),
              (0x31F0, 0x31FF), (0x3400, 0x4DBF), (0x4E00, 0x9FFF), (0xF900, 0xFAFF), (0xFF66, 0xFF9F), (0x20000, 0x3FFFF)]
    return any(a <= c <= b for a, b in ranges)

def classes(path):
    TRACKED = PROPS + ["sc"]
    defaults, block, block_set, block_range = {}, {}, set(), None
    assigned = {p: [] for p in TRACKED}
    dictionary_cps = set()
    for line in open(path, encoding="utf-8"):
        fields = line.split("#", 1)[0].rstrip("\n").split(";")
        if len(fields) < 2 or fields[0] not in ("defaults", "block", "cp", "unassigned"):
            continue
        bounds = [int(x, 16) for x in fields[1].split("..")]
        start, end = bounds[0], bounds[-1]
        given = {}
        for f in fields[2:]:
            for p in TRACKED:
                if f.startswith(p + "="):
                    given[p] = f[len(p) + 1:]
        inside = block_range is not None and block_range[0] <= start and end <= block_range[1]
        if fields[0] == "defaults":
            defaults = dict(given)
            vals = dict(defaults)
        elif fields[0] == "block":
            vals = {p: given.get(p, defaults.get(p)) for p in TRACKED}
            block, block_set, block_range = vals, set(given), (start, end)
        elif fields[0] == "cp":
            base = block if inside else defaults
            vals = {p: given.get(p, base.get(p)) for p in TRACKED}
        else:
            vals = {p: given.get(p, defaults.get(p)) for p in TRACKED}
        for p in TRACKED:
            assigned[p].append((start, end, vals[p]))
    # The last value of each code point wins: walk the lines in order into a map of ranges.
    result = {}
    for start, end, v in assigned["sc"]:
        if v in DICTIONARY_SCRIPTS and end - start < 70000:
            dictionary_cps.update(range(start, end + 1))
        elif end - start < 70000:
            dictionary_cps.difference_update(range(start, end + 1))
    for p in PROPS:
        cp = {}
        for start, end, v in assigned[p]:
            for c in range(start, end + 1) if end - start < 70000 else ():
                cp[c] = v
            if end - start >= 70000:
                cp[("range", start, end)] = v
        by_value = {}
        for c, v in cp.items():
            if isinstance(c, int) and not (0xD800 <= c <= 0xDFFF) and not dictionary(c) and c not in dictionary_cps and c != 0x5C and v not in (None, "SA"):
                by_value.setdefault(v, []).append(c)
        result[p] = by_value
    return result

def main():
    path, count = sys.argv[1], int(sys.argv[2])
    sets = classes(path)
    pools = [(p, v, cs) for p in PROPS for v, cs in sorted(sets[p].items()) if cs]
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    print("# Verification/segment_monkey_texts.py %d: random texts from %d classes of %s (ICU4C's ppucd.txt)" % (count, len(pools), ", ".join(PROPS)))
    for _ in range(count):
        out = []
        for _ in range(rng.randint(2, 30)):
            p, v, cs = rng.choice(pools)
            c = rng.choice(cs)
            out.append({0x0A: "\\n", 0x0D: "\\r", 0x09: "\\t"}.get(c, chr(c)))
        print("".join(out))

main()
