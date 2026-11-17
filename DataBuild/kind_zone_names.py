"""The kind zones/names: what date formatting needs to write a time zone.

From common/main of CLDR (timeZoneNames of each locale): the formats ("GMT{0}", "+HH:mm;-HH:mm"),
the names of zones and of metazones. From common/supplemental/metaZones.xml: which metazone a
zone is in, and when. From common/bcp47/timezone.xml: the identifier of CLDR for a zone, and
the short identifier.

Keys: 32 bits. The set is in the bits 16 to 23, the item in the bits 0 to 15.

    set 0   the formats of the locale: item 0 hour format, 1 GMT format, 2 GMT zero format,
            3 region format, 4 region format for daylight time, 5 region format for standard time,
            6 fallback format, 7 GMT unknown format.
            Item 8 is the region of a locale that has no region in its identifier ("US" for "en"), from the
            likely subtags of CLDR: the generic name of a zone depends on it.
    set 1   the exemplar city of a zone. The item is the index of the zone in the strings of the section.
    set 2 to 7   the names of a zone: long generic, long standard, long daylight, short generic,
            short standard, short daylight. The item is the index of the zone.
    set 8 to 13  the names of a metazone, in the same order. The item is the index of the metazone:
            a metazone is in the strings with a "+" before its name ("+Europe_Central").
    In root only, the same for every locale:
    set 14  the metazones of a zone: "name" or "name,from,to" (seconds from 1970, empty for open),
            one for each period, with ";" between them
    set 15  the identifier of CLDR for an identifier of the tz database, when it is another one
            ("Asia/Kolkata" is "Asia/Calcutta" in CLDR; "US/Eastern" is "America/New_York")
    set 16  the short identifier of a zone ("deber")
    set 17  the zone of a metazone for a region: the item is the index of the metazone,
            the value is "001=Europe/Paris;AD=Europe/Andorra;..."
    set 18  the region of a zone ("DE"), with "!" after it when the zone stands for the whole region
            ("DE!" for Europe/Berlin): the only zone of the region, or its primary zone in CLDR.
            Only the zones with the identifier of CLDR have it, and only those in a region.
    In each locale:
    set 19  the name of a region, for the generic name of a zone ("Germany Time"). The item is the index
            of the region: a region is in the strings with "=" before its code ("=DE"). Only the regions
            of the zones. These names are also in the kind names/regions; they are here so that an app
            with some zones ships only the names of their regions.

The section is the list of strings, as in zones/rules.
"""
import calendar
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

HERE = os.path.dirname(os.path.abspath(__file__))
FORMATS = ["hourFormat", "gmtFormat", "gmtZeroFormat", "regionFormat", "regionFormat-daylight", "regionFormat-standard",
           "fallbackFormat", "gmtUnknownFormat"]
NAMES = [("long", "generic"), ("long", "standard"), ("long", "daylight"), ("short", "generic"), ("short", "standard"), ("short", "daylight")]


def seconds_of(text):
    """ "1990-05-05 21:00" in UTC, as seconds from 1970. """
    date, _, time = text.partition(" ")
    year, month, day = (int(part) for part in date.split("-"))
    parts = [int(part) for part in (time or "00:00").split(":")] + [0]
    return calendar.timegm((year, month, day, parts[0], parts[1], parts[2]))


