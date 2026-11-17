#!/usr/bin/env python3
"""Checks cuts of the data set against the full data set, for every locale of the list.

For a cut, a kind and a locale, a lookup reports "complete" or "not complete", as the Swift
component does. The check: when a lookup reports "complete", every text is the same as with
the full data. When it reports "not complete", every text comes from the locale that the full
data would use for it, if that locale is in the cut.

A cut is on the calendars and on the locales. In the last cuts the 2 kinds ask for different
locales, and they still share one list.

Usage: check_cut.py <full pack>
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402

full = tables.read_pack(sys.argv[1])
ALL = sorted(tables.CALENDARS)
# (the locales of names/regions, the locales of dates/names, the calendars)
CUTS = [
    (["de", "en", "ja", "sv", "es-MX"], None, ["gregorian"]),
    (["ja"], None, ["gregorian", "japanese"]),
    (["ar", "he"], None, ["hebrew", "islamic-umalqura"]),
    (["zh-Hant-HK"], None, ["chinese", "dangi"]),
    (["th", "en-GB", "es-419"], None, ["buddhist"]),
    (["de", "ja"], None, ALL),
    ([], None, ["gregorian"]),
    (["de", "fr", "es-AR"], ["ja", "pt-PT"], ["japanese"]),
    (["en"], ["en-GB", "de-CH"], ["gregorian"]),
]


def keys_of(kind, calendars):
    table = full.tables[kind]
    if kind == "names/regions":
        return sorted({key for entries in table.entries.values() for key in entries})
    groups = [tables.CALENDARS[calendar] << 8 | a_set for calendar in calendars for a_set in range(40)]
    return [group << 16 | item for group in groups for item in table.items(group)]


for region_locales, date_locales, calendars in CUTS:
    date_locales = region_locales if date_locales is None else date_locales
    cut, helpers = full.cut({"names/regions": {"locales": region_locales},
                             "dates/names": {"locales": date_locales, "calendars": calendars}})
    size = len(cut.locales.to_bytes()) + sum(len(table.to_bytes(cut.locales)) for table in cut.tables.values())
    cut = cut.through_bytes()   # through the bytes, as the app reads it
    print("regions: %s | dates: %s x %s" % (" ".join(region_locales) or "(root only)", " ".join(date_locales) or "(root only)",
                                            " ".join(calendars) if len(calendars) < len(ALL) else "all calendars"))
    print("    %s bytes, a list of %d locales, %d of them helper records" % (format(size, ","), len(cut.locales.parents), helpers))
    for kind in ("names/regions", "dates/names"):
        table, smaller = full.tables[kind], cut.tables[kind]
        complete = wrong = compared = 0
        keys = keys_of(kind, calendars)
        for locale in full.locales.parents:
            start = cut.locales.start(locale)
            is_complete = cut.is_complete(kind, locale)
            complete += is_complete
            for key in keys:
                expected, source = table.lookup(full.locales, locale, key)
                got, _ = smaller.lookup(cut.locales, start, key)
                compared += 1
                if is_complete and got != expected:
                    wrong += 1
                elif not is_complete and source in smaller.entries and got != expected:
                    wrong += 1
        print("    %-14s %4d of %d locales complete, %7d names compared, %d wrong" % (kind, complete, len(full.locales.parents), compared, wrong))
