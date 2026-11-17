"""The kind units/conversion: how units are converted, and which unit a region prefers for a usage.

From common/supplemental/units.xml of CLDR (convertUnits, unitQuantities, unitPreferenceData). The kind has no
locales: every entry is in root.

A key is 32 bits. Each text starts with the name that the key is made from, so the library can check that an entry
is the one that it asked for (2 names can have one number only if the data build did not stop, which it does).

    unit << 8 | field           a simple unit (the number of tables.unit_number()):
                                field 0     the unit and its base unit: "foot meter"
                                field 1     the factor to the base unit, as CLDR writes it: "ft_to_m"
                                field 2     the offset: "273.15" (temperature)
                                field 3     a special scale in the place of the factor: "beaufort"
                                field 4     the systems of the unit: "ussystem uksystem"
    0x80000000 | number         the quantity of a base unit: "meter-per-second speed". The number is of 24 bits
                                (tables.name_number()) from the base unit.
    0x40000000 | number         the units of a quantity for a usage in a region, the first for the largest numbers:
                                "length person-height US\\tfoot-and-inch,3,;inch,," - each unit with the least
                                number that it is for, and a number skeleton for its precision. The number is
                                from "length person-height US".
    0x20000000 | number         a quantity that has preferences: "length"
    0x10000000 | number         a quantity and a usage that have preferences: "length person-height"

No section.
"""
import os
import sys
import xml.etree.ElementTree as ElementTree

import tables


class UnitConversion:
    kind = "units/conversion"

    def __init__(self, cldr_folder):
        self.entries = {}
        root = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "units.xml")).getroot()
        for element in root.iter("convertUnit"):
            unit = tables.unit_number(element.get("source"))
            fields = ["%s %s" % (element.get("source"), element.get("baseUnit")), (element.get("factor") or "").replace(" ", ""),
                      element.get("offset") or "", element.get("special") or "", " ".join((element.get("systems") or "").split())]
            if not fields[1] and not fields[3]:
                fields[1] = "1"     # a unit that is its base unit
            for field, text in enumerate(fields):
                if text or field == 0:
                    self.put(unit << 8 | field, text, element.get("source"))
        for element in root.iter("unitQuantity"):
            self.put(0x80000000 | tables.name_number(element.get("baseUnit")), "%s %s" % (element.get("baseUnit"), element.get("quantity")),
                     element.get("baseUnit"))
        for group in root.iter("unitPreferences"):
            category, usage = group.get("category"), group.get("usage")
            by_region = {}
            for element in group.findall("unitPreference"):
                for region in element.get("regions").split():
                    by_region.setdefault(region, []).append("%s,%s,%s" % (element.text, element.get("geq") or "", element.get("skeleton") or ""))
            for region, units in by_region.items():
                name = "%s %s %s" % (category, usage, region)
                self.put(0x40000000 | tables.name_number(name), name + "\t" + ";".join(units), name)
            self.put(0x20000000 | tables.name_number(category), category, category)
            self.put(0x10000000 | tables.name_number(category + " " + usage), category + " " + usage, category + " " + usage)

    def put(self, key, text, name):
        if key in self.entries and self.entries[key] != text:
            sys.exit("units/conversion: %s and %s have the same number" % (name, self.entries[key]))
        self.entries[key] = text

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = {"und": self.entries}
        print("units/conversion: %d entries" % len(self.entries))
        return table
