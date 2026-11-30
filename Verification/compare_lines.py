#!/usr/bin/env python3
"""Compares 2 files of lines "key fields, then a text": the output of icu4s-verify and of an ICU4C program.

    compare_lines.py <ours> <theirs> [--show n] [--icu4c-32 <en.xml>]

A line is: locale, then more key fields, then the text as the last field.

--icu4c-32: the lines of ICU4C bug #32 are counted apart, not as differences: ICU4C gives ERROR, the library a text, and
the unit identifier has a simple unit with a hyphen (calorie-it, from the unit names of en.xml), at the start of a
subtag or after a prefix, followed by a letter ("calorie-item", "kilocalorie-item"): ICU4C's tokenizer takes that unit and fails on the rest
(Verification/known-differences.md, "Units: the texts").
"""
import collections
import sys

show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
hyphenated = []
if "--icu4c-32" in sys.argv:
    import re
    import xml.etree.ElementTree as ET
    root = ET.parse(sys.argv[sys.argv.index("--icu4c-32") + 1]).getroot()
    names = {u.get("type").split("-", 1)[1] for ul in root.iter("unitLength") for u in ul.findall("unit")}
    # At a subtag's start or after an SI or binary prefix inside it ("kilocalorie-item": kilo, then calorie-it).
    hyphenated = [re.compile(r"(^|[/-]|[a-z])" + re.escape(name) + r"[a-z]") for name in sorted(names) if "-" in name]


def icu4c_32(key, ours_text, theirs_text):
    """Whether a difference is ICU4C bug #32 (see --icu4c-32)."""
    if not hyphenated or theirs_text != "ERROR" or ours_text == "ERROR":
        return False
    identifier = next((field.split()[0] for field in key if field.startswith("unit/")), "")
    return any(pattern.search(identifier) for pattern in hyphenated)


def read(path):
    result = {}
    for line in open(path, encoding="utf-8"):
        fields = line.rstrip("\n").split("\t")
        result[tuple(fields[:-1])] = fields[-1]
    return result


ours, theirs = read(sys.argv[1]), read(sys.argv[2])
if set(ours) != set(theirs):
    print("the 2 files do not have the same lines: %d only ours, %d only theirs" % (len(set(ours) - set(theirs)), len(set(theirs) - set(ours))))
same = known_32 = 0
by_locale, by_field = collections.Counter(), collections.Counter()
examples = []
for key in sorted(set(ours) & set(theirs)):
    if ours[key] == theirs[key]:
        same += 1
    elif icu4c_32(key, ours[key], theirs[key]):
        known_32 += 1
    else:
        by_locale[key[0]] += 1
        by_field[key[2]] += 1
        if len(examples) < show:
            examples.append("    %s: ours %r, ICU4C %r" % (" ".join(key), ours[key], theirs[key]))
total = len(set(ours) & set(theirs))
print("compared: %d (locales: %d). The same: %d. Different: %d" % (total, len({key[0] for key in ours}), same, total - same - known_32)
      + (". Known (ICU4C #32, a unit's suffix inside the next subtag): %d" % known_32 if known_32 else ""))
if by_locale:
    print("    locales with a difference: %d. %s" % (len(by_locale), ", ".join("%s %d" % item for item in by_locale.most_common(40))))
    print("    by style: " + ", ".join("%s %d" % item for item in sorted(by_field.items())))
for line in examples:
    print(line)
