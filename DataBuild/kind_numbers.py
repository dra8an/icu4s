"""The kind numbers, first part: the numbering systems of each locale, and the digits of each system."""
import os
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

OTHERS = {"native": 1, "traditional": 2, "finance": 3}


class Numbers:
    kind = "numbers"

    def __init__(self, cldr_folder):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.digits = {}
        root = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "numberingSystems.xml")).getroot()
        for element in root.findall("./numberingSystems/numberingSystem"):
            name = element.get("id")
            if name not in tables.NUMBERING_SYSTEMS:
                sys.exit("a numbering system with no code: %s. Add it at the end of NUMBERING_SYSTEMS in tables.py" % name)
            if element.get("type") == "numeric":
                self.digits[name] = element.get("digits")

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        for element in root.findall("./numbers/defaultNumberingSystem"):
            if cldr.usable(element, self.skipped):
                entries[tables.number_key(None, 0, 0)] = element.text
        for element in root.findall("./numbers/otherNumberingSystems/*"):
            if element.tag in OTHERS and cldr.usable(element, self.skipped):
                entries[tables.number_key(None, 0, OTHERS[element.tag])] = element.text
        for symbols in root.findall("./numbers/symbols"):
            system = symbols.get("numberSystem")
            if symbols.find("alias") is not None:
                # Only root has these, and each says "the symbols of latn". The reader has this rule.
                if locale != "und" or symbols.find("alias").get("path") != "../symbols[@numberSystem='latn']":
                    sys.exit("%s: an alias of number symbols that the reader does not know" % locale)
                continue
            for element in symbols:
                if element.tag in tables.NUMBER_SYMBOLS and cldr.usable(element, self.skipped):
                    entries[tables.number_key(system, 2, tables.NUMBER_SYMBOLS.index(element.tag))] = element.text or ""
        if locale == "und":
            for name, digits in self.digits.items():
                entries[tables.number_key(name, 1, 0)] = digits

    def finish(self, locales):
        for locale, entries in self.own.items():
            for key, name in entries.items():
                if key >> 24 == 0 and name not in tables.NUMBERING_SYSTEMS:
                    sys.exit("%s names a numbering system with no code: %s" % (locale, name))
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("numbers: %d systems with digits, %d values read (numbering systems and symbols), skipped: %s" % (
            len(self.digits), sum(len(v) for v in self.own.values()) - len(self.digits), self.skipped))
        return table
