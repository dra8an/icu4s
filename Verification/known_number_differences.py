"""Counts the differences of number formatting from ICU4C that have a known cause (known-differences.md).

    python3 known_number_differences.py <the lines of icu4s-verify> <the lines of ICU4C>
"""
import sys


def read(path):
    result = {}
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        result[tuple(fields[:-1])] = fields[-1]
    return result


ours, theirs = read(sys.argv[1]), read(sys.argv[2])
different = [key for key in theirs if ours.get(key) != theirs[key]]
# ICU4C cuts a digit outside of the first plane in 2 halves: its text is not valid, and has U+FFFD here. (4 or more
# currency signs give U+FFFD too, in both: those lines are not of this cause.)
broken = [key for key in different if "\ufffd" in theirs[key] and "\u00a4\u00a4\u00a4\u00a4" not in key[1]]
# A very large number to an increment: a skeleton with "precision-increment", or a pattern with an increment.
# (With the pattern "#,##0.015" ICU4C gives an error, and no text.)
large = [key for key in different if key not in broken and key[2] == "d:1.7976931348623157e308"
         and ("increment" in key[1] or key[1] in ("#,##0.25", "#,##0.015"))]
# ICU4C ships no currency names for sr-Cyrl-ME: it has those of Serbian in Latin script.
serbian = [key for key in different if key not in broken and key not in large and key[0] == "sr-Cyrl-ME" and ("full-name" in key[1] or "\u00a4\u00a4\u00a4" in key[1])]
print("of them known: %d (an exponent in digits outside of the first plane) + %d (a very large number to an increment) + %d (the currency names of sr-Cyrl-ME). Not known: %d" % (
    len(broken), len(large), len(serbian), len(different) - len(broken) - len(large) - len(serbian)))
