"""Compares the kind regions/preferences of the pack with ICU4C's supplementalData (icu4c/source/data/misc/
supplementalData.txt): for each region, the week rule (weekData: the first day and the days of the first week), the
hour cycle (timeData: preferred and allowed, also for a language in a region) and the preferred calendars
(calendarPreferenceData, all the calendars in order). A region that the table does not have takes the values of 001, as in ICU4C.

    python3 region_preferences_icu_data.py <Data/full.pack> <icu4c/source/data/misc/supplementalData.txt>
"""
import os
import re
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402


def main():
    full = tables.read_pack(sys.argv[1])
    own = full.tables["regions/preferences"].entries["und"]
    text = open(sys.argv[2], encoding="utf-8").read()
    # The parts of the file are read by patterns: Verification/icu_resource.py does not read int vectors, and joins
    # the strings of an array.
    block = text[text.index("    weekData{"):]
    block = block[:block.index("\n    }")]
    weeks = {region: [int(v) for v in values.replace(",", " ").split()]
             for region, values in re.findall(r"(\w+):intvector\{([^}]*)\}", block)}

    def ours(region, item, fallback=True):
        text = own.get(tables.region_preference_key(region, item))
        if text is None and fallback:
            text = own.get(tables.region_preference_key("001", item))
        return text.decode("utf-8") if isinstance(text, bytes) else text

    compared = different = 0
    shown = []

    def check(what, mine, theirs):
        nonlocal compared, different
        compared += 1
        if mine != theirs:
            different += 1
            if len(shown) < 10:
                shown.append("%s: ours %r, ICU4C %r" % (what, mine, theirs))

    for region, values in weeks.items():
        check("week " + region, ours(region, 0), "%d%d" % (values[0] - 1, values[1]))
    block = text[text.index("    timeData{"):]
    block = block[:block.index("\n    }")]
    for name, allowed, preferred in re.findall(r"(\w+)\{\s*allowed\{([^}]*)\}\s*preferred\{\"(\w+)\"\}", block):
        theirs = "%s|%s" % (preferred, " ".join(re.findall(r'"(\w+)"', allowed)))
        if "_" in name:
            language, region = name.split("_")
            list_ = ours(region, 2, fallback=False) or ""
            mine = dict(part.split("=", 1) for part in list_.split(";") if part).get(language)
            check("hours " + name, mine, theirs)
        else:
            check("hours " + name, ours(name, 1, fallback=False), theirs)
    block = text[text.index("    calendarPreferenceData{") + len("    calendarPreferenceData{"):]
    block = block[:block.index("\n    }")]
    for region, order in re.findall(r"(\w+)\{([^}]*)\}", block):
        check("calendar " + region, ours(region, 3, fallback=False), " ".join(re.findall(r'"([\w-]+)"', order)))
    print("compared: %d values. The same: %d. Different: %d" % (compared, compared - different, different))
    for line in shown:
        print("    " + line)


main()
