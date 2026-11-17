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
# ICU4C cuts a digit outside of the first plane in 2 halves: its text is not valid, and has U+FFFD here.
broken = [key for key in different if "\ufffd" in theirs[key]]
large = [key for key in different if key not in broken and key[2] == "d:1.7976931348623157e308" and "increment" in key[1]]
print("of them known: %d (an exponent in digits outside of the first plane) + %d (a very large number to an increment). Not known: %d" % (
    len(broken), len(large), len(different) - len(broken) - len(large)))
