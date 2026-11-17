"""Compares the kind units/conversion of the pack with the unit data of ICU4C (icu4c/source/data/misc/units.txt):
the conversion of each simple unit, the quantities, and the unit preferences.

    python3 units_conversion_icu_data.py <Data/full.pack> <icu4c/source/data/misc/units.txt>
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tables  # noqa: E402
from icu_resource import parse  # noqa: E402

full = tables.read_pack(sys.argv[1])
ours = full.tables["units/conversion"].entries["und"]
_, tree = parse(open(sys.argv[2], encoding="utf-8").read())
same = different = 0
problems = []


def check(what, mine, theirs):
    global same, different
    if mine == theirs:
        same += 1
    else:
        different += 1
        problems.append("    %s: ours %r, ICU4C %r" % (what, mine, theirs))


units = tree["convertUnits"]
for unit, info in units.items():
    number = tables.unit_number(unit)
    check(unit + " target", ours.get(number << 8), "%s %s" % (unit, info["target"]))
    check(unit + " factor", ours.get(number << 8 | 1), info.get("factor", "").replace(" ", "") or None)
    check(unit + " offset", ours.get(number << 8 | 2), info.get("offset"))
    check(unit + " special", ours.get(number << 8 | 3), info.get("special"))
    check(unit + " systems", ours.get(number << 8 | 4), info.get("systems"))
check("the number of units", len([key for key in ours if key < 0x10000000 and key & 255 == 0]), len(units))
for item in tree["unitQuantities"][""]:
    (base, quantity), = item.items()
    check("the quantity of " + base, ours.get(0x80000000 | tables.name_number(base)), "%s %s" % (base, quantity))
count = 0
for category, usages in tree["unitPreferenceData"].items():
    check("category " + category, ours.get(0x20000000 | tables.name_number(category)), category)
    for usage, regions in usages.items():
        check("usage " + usage, ours.get(0x10000000 | tables.name_number(category + " " + usage)), category + " " + usage)
        for region, preferences in regions.items():
            name = "%s %s %s" % (category, usage, region)
            text = ";".join("%s,%s,%s" % (one["unit"], one.get("geq", ""), one.get("skeleton", "")) for one in preferences[""])
            check(name, ours.get(0x40000000 | tables.name_number(name)), name + "\t" + text)
            count += 1
check("the number of preferences", len([key for key in ours if key & 0xF0000000 == 0x40000000]), count)
print("the conversion data of ICU4C: compared %d values. The same: %d. Different: %d" % (same + different, same, different))
for line in problems[:12]:
    print(line)
