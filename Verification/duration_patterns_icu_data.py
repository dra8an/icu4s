"""Compares the patterns of a duration in numbers (unit 40 of the kind units: "h:mm", "m:ss", "h:mm:ss") with the
durationUnits of ICU4C's unit data files (icu4c/source/data/unit/*.txt): for each locale and pattern, the value that
the lookup through the parents gives.

    python3 duration_patterns_icu_data.py <Data/full.pack> <icu4c/source/data/unit>
"""
import os
import re
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import kind_units  # noqa: E402
import tables  # noqa: E402


def main():
    full = tables.read_pack(sys.argv[1])
    table, locales = full.tables["units"], full.locales
    theirs = {}
    for name in os.listdir(sys.argv[2]):
        text = open(os.path.join(sys.argv[2], name), encoding="utf-8").read()
        if "durationUnits{" not in text:
            continue
        block = text[text.index("durationUnits{"):]
        block = block[:block.index("\n    }")]
        locale = name[:-4].replace("_", "-")
        theirs["und" if locale == "root" else locale] = dict(re.findall(r"(\w+)\{\"([^\"]*)\"\}", block))
    compared = different = 0
    for locale in sorted(locales.parents):
        for form, duration in enumerate(kind_units.DURATIONS):
            ours = table.lookup(locales, locale, tables.unit_key(kind_units.DURATION, 0, form))[0]
            ours = ours.decode("utf-8") if isinstance(ours, bytes) else ours
            expected = next((theirs[step][duration] for step in locales.chain(locale) if duration in theirs.get(step, {})), None)
            compared += 1
            if ours != expected:
                different += 1
                if different <= 10:
                    print("    %s %s: ours %r, ICU4C %r" % (locale, duration, ours, expected))
    print("compared: %d patterns (locales: %d). The same: %d. Different: %d" % (compared, len(locales.parents), compared - different, different))


main()
