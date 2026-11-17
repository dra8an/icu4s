"""Compares 2 outputs of the conversion cases ("icu4s-verify convert" and Verification/oracle/icu_convert.cpp).

    python3 compare_conversions.py <ours> <ICU4C's> [--show n]
"""
import collections
import sys


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    ours = open(sys.argv[1], encoding="utf-8").read().split("\n")
    theirs = open(sys.argv[2], encoding="utf-8").read().split("\n")
    if len(ours) != len(theirs):
        print("the 2 files do not have the same number of lines: %d and %d" % (len(ours), len(theirs)))
    different = [(a, b) for a, b in zip(ours, theirs) if a != b]
    converters = collections.Counter(line.split("\t")[0] for line in ours if line)
    print("compared: %d conversions (converters: %d). The same: %d. Different: %d" % (
        len(ours) - 1, len(converters), len(ours) - 1 - len(different), len(different)))
    kinds = collections.Counter()
    for a, b in different:
        f, g = a.split("\t"), b.split("\t")
        parts = [name for name, at in (("result", 5), ("offsets", 6), ("error", 7), ("the input of the error", 8)) if at < len(f) and at < len(g) and f[at] != g[at]]
        kinds["%s %s %s %s: %s" % (f[0], f[1], f[2], "in pieces" if f[3] != "0" else "all at once", ", ".join(parts) or "no converter")] += 1
    for kind, count in kinds.most_common(show and 40):
        print("    %d %s" % (count, kind))
    for a, b in different[:show]:
        print("    ours  %s\n    ICU4C %s" % (a[:220], b[:220]))


main()
