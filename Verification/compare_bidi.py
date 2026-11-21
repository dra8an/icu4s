"""Compares the bidi output of icu4s-verify and of Verification/oracle/icu_bidi.cpp, line by line (number, direction,
paragraphs, levels, visual order).

ICU4C's ubidi_getLevels hides the levels when all the levels of the text have the same parity: it sets the direction
to UBIDI_LTR or UBIDI_RTL and gives the paragraph level for every character (3 under an RLO in a right-to-left paragraph
shows as 1, an Arabic digit at level 2 in a left-to-right text as 0). The visual order is the same. So both sides are
compared with that simplification: when all the levels of a line (but "x") are even, or all odd, each becomes the level
of its paragraph.

    compare_bidi.py <ours> <theirs> [--show n]
"""
import sys


def simplified(line):
    number, direction, paragraphs, levels, order = line.rstrip("\n").split("\t")
    values = levels.split(" ") if levels else []
    numbers = [int(v) for v in values if v != "x"]
    if numbers and len({n & 1 for n in numbers}) == 1:
        own = []
        for part in paragraphs.split(","):
            span, level = part.split(":")
            start, end = (int(x) for x in span.split("-"))
            own += [level] * (end - start)
        values = [v if v == "x" else own[i] for i, v in enumerate(values)]
    return "\t".join([number, direction, paragraphs, " ".join(values), order])


show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
ours = [simplified(line) for line in open(sys.argv[1], encoding="utf-8")]
theirs = [simplified(line) for line in open(sys.argv[2], encoding="utf-8")]
assert len(ours) == len(theirs), (len(ours), len(theirs))
different = [(a, b) for a, b in zip(ours, theirs) if a != b]
print("compared: %d lines. The same: %d. Different: %d" % (len(ours), len(ours) - len(different), len(different)))
for a, b in different[:show]:
    print("    ours:   " + a + "\n    ICU4C:  " + b)
