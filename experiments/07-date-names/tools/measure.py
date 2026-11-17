#!/usr/bin/env python3
"""Measures the table dates/names: its parts, cuts on each dimension, and 2 costs of the design.

Usage: measure.py <full pack>
"""
import collections
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402

full = {table.kind: table for table in tables.read_pack(open(sys.argv[1], "rb").read())}["dates/names"]
ALL = sorted(tables.CALENDARS)
FIVE = ["de", "en", "ja", "sv", "es-MX"]


def size(table):
    return len(table.to_bytes())


def cut(calendars, locales, helpers=True):
    table = full if calendars is None else full.cut_calendars(calendars)
    return table if locales is None else table.cut_locales(locales, helpers=helpers)[0]


def union(parts):
    """One table with the entries of each part: what a cut by exact pairs would hold."""
    result = tables.Table("dates/names")
    for part in parts:
        result.parents.update(part.parents)
        result.calendars |= part.calendars
        result.fallbacks.update(part.fallbacks)
        for locale, entries in part.entries.items():
            result.entries.setdefault(locale, {}).update(entries)
    return result


print("-- the full table: %s bytes" % format(size(full), ","))
stats = full.stats()
print("   %d locales, %d of them with names of their own. %d names. Text: %s bytes. Root says for %d sets: the same as another set"
      % (stats["locales"], sum(1 for entries in full.entries.values() if entries), stats["entries"], format(stats["pool"], ","), len(full.fallbacks)))
own = collections.Counter()
for entries in full.entries.values():
    for key in entries:
        own[tables.CALENDAR_NAMES[key >> 24]] += 1
print("   names by calendar: " + ", ".join("%s %d" % item for item in own.most_common()))

print("-- cuts on one dimension")
print("   all locales, only gregorian:          %9s bytes" % format(size(cut(["gregorian"], None)), ","))
print("   all locales, gregorian and japanese:  %9s bytes" % format(size(cut(["gregorian", "japanese"], None)), ","))
print("   all calendars, 5 locales (%s): %7s bytes" % (" ".join(FIVE), format(size(cut(None, FIVE)), ",")))
print("-- cuts on both dimensions")
for calendars in (["gregorian"], ["gregorian", "japanese"], ["gregorian", "buddhist", "japanese", "roc"], ["hebrew"], ["islamic"]):
    print("   5 locales, %-32s %7s bytes" % (" ".join(calendars) + ":", format(size(cut(calendars, FIVE)), ",")))
print("   only de, gregorian:                   %9s bytes" % format(size(cut(["gregorian"], ["de"])), ","))

print("-- cost 1: the helper records (with them, a lookup can say that the data is complete for a locale)")
for calendars, locales in ((["gregorian"], FIVE), (["gregorian"], ["de"]), (["gregorian"], [])):
    with_records, without = cut(calendars, locales), cut(calendars, locales, helpers=False)
    print("   %-24s %6s bytes with the records, %6s bytes without: %d records, %s bytes" % (
        (" ".join(locales) or "(root only)") + ":", format(size(with_records), ","), format(size(without), ","),
        len(with_records.parents) - len(without.parents), format(size(with_records) - size(without), ",")))

print("-- cost 2: the manifest lists calendars and locales, not pairs. Every calendar goes to every locale.")
CASES = [
    ("gregorian for 5 locales, hebrew only for he", [(["gregorian"], FIVE), (["hebrew"], ["he"])]),
    ("gregorian for de, japanese only for ja", [(["gregorian"], ["de"]), (["japanese"], ["ja"])]),
    ("gregorian for 5 locales, islamic only for ar", [(["gregorian"], FIVE), (["islamic"], ["ar"])]),
]
for title, pairs in CASES:
    exact = union([cut(calendars, locales, helpers=False) for calendars, locales in pairs])
    calendars = sorted({name for names, _ in pairs for name in names})
    locales = sorted({locale for _, some in pairs for locale in some})
    crossed = cut(calendars, locales, helpers=False)
    print("   %-46s exact pairs %6s bytes, what the manifest ships %6s bytes (+%d)" % (
        title + ":", format(size(exact), ","), format(size(crossed), ","), size(crossed) - size(exact)))
