"""The kind plurals: the plural rules of each locale, for cardinal numbers ("1 day", "2 days") and for
ordinal numbers ("1st", "2nd").

From common/supplemental/plurals.xml and ordinals.xml of CLDR. A key is 16 bits:

    0   the rules for cardinal numbers
    1   the rules for ordinal numbers
    2   the plural ranges of the language (pluralRanges.xml): the plural form of a range of 2 numbers ("1–2 days"),
        by the forms of its 2 ends. 3 digits for each pair that the language has: the start, the end, the result
        (0 zero, 1 one, 2 two, 3 few, 4 many, 5 other). A pair that is not there gives "other". ICU4C finds them by
        the language of the identifier alone.

A value is the rules of all categories but "other", which has no rule: "one:i = 1 and v = 0;few:n % 10 = 2..4".
The order is zero, one, two, few, many. A locale with only "other" has an empty text.

CLDR has the rules for languages ("en", "pt-PT"). ICU4C finds the rules of a locale by its identifier
without its last part, again and again (not by the parent of the locale: "zh-Hant" has the rules of
"zh"). The table has the rules that ICU4C finds for each locale, as an entry of the locale where they
are not the rules that its parent has.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

CATEGORIES = ["zero", "one", "two", "few", "many"]


def rules_of(path):
    """locale -> the rule text, for the locales that the file names."""
    result = {}
    for rules in ElementTree.parse(path).getroot().findall("./plurals/pluralRules"):
        parts = {}
        for rule in rules.findall("pluralRule"):
            if rule.get("count") == "other":
                continue
            if rule.get("count") not in CATEGORIES:
                sys.exit("a plural category with no code: %s" % rule.get("count"))
            # The samples after "@" are not a part of the rule.
            parts[rule.get("count")] = " ".join(rule.text.split("@")[0].split())
        text = ";".join("%s:%s" % (name, parts[name]) for name in CATEGORIES if name in parts)
        if not re.fullmatch(r"[a-z0-9 :;=!%.,]*", text):
            sys.exit("a plural rule in a form that the reader does not know: %s" % text)
        for locale in rules.get("locales").split():
            result[cldr.locale_of_file(locale)] = text
    return result


class Plurals:
    kind = "plurals"

    def __init__(self, cldr_folder):
        folder = os.path.join(cldr_folder, "supplemental")
        self.rules = [rules_of(os.path.join(folder, "plurals.xml")), rules_of(os.path.join(folder, "ordinals.xml"))]
        forms = CATEGORIES + ["other"]
        self.ranges = {}
        for group in ElementTree.parse(os.path.join(folder, "pluralRanges.xml")).getroot().findall("./plurals/pluralRanges"):
            text = "".join("%d%d%d" % (forms.index(r.get("start")), forms.index(r.get("end")), forms.index(r.get("result")))
                           for r in group.findall("pluralRange"))
            for language in group.get("locales").split():
                self.ranges[language] = text

    def read(self, locale, root):
        pass

    def rule_for(self, kind, locale):
        """The rules that ICU4C finds: of the identifier, or of the identifier without its last parts. Root has none."""
        name = locale
        while True:
            if name in self.rules[kind] and name != "und":
                return self.rules[kind][name]
            if "-" not in name:
                return ""
            name = name.rsplit("-", 1)[0]

    def finish(self, locales):
        own = {locale: {kind: self.rule_for(kind, locale) for kind in (0, 1)} for locale in locales.parents}
        for locale in locales.parents:
            own[locale][2] = self.ranges.get(locale.split("-")[0], "")
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(own, locales.parents)
        print("plurals: %d and %d locales of CLDR with rules, %d different rules" % (
            len(self.rules[0]), len(self.rules[1]), len(set(self.rules[0].values()) | set(self.rules[1].values()))))
        return table
