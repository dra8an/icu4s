"""The kind numbers/spellout: the rules of spelled-out numbers of a locale, CLDR's rbnf files (common/rbnf), in the
syntax of ICU's rule-based number format (overnight T23, decision 220). Key 0: the rule sets of the grouping
"SpelloutRules", key 1: those of "OrdinalRules" ("%digits-ordinal"), each "%name:" with its rules, in the order of the
file. The sets "%%lenient-parse" (a collation for parsing, which icu4s does not do: decision 220) are left out. A
locale with no file of its own has its parent's rules, as ICU4C finds its RBNFRules resource.
"""
import os
import re
from xml.etree import ElementTree

import cldr
import tables


def groupings(path):
    """The rule sets of each grouping of an rbnf file: {grouping: text}."""
    root = ElementTree.parse(path).getroot()
    out = {}
    for element in root.findall("./rbnf/rulesetGrouping"):
        sets, current = [], None
        for line in element.find("rbnfRules").text.split("\n"):
            line = line.strip()
            if not line or line.startswith("//"):
                continue
            if re.fullmatch(r"%%?[\w-]+:", line):
                current = [line[:-1], ""]
                sets.append(current)
            elif current is not None:
                current[1] += line
        out[element.get("type")] = "".join("%s:%s" % (name, rules) for name, rules in sets if not name.startswith("%%lenient-parse"))
    return out


class Spellout:
    kind = "numbers/spellout"

    def __init__(self, cldr_root):
        self.folder = os.path.join(cldr_root, "rbnf")

    def read(self, locale, root):
        pass

    def finish(self, locales):
        own = {}
        for name in sorted(os.listdir(self.folder)):
            if not name.endswith(".xml"):
                continue
            locale = cldr.locale_of_file(name[:-4])
            if locale not in locales.parents:
                continue
            found = groupings(os.path.join(self.folder, name))
            entries = {}
            if "SpelloutRules" in found:
                entries[0] = found["SpelloutRules"]
            if "OrdinalRules" in found:
                entries[1] = found["OrdinalRules"]
            if entries:
                own[locale] = entries
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(own, locales.parents)
        print("numbers/spellout: %d locales with rules, %d bytes of rules" % (
            len(table.entries), sum(len(v.encode("utf-8")) for e in table.entries.values() for v in e.values())))
        return table
