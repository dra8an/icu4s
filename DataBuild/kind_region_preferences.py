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

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = {"und": self.entries}
        print("regions/preferences: %d entries, %d regions valid for rg" % (len(self.entries), len(self.valid)))
        return table
