"""The kind gender: the gender of a list of persons in a language (CLDR's supplemental/genderList.xml, personList; the
data of ICU4C's GenderInfo, misc/genderList.txt). Key 0: "0" neutral, "1" mixedNeutral, "2" maleTaints, for each
locale that CLDR lists; the module Gender looks up by truncation, as ICU4C's GenderInfo (ulocimp_getParent), and a
locale that is not found is neutral. Decision 138.
"""
import os
import re

import tables

STYLES = {"neutral": "0", "mixedNeutral": "1", "maleTaints": "2"}


class Gender:
    kind = "gender"

    def __init__(self, cldr_root):
        self.path = os.path.join(cldr_root, "supplemental", "genderList.xml")

    def read(self, locale, root):
        pass

    def finish(self, locales):
        entries = {}
        text = open(self.path, encoding="utf-8").read()
        for style, names in re.findall(r'<personList type="(\w+)" locales="([^"]*)"', text):
            for name in names.split():
                entries[name.replace("_", "-")] = {0: STYLES[style]}
        table = tables.Table(self.kind)
        table.entries = entries
        print("gender: %d locales" % len(entries))
        return table
