#!/usr/bin/env python3
"""Writes Tests/Golden/cuts.json: what this implementation of the cut gives for a list of cuts.

The tests of the Swift implementation read the file and must get the same numbers of bytes
and of helper records. Run it again after a change of the data: python3 DataBuild/cut_reference.py
"""
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tables  # noqa: E402

ALL = sorted(tables.CALENDARS)
FIVE = ["de", "en", "ja", "sv", "es-MX"]
DATES = ["dates/names", "dates/patterns", "numbers"]


def request(locales, calendars=None, zones=None, currencies=None, units=None, converters=None, regions=None, recent_zones=None, types=None, ids=None,
            root=None, likely=None, styles=None):
    out = {"locales": locales, "calendars": calendars, "zones": zones, "currencies": currencies, "units": units, "converters": converters,
           "regions": regions, "recent_zones": recent_zones, "types": types, "ids": ids, "root": root, "likely": likely}
    if styles is not None:
        out["styles"] = styles
    return out


def measures(locales, units):
    """Numbers with a unit of measure: 3 kinds."""
    return {"numbers": request(locales), "plurals": request(locales), "units": request(locales, units=units)}


def money(locales, currencies):
    """Amounts of money: 3 kinds."""
    return {"numbers": request(locales), "plurals": request(locales), "currencies": request(locales, currencies=currencies)}


def with_zones(locales, zones):
    """Date formatting with time zones: 5 kinds."""
    result = formatting(locales, ["gregorian"])
    result["zones/rules"] = request([], zones=zones)
    result["zones/names"] = request(locales, zones=zones)
    return result


def names(regions, dates, calendars):
    return {"names/regions": request(regions), "dates/names": request(dates, calendars)}


def formatting(locales, calendars):
    result = {kind: request(locales, calendars) for kind in DATES}
    result["numbers"] = request(locales)
    return result


