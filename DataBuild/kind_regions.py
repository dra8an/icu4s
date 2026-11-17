"""The kind names/regions: the display names of regions, from localeDisplayNames/territories.

A key is 16 bits: form (4 bits: tables.NAME_FORMS; 0 the name, 1 "short", 3 "variant"), then the region (11 bits):
2 letters as a number in base 26, or 676 + the 3 digits. Form 15: the context transforms (kind_display_names.py).
"""
import re

import cldr
import kind_display_names
import tables


class Regions:
    kind = "names/regions"

    def __init__(self):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "bad code": 0}

    def read(self, locale, root):
        names = self.own.setdefault(locale, {})
        for element in root.findall("./localeDisplayNames/territories/territory"):
            code = element.get("type")
            form = element.get("alt") or ""
            if form not in tables.NAME_FORMS:
                self.skipped["alt"] += 1
                continue
            if not cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                continue
            if not re.fullmatch(r"[A-Z]{2}|[0-9]{3}", code):
                self.skipped["bad code"] += 1
            else:
                names[tables.NAME_FORMS.index(form) << 11 | tables.region_key(code)] = element.text
        # Form 15: whether the name of a region gets a capital letter in a menu (item 0) or alone (item 1).
        kind_display_names.read_transforms(root, self.kind, names, self.skipped)

    def finish(self, locales):
        kind_display_names.drop_same_forms(self.own, locales, 11)
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("names/regions: %d names read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table
