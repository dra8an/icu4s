"""The kind regions/preferences: what a region prefers for dates (the week, the hour cycle, the calendar), for the keyword
rg of a locale ("en-US-u-rg-gbzzzz": English with the preferences of the United Kingdom). From CLDR's supplemental data
(weekData, timeData, calendarPreferenceData), as ICU4C's supplementalData resource. The kind has no locales: every entry
is in root. A locale without the keyword has these values already, in the kind dates/names, computed for its region.

A key is 16 bits: region << 2 | item.

    region      1 to 676 for a region of 2 letters ("AA" is 1, "AB" 2, ...); 677 + the number for a region of 3 digits
                ("001" is 678). 0 is for the table as a whole.
    item 0      the week rule: 2 digits, the first day of the week (0 Sunday to 6 Saturday) and the days that the first
                week of a year must have, with the values of the world for what CLDR does not give for the region.
                Only the regions that CLDR gives a value for, and 001.
    item 1      the hour cycle: the preferred hour letter and the allowed forms, "H|H h hB".
    item 2      the hour cycles of languages in the region (CLDR's "ca_ES"): "ca=H|H hB;gl=H|H hB".
    item 3      the calendars that the region prefers, in order: "persian gregorian islamic islamic-civil islamic-tbla".
    key 0       the regions that ICU4C accepts in the keyword rg (RegionValidateMap): 676 bits, one for each region of 2
                letters ("AA" is bit 0), as 169 hexadecimal digits, the lowest bits first. These are the regions of
                CLDR's territory containment that are neither deprecated nor groupings (257 in CLDR 49).
    key 1       the likely region of a language, a language and a script, or a script alone (CLDR's likely subtags, for
                ICU4C's addLikelySubtags at run time: the week and the hour cycle of an identifier with no region that
                the data does not have, "dv" is MV, "und-Hira" JP, "en-Shaw" GB; overnight T5, decision 202), in bytes:
                u16 count R of regions, then R regions of 3 bytes (2 ASCII letters and a 0, or 3 digits: "001"); u16 the region of "und" (index); 676 bytes, one
                for each language of 2 letters ("aa" first; 0: none, else 1 + the index of its region); a bitmap of the
                17,576 languages of 3 letters ("aaa" is bit 0; 275 words of 64 bits, the lowest bits first), u16 the
                count of bits set before each word (275), and 1 + the index of the region of each language whose bit is
                set, in order; u16 count S, then S records of 8 bytes, sorted: the language (3 bytes, "und" or the code
                with 0 after it), the script (4 bytes), 1 + the index of the region. Only the apps whose configuration
                asks for it get this key ({"keys": {"likely-subtags": ["on"]}}; the cut leaves it out otherwise).

No section.
"""
import os
import sys
import xml.etree.ElementTree as ElementTree

import tables

DAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
WEEK, HOURS, LANGUAGE_HOURS, CALENDAR = 0, 1, 2, 3


class RegionPreferences:
    kind = "regions/preferences"

    def __init__(self, cldr_folder):
        root = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalData.xml")).getroot()
        first_day, min_days = {}, {}
        for element in root.findall("./weekData/firstDay"):
            if not element.get("alt"):
                for region in element.get("territories").split():
                    first_day[region] = DAYS.index(element.get("day"))
        for element in root.findall("./weekData/minDays"):
            if not element.get("alt"):
                for region in element.get("territories").split():
                    min_days[region] = int(element.get("count"))
        self.entries = {}
        for region in set(first_day) | set(min_days):
            self.entries[tables.region_preference_key(region, WEEK)] = "%d%d" % (first_day.get(region, first_day["001"]),
                                                                                 min_days.get(region, min_days["001"]))
        by_language = {}
        for element in root.findall("./timeData/hours"):
            value = "%s|%s" % (element.get("preferred"), element.get("allowed"))
            for name in element.get("regions").split():
                if "_" in name:
                    language, region = name.split("_")
                    by_language.setdefault(region, []).append("%s=%s" % (language, value))
                else:
                    self.entries[tables.region_preference_key(name, HOURS)] = value
        for region, values in by_language.items():
            self.entries[tables.region_preference_key(region, LANGUAGE_HOURS)] = ";".join(sorted(values))
        for element in root.findall("./calendarPreferenceData/calendarPreference"):
            for region in element.get("territories").split():
                self.entries[tables.region_preference_key(region, CALENDAR)] = " ".join(element.get("ordering").split())
        # The regions that ICU4C accepts in rg.
        groups = root.findall("./territoryContainment/group")
        group_names = {group.get("type") for group in groups}
        valid = set()
        for group in groups:
            if group.get("status") in ("deprecated", "grouping"):
                continue
            valid |= {code for code in group.get("contains").split() if len(code) == 2 and code not in group_names}
        bits = 0
        for code in valid:
            bits |= 1 << ((ord(code[0]) - 65) * 26 + ord(code[1]) - 65)
        self.entries[0] = "".join("%x" % (bits >> (4 * i) & 15) for i in range(169))
        self.valid = valid
        self.entries[1] = likely_regions(os.path.join(cldr_folder, "supplemental", "likelySubtags.xml"))

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = {"und": self.entries}
        print("regions/preferences: %d entries, %d regions valid for rg" % (len(self.entries), len(self.valid)))
        return table


def likely_regions(path):
    """Key 1: the likely region of each language, language and script, and script alone (see the head of this file)."""
    import struct
    root = ElementTree.parse(path).getroot()
    language_region, script_region = {}, {}
    und = None
    for element in root.findall("./likelySubtags/likelySubtag"):
        source, target = element.get("from").split("_"), element.get("to").split("_")
        region = target[-1]
        if len(source) == 1:
            if source[0] == "und":
                und = region
            else:
                language_region[source[0]] = region
        elif len(source) == 2 and len(source[1]) == 4:
            script_region[(source[0], source[1])] = region
    regions = sorted(set(language_region.values()) | set(script_region.values()) | {und})
    assert all((len(r) == 2 and r.isalpha()) or (len(r) == 3 and r.isdigit()) for r in regions), regions
    index = {r: i for i, r in enumerate(regions)}
    out = bytearray(struct.pack("<H", len(regions)) + b"".join(r.encode("ascii").ljust(3, b"\0") for r in regions)
                    + struct.pack("<H", index[und]))
    two = bytearray(676)
    bits = [0] * 275
    three = {}
    for language, region in language_region.items():
        if len(language) == 2 and language.isalpha():
            two[(ord(language[0]) - 97) * 26 + ord(language[1]) - 97] = index[region] + 1
        elif len(language) == 3 and language.isalpha():
            n = (ord(language[0]) - 97) * 676 + (ord(language[1]) - 97) * 26 + ord(language[2]) - 97
            bits[n >> 6] |= 1 << (n & 63)
            three[n] = index[region] + 1
    out += two
    for word in bits:
        out += struct.pack("<Q", word)
    before = 0
    for word in bits:
        out += struct.pack("<H", before)
        before += bin(word).count("1")
    out += bytes(three[n] for n in sorted(three))
    records = sorted(script_region.items())
    out += struct.pack("<H", len(records))
    for (language, script), region in records:
        assert len(language) <= 3 and len(script) == 4
        out += language.encode("ascii").ljust(3, b"\0") + script.encode("ascii") + bytes([index[region] + 1])
    return bytes(out)
