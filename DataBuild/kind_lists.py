"""The kind lists: the patterns of lists ("{0}, {1}", "{0} and {1}"), from listPatterns of CLDR.

A key is 16 bits: the style (tables.LIST_STYLES: 0 standard, 1 standard-short, ... 8 unit-narrow) << 4, then the part:
0 start, 1 middle, 2 end, 3 the pattern of 2 items. Part 15, in root only: the alias of the style, the style whose
patterns are looked up again from the first locale when a part is missing ("or-narrow" is "or-short"). This is how
ICU4C finds the patterns of a style (ListFormatter::loadListFormatInternal): each part from the first locale of the
chain that has it, then the missing parts the same way from the style of root's alias.
"""
import re

import cldr
import tables

PARTS = {"start": 0, "middle": 1, "end": 2, "2": 3}
ALIAS = 15


class Lists:
    kind = "lists"

    def __init__(self):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "unknown": 0}

    def read(self, locale, root):
        patterns = self.own.setdefault(locale, {})
        for group in root.findall("./listPatterns/listPattern"):
            name = group.get("type") or "standard"
            if name not in tables.LIST_STYLES:
                self.skipped["unknown"] += 1
                continue
            style = tables.LIST_STYLES.index(name)
            alias = group.find("alias")
            if alias is not None:
                # path="../listPattern[@type='or-short']", or "../listPattern" for the standard style.
                target = re.search(r"@type='([^']+)'", alias.get("path"))
                patterns[style << 4 | ALIAS] = target.group(1) if target else "standard"
                continue
            for part in group.findall("listPatternPart"):
                if part.get("type") not in PARTS:
                    self.skipped["unknown"] += 1
                elif cldr.usable(part, self.skipped):
                    patterns[style << 4 | PARTS[part.get("type")]] = part.text

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("lists: %d patterns read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table
