"""The kind dates/relative: the texts of relative dates and times ("yesterday", "in 3 days", "last Monday"), and the
display names of the fields of a date ("day"), from dates/fields of each locale in CLDR, as ICU4C's `fields` resource.

A key is 32 bits: field << 16 | width << 8 | item.

    field   1 + its place in FIELDS ("era" is 1, "day" is 9, "sun" is 13)
    width   0 long, 1 short ("day-short"), 2 narrow ("day-narrow")
    item    0           the display name of the field (dn)
            1 to 7      a relative day, week, ...: the type -3 to 3 of CLDR is item 4 + type ("yesterday" is item 3)
            16 to 21    relativeTime "future", a plural form: 16 + 0 zero, 1 one, 2 two, 3 few, 4 many, 5 other
            24 to 29    relativeTime "past", the same
            32          relativePeriod ("the week of {0}")

How the library finds a text, as ICU4C's data gives it: the locale and its parents; then, as root says, the
narrow width is the short width and the short width is the long width (ICU4C's root has "day-narrow:alias{day-short}"),
so a table has no entry for it. A plural form that no width has is the form "other" of the long width: CLDR's files
mark such a form as inherited (↑↑↑), and CLDR resolves the mark through the widths first, then to "other".

No section.
"""
import sys

import cldr
import tables

FIELDS = ["era", "year", "quarter", "month", "week", "weekOfMonth", "day", "dayOfYear", "weekday", "weekdayOfMonth",
          "sun", "mon", "tue", "wed", "thu", "fri", "sat", "dayperiod", "hour", "minute", "second", "zone"]
WIDTHS = {"": 0, "short": 1, "narrow": 2}
PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5}
NAME, RELATIVE_ZERO, FUTURE, PAST, PERIOD = 0, 4, 16, 24, 32


def key(field, width, item):
    return (1 + FIELDS.index(field)) << 16 | width << 8 | item


class RelativeDates:
    kind = "dates/relative"

    def __init__(self):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "unknown field": 0}

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        for element in root.findall("./dates/fields/field"):
            name, _, width_name = element.get("type").partition("-")
            if name not in FIELDS or width_name not in WIDTHS:
                self.skipped["unknown field"] += 1
                continue
            width = WIDTHS[width_name]
            alias = element.find("alias")
            if alias is not None:
                # Root: narrow is short, short is long. The library has this rule in its code.
                expected = "../field[@type='%s']" % (name + "-short" if width == 2 else name)
                if locale != "und" or alias.get("path") != expected or width == 0:
                    sys.exit("%s: an alias of the field %s that the reader does not know" % (locale, element.get("type")))
                continue
            for child in element:
                if not cldr.usable(child, self.skipped):
                    continue
                if child.tag == "displayName":
                    entries[key(name, width, NAME)] = child.text or ""
                elif child.tag == "relative":
                    offset = int(child.get("type"))
                    if not -3 <= offset <= 3:
                        sys.exit("%s: a relative type %d" % (locale, offset))
                    entries[key(name, width, RELATIVE_ZERO + offset)] = child.text or ""
                elif child.tag == "relativeTime":
                    base = FUTURE if child.get("type") == "future" else PAST
                    for pattern in child.findall("relativeTimePattern"):
                        if cldr.usable(pattern, self.skipped):
                            entries[key(name, width, base + PLURALS[pattern.get("count")])] = pattern.text or ""
                elif child.tag == "relativePeriod":
                    entries[key(name, width, PERIOD)] = child.text or ""

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("dates/relative: %d texts read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table
