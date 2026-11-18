"""Compares the names of converters of the library with ICU4C's (the output of "icu4s-verify converter-names" and of
Verification/oracle/icu_converter_names.cpp for the same input).

    python3 compare_converter_names.py <ours> <ICU4C's>

A converter that ICU4C opens and this library does not have yet (with states, or with the option swaplfnl) is
counted apart, by the converter.
"""
import collections
import sys

WAITING = ("ISO_2022", "HZ", "LMBCS", "ISCII", "x11-compound-text")


def main():
    ours = open(sys.argv[1], encoding="utf-8").read().split("\n")
    theirs = open(sys.argv[2], encoding="utf-8").read().split("\n")
    assert len(ours) == len(theirs)
    same, different, waiting = 0, [], collections.Counter()
    for a, b in zip(ours, theirs):
        if a == b:
            same += 1
            continue
        name, _, opened = b.partition("\t")
        if name.startswith("*open ") and a == name + "\t-" and (opened.startswith(WAITING) or ",swaplfnl" in opened):
            waiting[opened.split(",")[0] + (",swaplfnl" if ",swaplfnl" in opened else "")] += 1
            continue
        different.append((a, b))
    print("compared: %d names. The same: %d. Different: %d. Converters that ICU4C opens and this library does not have yet: %d"
          % (len(ours), same, len(different), sum(waiting.values())))
    if waiting:
        print("    " + ", ".join("%s %d" % (name, count) for name, count in sorted(waiting.items())))
    for a, b in different[:10]:
        print("    ours  " + a[:300])
        print("    ICU4C " + b[:300])


main()
