#!/usr/bin/env python3
"""Compares the date names of the Swift component with the names of ICU4C.

    compare.py <output of DumpDates> <output of oracle/icu_dates> --icu-locales <folder> [--show n]

Each line of an input: locale, calendar, set, then "item=name" for each name, with the separator U+001F.
A set that only one side prints is not compared (ICU4C has no function for it).
The folder is data/locales of the ICU source. ICU does not ship every locale of CLDR. For a
locale that it does not ship, ICU4C gives the names of the default locale of the computer,
so there is nothing to compare with.
"""
import collections
import os
import sys

sys.dont_write_bytecode = True


def read(path):
    result = {}
    for line in open(path, encoding="utf-8"):
        locale, calendar, a_set, items = line.rstrip("\n").split("\t")
        result[(locale, calendar, a_set)] = dict(item.split("=", 1) for item in items.split("\x1f") if item)
    return result


show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import cldr  # noqa: E402
shipped = {cldr.locale_of_file(name[:-4]) for name in os.listdir(sys.argv[sys.argv.index("--icu-locales") + 1]) if name.endswith(".txt")}
ours, theirs = read(sys.argv[1]), read(sys.argv[2])
locales = {key[0] for key in ours}
print("locales of CLDR: %d. ICU ships %d of them. Not compared: %d" % (len(locales), len(locales & shipped), len(locales - shipped)))
both = sorted(key for key in set(ours) & set(theirs) if key[0] in shipped)
only_ours = sorted({key[2] for key in set(ours) - set(theirs)})
same = different = 0
only_icu, only_table, by_locale = collections.Counter(), collections.Counter(), collections.Counter()
examples = []
for key in both:
    mine, icu = ours[key], theirs[key]
    for item in set(mine) | set(icu):
        if item not in mine:
            only_icu["%s %s, item %s" % (key[1], key[2].split("/")[0], item)] += 1
        elif item not in icu:
            only_table["%s %s, item %s" % (key[1], key[2].split("/")[0], item)] += 1
        elif mine[item] == icu[item]:
            same += 1
        else:
            different += 1
            by_locale[key[0]] += 1
            if len(examples) < show:
                examples.append("    %s %s %s item %s: table %r, ICU4C %r" % (key + (item, mine[item], icu[item])))
print("sets compared: %d (locales: %d, calendars: %d)" % (len(both), len({k[0] for k in both}), len({k[1] for k in both})))
print("names that both have: %d. The same: %d. Different: %d" % (same + different, same, different))
if by_locale:
    print("    by locale: " + ", ".join("%s %d" % item for item in sorted(by_locale.items())))
for line in examples:
    print(line)
for title, counter in (("names that only ICU4C gives", only_icu), ("names that only the table gives", only_table)):
    print("%s: %d" % (title, sum(counter.values())))
    for what, count in sorted(counter.items()):
        print("    %-40s %d times" % (what, count))
if only_ours:
    print("sets that ICU4C has no function for, not compared: %s" % ", ".join(only_ours))