class ZoneNames:
    kind = "zones/names"

    def __init__(self, cldr_folder, zone_rules):
        self.cldr_folder = cldr_folder
        self.own = {}      # locale -> {(set, name of a zone or "+" metazone, or an item number): text}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.root = {}
        # The identifiers of CLDR: the first alias of each type is the identifier, the others are other names of it.
        canonical, short = {}, {}
        bcp47 = ElementTree.parse(os.path.join(cldr_folder, "bcp47", "timezone.xml")).getroot()
        for element in bcp47.findall("./keyword/key[@name='tz']/type"):
            if not element.get("alias"):
                continue
            aliases = element.get("alias").split()
            short[aliases[0]] = element.get("name")
            for alias in aliases:
                canonical[alias] = aliases[0]
        # An identifier of the tz database that CLDR does not know: the identifier of the zone that it is an alias of.
        for name, zone in zone_rules.zones.items():
            if name not in canonical and isinstance(zone, int) and zone_rules.names[zone] in canonical:
                canonical[name] = canonical[zone_rules.names[zone]]
        self.canonical = canonical
        for name, target in canonical.items():
            if name != target:
                self.root[(15, name)] = target
        for name, code in short.items():
            self.root[(16, name)] = code
        # The metazones.
        meta = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "metaZones.xml")).getroot()
        for zone in meta.findall("./metaZones/metazoneInfo/timezone"):
            periods = []
            for use in zone.findall("usesMetazone"):
                if use.get("from") or use.get("to"):
                    periods.append("%s,%s,%s" % (use.get("mzone"), seconds_of(use.get("from")) if use.get("from") else "",
                                                 seconds_of(use.get("to")) if use.get("to") else ""))
                else:
                    periods.append(use.get("mzone"))
            self.root[(14, zone.get("type"))] = ";".join(periods)
        regions = {}
        for element in meta.findall("./metaZones/mapTimezones/mapZone"):
            regions.setdefault(element.get("other"), []).append("%s=%s" % (element.get("territory"), element.get("type")))
        for metazone, zones in regions.items():
            self.root[(17, "+" + metazone)] = ";".join(sorted(zones))
        # The region of each zone, as ICU4C finds it: the region of the zone in the tz database. A zone stands
        # for its region when it is the only zone of the region with an identifier of CLDR, or the primary zone.
        primary = {element.get("iso3166"): element.text for element in meta.findall("./primaryZones/primaryZone")}
        of_region = {}
        for name in zone_rules.names:
            if canonical.get(name, name) == name and zone_rules.regions[name] != "001":
                of_region.setdefault(zone_rules.regions[name], []).append(name)
        self.zone_regions = set(of_region)
        for region, zones in of_region.items():
            for name in zones:
                self.root[(18, name)] = region + ("!" if len(zones) == 1 or primary.get(region) == name else "")

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        for element in root.findall("./localeDisplayNames/territories/territory"):
            if element.get("type") in self.zone_regions and element.get("alt") is None and cldr.usable(element, self.skipped):
                entries[(19, "=" + element.get("type"))] = element.text or ""
        names = root.find("./dates/timeZoneNames")
        if names is None:
            return
        for element in names:
            if element.tag in FORMATS or element.tag == "regionFormat":
                name = element.tag + ("-" + element.get("type") if element.get("type") else "")
                if name in FORMATS and cldr.usable(element, self.skipped):
                    entries[(0, FORMATS.index(name))] = element.text or ""
        for tag, prefix, first in (("zone", "", 2), ("metazone", "+", 8)):
            for zone in names.findall(tag):
                name = prefix + zone.get("type")
                if tag == "zone":
                    for element in zone.findall("exemplarCity"):
                        if cldr.usable(element, self.skipped):
                            entries[(1, name)] = element.text or ""
                for index, (length, kind) in enumerate(NAMES):
                    for element in zone.findall("./%s/%s" % (length, kind)):
                        if cldr.usable(element, self.skipped):
                            # "No value": an empty text. English of the world has it for "EST", so that the
                            # name of the United States is not inherited. A lookup stops at it and finds no name.
                            entries[(first + index, name)] = "" if element.text == cldr.NO_VALUE else element.text or ""

    def finish(self, locales):
        self.own["und"].update(self.root)
        for locale, region in cldr.regions_of(self.cldr_folder, locales.parents, root_region=None).items():
            if tables.region_of_identifier(locale) is None:
                self.own.setdefault(locale, {})[(0, 8)] = region
        strings = sorted({item for entries in self.own.values() for (_, item) in entries if isinstance(item, str)},
                         key=lambda name: name.encode("utf-8"))
        index = {name: i for i, name in enumerate(strings)}
        if len(strings) > 65535:
            sys.exit("too many zones and metazones")
        keyed = {locale: {a_set << 16 | (index[item] if isinstance(item, str) else item): text for (a_set, item), text in entries.items()}
                 for locale, entries in self.own.items()}
        table = tables.Table(self.kind)
        table.strings = strings
        table.entries = cldr.without_inherited(keyed, locales.parents)
        print("zones/names: %d values read, %d zones and metazones, skipped: %s" % (
            sum(len(v) for v in self.own.values()), len(strings), self.skipped))
        return table