CUTS = [
    names(FIVE, FIVE, ["gregorian"]),
    names(["ja"], ["ja"], ["gregorian", "japanese"]),
    names(["ar", "he"], ["ar", "he"], ["hebrew", "islamic-umalqura"]),
    names(["zh-Hant-HK"], ["zh-Hant-HK"], ["chinese", "dangi"]),
    names(["th", "en-GB", "es-419"], ["th", "en-GB", "es-419"], ["buddhist"]),
    names(["de", "ja"], ["de", "ja"], ALL),
    names([], [], ["gregorian"]),
    # The 2 kinds ask for different locales, and they still share one list.
    names(["de", "fr", "es-AR"], ["ja", "pt-PT"], ["japanese"]),
    names(["en"], ["en-GB", "de-CH"], ["gregorian"]),
    # Date formatting: 3 kinds.
    formatting(FIVE, ["gregorian"]),
    formatting(["de"], ["gregorian"]),
    formatting(["ar-EG", "he", "th"], ["gregorian", "hebrew", "buddhist"]),
    formatting(["zh-Hant-TW", "haw"], ["gregorian", "chinese"]),
    dict(formatting(["en-US-posix", "fr-ML"], ["gregorian"]), **{"names/regions": request(["sv"])}),
    # Time zones: one zone, an alias, some zones, all zones.
    with_zones(["de"], ["Europe/Berlin"]),
    with_zones(FIVE, ["Asia/Kolkata", "US/Pacific", "Europe/Busingen", "UTC", "America/Indiana/Knox"]),
    with_zones(["en-GB", "ja"], None),
    with_zones(None, ["Europe/Berlin", "America/New_York"]),
    # Recent zones (decision 115): all other zones with their rules from 2020; some, with an alias and a zone that is also full.
    dict(with_zones(["de"], ["Europe/Berlin"]), **{"zones/rules": request([], zones=["Europe/Berlin"], recent_zones=["*"])}),
    dict(with_zones(FIVE, ["Asia/Kolkata", "US/Pacific"]),
         **{"zones/rules": request([], zones=["Asia/Kolkata", "US/Pacific"], recent_zones=["Asia/Tokyo", "Europe/Busingen", "US/Pacific", "Etc/UTC"])}),
    # Amounts of money: one currency, some currencies, all currencies.
    money(["de"], ["EUR"]),
    money(["en", "ja", "pt-CV"], ["USD", "JPY", "PTE", "XYZ"]),
    money(["fr-CA"], None),
    # Units of measure: one unit, some units (one with its category), all units.
    measures(["de"], ["meter"]),
    measures(["en", "ru", "sr-Latn-BA"], ["kilometer-per-hour", "duration-year", "celsius", "no-such-unit"]),
    measures(["fr-CA"], None),
    # Units with conversion: the list of simple units stays.
    dict(measures(["en-US", "de"], ["foot", "inch", "meter"]), **{"units/conversion": request(None)}),
    # Display names: the names of languages alone, and the 4 kinds of the name of a locale.
    {"names/languages": request(["de", "sr-Latn-BA"])},
    {"names/languages": request(["en-GB", "ja"]), "names/scripts": request(["en-GB", "ja"]), "names/regions": request(["en-GB", "ja"]),
     "names/locales": request(["en-GB", "ja"])},
    # Converters: some of them, none that the data has, all.
    {"converters": request(None, converters=["ibm-1252_P100-2000", "windows-936-2000", "euc-jp-2007", "no-such-converter"])},
    {"converters": request(None)},
    {"converters/names": request(None)},
    {"collation": request(["de", "sv", "zh-TW"]), "collation/types": request(["de", "zh-TW"], types=["phonebook", "pinyin", "search"])},
    {"collation/types": request(None, types=["emoji"])},
    # The other root (decision 168): the same tailorings, the root of collation/implicithan.
    {"collation": request(["de", "zh-TW"], root="implicithan"), "collation/types": request(["de"], types=["phonebook"])},
    {"transliteration": request(None, ids=["Greek-Latin", "Any-Latin", "Latin-ASCII"])},
    # Any name of ICU4C, with options; an extension-only converter brings the converter whose table it extends.
    {"converters": request(None, converters=["windows-1252", "Shift_JIS", "x-UTF-8", "ibm-1047-s390", "ibm-939_P120-1999", "ibm-1390,swaplfnl", "no-such"])},
    # Converters with states bring the tables that they read.
    {"converters": request(None, converters=["ISO-2022-JP-2", "ISO_2022,locale=zh,version=1", "csISO2022KR", "HZ-GB-2312", "LMBCS-1", "COMPOUND_TEXT"])},
    # Date intervals: one locale and calendar; some locales with calendars that fall back to others.
    {"dates/intervals": request(["de"], calendars=["gregorian"])},
    {"dates/intervals": request(["ja", "th", "ar-EG"], calendars=["japanese", "buddhist", "islamic-umalqura"])},
    # Relative dates: one locale, some locales with their parents.
    {"dates/relative": request(["de"])},
    {"dates/relative": request(["en-GB", "pt-AO", "sr-Latn-BA"]), "plurals": request(["en-GB", "pt-AO", "sr-Latn-BA"])},
    # The preferences of regions (the keyword rg): some regions, none (an empty table), all; with date formatting.
    {"regions/preferences": request(None, regions=["GB", "TH", "ES"], likely=False)},
    {"regions/preferences": request(None, regions=[], likely=False)},
    {"regions/preferences": request(None, likely=False)},
    {"regions/preferences": request(None, likely=True)},
    {"segmentation/dictionaries": request(["th", "en"])},
    {"segmentation/dictionaries": request(["de"])},
    {"segmentation/dictionaries": request(["zh-Hant-TW", "th"])},
    {"segmentation/sentence/abbreviations": request(["en-GB", "de-AT", "ja"])},
    {"names/person": request(["en-AU", "ja", "zh-Hant-TW"])},
    {"locales/transforms": request(["de"])},
    {"units": request(["de", "fi"], units=["year", "month", "week", "day", "hour", "minute", "second", "millisecond", "microsecond", "nanosecond"])},
    {"regions/preferences": request(None, regions=["GB"], likely=True)},
    dict(formatting(["de"], ["gregorian"]), **{"regions/preferences": request(None, regions=["DE", "001", "XX"], likely=False)}),
    # Lists: one locale; locales with their parents (es-MX: es-419 and es; he: the Hebrew rule; en-IN: en-001); all.
    # The spelled-out numbers cut by style (overnight T25): one style; gender and case; a wildcard; the ordinal digits;
    # several styles with their plurals and numbers; all.
    {"numbers/spellout": request(["de"], styles=["cardinal"])},
    {"numbers/spellout": request(["ru", "pl", "de-CH"], styles=["ordinal/feminine", "cardinal/-/genitive", "cardinal/masculine/instrumental"])},
    {"numbers/spellout": request(None, styles=["cardinal/*/*"])},
    {"numbers/spellout": request(["en", "fr", "ar"], styles=["digitsOrdinal"])},
    {"numbers/spellout": request(FIVE, styles=["cardinal", "year", "ordinal", "digitsOrdinal"]), "plurals": request(FIVE), "numbers": request(FIVE)},
    {"numbers/spellout": request(None, styles=["*"])},
    {"lists": request(["de"])},
    {"lists": request(["es-MX", "he", "en-IN"])},
    {"lists": request(None)},
    # All 4 kinds, all locales, one calendar. And everything.
    dict(formatting(None, ["gregorian"]), **{"names/regions": request(None)}),
    dict(formatting(None, None), **{"names/regions": request(None)}),
]

full = tables.read_pack(os.path.join(HERE, "..", "Data", "full.pack"))
result = []
for requests in CUTS:
    cut, helpers = full.cut(requests)
    sizes = {kind: len(table.to_bytes(cut.locales)) for kind, table in cut.tables.items()}
    result.append({"requests": requests, "helpers": helpers, "locales": len(cut.locales.parents),
                   "list": len(cut.locales.to_bytes()), "tables": sizes, "crc": __import__("zlib").crc32(cut.to_bytes())})
with open(os.path.join(HERE, "..", "Tests", "Golden", "cuts.json"), "w") as output:
    json.dump(result, output, indent=1, sort_keys=True)
    output.write("\n")
print("wrote %d cuts" % len(result))
for one in result[:1] + result[9:11]:
    print("  list %d bytes, %d helpers, tables %s" % (one["list"], one["helpers"], one["tables"]))
