#!/usr/bin/env python3
"""Checks cuts of both tables against the full tables, for every locale of CLDR.

For a cut and a locale, a lookup reports "complete" or "not complete", as the Swift component does.
The check: when a lookup reports "complete", every text is the same as with the full table.
When it reports "not complete", every text comes from the locale that the full table would use
for it, if that locale is in the cut.

For dates/names, a cut is on the calendars and on the locales. The check covers every set and
every item of the calendars of the cut.

Usage: check_cut.py <full pack>
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402

full = {table.kind: table for table in tables.read_pack(open(sys.argv[1], "rb").read())}
ALL = sorted(tables.CALENDARS)
CUTS = [
    (["de", "en", "ja", "sv", "es-MX"], ["gregorian"]),
    (["ja"], ["gregorian", "japanese"]),
    (["ar", "he"], ["hebrew", "islamic-umalqura"]),
    (["zh-Hant-HK"], ["chinese", "dangi"]),
    (["th", "en-GB", "es-419"], ["buddhist"]),
    (["de", "ja"], ALL),
    ([], ["gregorian"]),
]


def check(table, cut, keys):
    cut = tables.Table.from_bytes(cut.to_bytes())   # through the bytes, as the app reads it
    complete = wrong = compared = 0
    for locale in table.parents:
        start = cut.start(locale)
        is_complete = start == locale and not cut.flags.get(start, 0)
        complete += is_complete
        for key in keys:
            expected, source = table.lookup(locale, key)
            got, _ = cut.lookup(start, key)
            compared += 1
            if is_complete and got != expected:
                wrong += 1
            elif not is_complete and source in cut.entries and cut.entries[source] and got != expected:
                wrong += 1
    return complete, compared, wrong


for locales, calendars in CUTS:
    name = "%s x %s" % (" ".join(locales) or "(root only)", " ".join(calendars) if len(calendars) < len(ALL) else "all calendars")
    table = full["dates/names"]
    by_calendar = table.cut_calendars(calendars)
    cut, whole, redirects = by_calendar.cut_locales(locales)
    groups = [tables.CALENDARS[calendar] << 8 | a_set for calendar in calendars for a_set in range(40)]
    keys = [group << 16 | item for group in groups for item in table.items(group)]
    complete, compared, wrong = check(table, cut, keys)
    print("dates/names   %-42s %7s bytes, %3d whole, %3d redirects: %4d of %d locales complete, %7d names compared, %d wrong" % (
        name, format(len(cut.to_bytes()), ","), whole, redirects, complete, len(table.parents), compared, wrong))
    table = full["names/regions"]
    cut, whole, redirects = table.cut_locales(locales)
    keys = sorted({key for entries in table.entries.values() for key in entries})
    complete, compared, wrong = check(table, cut, keys)
    print("names/regions %-42s %7s bytes, %3d whole, %3d redirects: %4d of %d locales complete, %7d names compared, %d wrong" % (
        " ".join(locales) or "(root only)", format(len(cut.to_bytes()), ","), whole, redirects, complete, len(table.parents), compared, wrong))
