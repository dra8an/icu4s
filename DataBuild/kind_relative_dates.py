"""The kind dates/relative: the texts of relative dates and times ("yesterday", "in 3 days", "last Monday"), and the
display names of the fields of a date ("day"), from dates/fields of each locale in CLDR, as ICU4C's `fields` resource.

A key is 32 bits: field << 16 | width << 8 | item.

    field   1 + its place in FIELDS ("era" is 1, "day" is 7, "sun" is 11)
    width   0 long, 1 short ("day-short"), 2 narrow ("day-narrow")
    item    0           the display name of the field (dn)
            1 to 7      a relative day, week, ...: the type -3 to 3 of CLDR is item 4 + type ("yesterday" is item 3)
            16 to 21    relativeTime "future", a plural form: 16 + 0 zero, 1 one, 2 two, 3 few, 4 many, 5 other
            24 to 29    relativeTime "past", the same
            32          relativePeriod ("the week of {0}")
            40          the fields sun to sat: the stand-alone name of the weekday in the Gregorian calendar, in the
                        width (wide, short "Su", narrow): ICU4C's text for the weekday with no direction ("Sunday"),
                        which it takes from DateFormatSymbols. From the kind dates/names, as that kind finds it.
            48          field 0, width 0: the pattern that joins a relative date and a time ("{1}, {0}"):
                        the medium "at time" date-time pattern of the calendar of the locale (the first that its
                        region prefers: Persian in AF and IR, Buddhist in TH), as ICU4C's getDateTimePattern takes it
                        for combineDateAndTime. From the kind dates/patterns.

How the library finds a text, as ICU4C does: the locale and its parents; then, as root says, the narrow width is
the short width and the short width is the long width (ICU4C's root has "day-narrow:alias{day-short}"), so a table has
no entry for it. A plural form that no width has is the form "other", again from the width asked for
(RelativeDateTimeCacheData::getRelativeDateTimeUnitFormatter).

A plural form that CLDR's file marks as inherited (↑↑↑) is resolved by CLDR through the widths first, and then to the
form "other" of the long width; ICU4C's data has the result. Where that is not what the rule above gives, the table
has the form, so that the library finds what ICU4C finds; only for the plural forms that the locale's plural rules have
(a form that a number never takes is never asked for).

No section.
"""
import os
import sys

import cldr
import kind_plurals
import tables

FIELDS = ["era", "year", "quarter", "month", "week", "weekOfMonth", "day", "dayOfYear", "weekday", "weekdayOfMonth",
          "sun", "mon", "tue", "wed", "thu", "fri", "sat", "dayperiod", "hour", "minute", "second", "zone"]
WIDTHS = {"": 0, "short": 1, "narrow": 2}
PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5}
NAME, RELATIVE_ZERO, FUTURE, PAST, PERIOD, WEEKDAY_NAME, DATE_TIME = 0, 4, 16, 24, 32, 40, 48
WEEKDAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]


def key(field, width, item):
    return (1 + FIELDS.index(field)) << 16 | width << 8 | item


class RelativeDates:
    kind = "dates/relative"

    def __init__(self, cldr_folder):
        self.cldr_folder = cldr_folder
        # The plural rules of CLDR by locale, to know the forms that a locale has.
        self.plural_rules = kind_plurals.rules_of(os.path.join(cldr_folder, "supplemental", "plurals.xml"))
        self.own = {}
        self.marked = {}    # locale -> the keys of plural forms that CLDR marks as inherited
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
                        item = key(name, width, base + PLURALS[pattern.get("count")])
                        if cldr.usable(pattern, self.skipped):
                            entries[item] = pattern.text or ""
                        elif pattern.text == cldr.INHERIT and pattern.get("draft") not in cldr.SKIPPED_DRAFTS and not pattern.get("alt"):
                            self.marked.setdefault(locale, set()).add(item)
                elif child.tag == "relativePeriod":
                    entries[key(name, width, PERIOD)] = child.text or ""

    def finish(self, locales):
        chains = {}

        def chain(locale):
            if locale not in chains:
                parent = locales.parents[locale]
                chains[locale] = dict(chain(parent)) if parent else {}
                chains[locale].update(self.own.get(locale, {}))
            return chains[locale]

        def lookup(values, item, other_from_long):
            field, width, number = item >> 16, item >> 8 & 255, item & 255
            for w in range(width, -1, -1):
                if values.get(field << 16 | w << 8 | number) is not None:
                    return values[field << 16 | w << 8 | number]
            base = FUTURE if number < PAST else PAST
            if number == base + PLURALS["other"]:
                return None
            return lookup(values, field << 16 | (0 if other_from_long else width) << 8 | base + PLURALS["other"], other_from_long)

        def forms(locale):
            """The plural forms of a locale: its rules, found as ICU4C finds them (the identifier without its last
            part, again and again), and "other"."""
            step = locale
            while step and step not in self.plural_rules:
                step = step.rpartition("-")[0]
            text = self.plural_rules.get(step, "")
            return {part.split(":")[0] for part in text.split(";") if part} | {"other"}

        names = {number: name for name, number in PLURALS.items()}
        added = 0
        for locale, items in self.marked.items():
            if locale not in locales.parents:
                continue
            values, has = chain(locale), forms(locale)
            for item in sorted(items):
                number = item & 255
                if names[number - (FUTURE if number < PAST else PAST)] not in has:
                    continue
                wanted = lookup(values, item, True)
                if wanted is not None and wanted != lookup(values, item, False):
                    self.own.setdefault(locale, {})[item] = wanted
                    added += 1
        print("dates/relative: %d plural forms that CLDR marks as inherited, written out" % added)
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        self.table = table
        print("dates/relative: %d texts read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table

    def add_from_dates(self, names, patterns, locales):
        """The stand-alone names of the weekdays (item 40 of the fields sun to sat) and the pattern that joins a date
        and a time (item 48), from the finished tables of dates/names and dates/patterns, as their full lookups find
        them for each locale."""
        import kind_date_patterns
        from xml.etree import ElementTree
        # The calendar of a locale (Calendar::getCalendarTypeFromLocale): the first that the region prefers.
        supplemental = ElementTree.parse(os.path.join(self.cldr_folder, "supplemental", "supplementalData.xml")).getroot()
        preferred = {}
        for element in supplemental.findall("./calendarPreferenceData/calendarPreference"):
            for region in element.get("territories").split():
                preferred[region] = element.get("ordering").split()[0]
        regions = cldr.regions_of(self.cldr_folder, list(locales.parents))
        for locale in locales.parents:
            entries = self.own.setdefault(locale, {})
            calendar = preferred.get(regions[locale], preferred["001"])
            glue_key = tables.date_key(calendar, kind_date_patterns.SETS["dateTimeFormats-atTime"], tables.LENGTHS.index("medium"))
            glue = patterns.lookup(locales, locale, glue_key)[0]
            if glue is not None:
                entries[DATE_TIME] = glue
            for width, width_name in enumerate(["wide", "short", "narrow"]):
                a_set = tables.set_id("days", "stand-alone", width_name)
                for day, field in enumerate(WEEKDAYS):
                    text = names.lookup(locales, locale, tables.date_key("gregorian", a_set, day))[0]
                    if text is not None:
                        entries[key(field, width, WEEKDAY_NAME)] = text
        self.table.entries = cldr.without_inherited(self.own, locales.parents)
