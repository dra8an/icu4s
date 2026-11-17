"""The kind names/regions: the display names of regions, from localeDisplayNames/territories."""
import re

import cldr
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
            if not cldr.usable(element, self.skipped):
                continue
            if not re.fullmatch(r"[A-Z]{2}|[0-9]{3}", code):
                self.skipped["bad code"] += 1
            else:
                names[tables.region_key(code)] = element.text

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("names/regions: %d names read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table
