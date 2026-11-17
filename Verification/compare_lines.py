#!/usr/bin/env python3
"""Compares 2 files of lines "key fields, then a text": the output of icu4s-verify and of an ICU4C program.

    compare_lines.py <ours> <theirs> [--show n]

A line is: locale, then more key fields, then the text as the last field.
"""
import collections
import sys

show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0


def read(path):
    result = {}
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        result[tuple(fields[:-1])] = fields[-1]
    return result


ours, theirs = read(sys.argv[1]), read(sys.argv[2])
if set(ours) != set(theirs):
    print("the 2 files do not have the same lines: %d only ours, %d only theirs" % (len(set(ours) - set(theirs)), len(set(theirs) - set(ours))))
same = 0
by_locale, by_field = collections.Counter(), collections.Counter()
examples = []
for key in sorted(set(ours) & set(theirs)):
    if ours[key] == theirs[key]:
        same += 1
    else:
        by_locale[key[0]] += 1
        by_field[key[2]] += 1
        if len(examples) < show:
            examples.append("    %s: ours %r, ICU4C %r" % (" ".join(key), ours[key], theirs[key]))
total = len(set(ours) & set(theirs))
print("compared: %d (locales: %d). The same: %d. Different: %d" % (total, len({key[0] for key in ours}), same, total - same))
if by_locale:
    print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(40))))
    print("    by style: " + ", ".join("%s %d" % item for item in sorted(by_field.items())))
for line in examples:
    print(line)
