"""The kind dates/patterns: the date, time and date-time patterns of every calendar, the patterns
for skeletons (availableFormats), and the append items.

A pattern is found as a date name is: in the locale or its parents, and then through the
fallbacks of root (the date formats of the Buddhist calendar are those of the generic calendar).
"""
import sys

import cldr
import tables

SETS = {name: index for index, name in enumerate(tables.PATTERN_SETS)}
DEFAULT_TYPES = {"dateTimeFormat": "standard"}


def set_paths():
    """Each set with its path below a calendar. The date-time formats use the length "full" as the path."""
    yield SETS["dateFormats"], [("dateFormats", None)]
    yield SETS["timeFormats"], [("timeFormats", None)]
    for name, kind in (("dateTimeFormats", "standard"), ("dateTimeFormats-atTime", "atTime"), ("dateTimeFormats-relative", "relative")):
        yield SETS[name], [("dateTimeFormats", None), ("dateTimeFormatLength", "full"), ("dateTimeFormat", kind)]
    yield SETS["availableFormats"], [("dateTimeFormats", None), ("availableFormats", None)]
    yield SETS["appendItems"], [("dateTimeFormats", None), ("appendItems", None)]


class DatePatterns:
    kind = "dates/patterns"

    def __init__(self):
        self.own = {}        # locale -> {(calendar, set, item text or number): text}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.skeletons = set()
        self.calendars = set()
        self.fallbacks = {}
        self.inherited_with_numbers = []

    def pattern(self, element):
        """The text of a pattern element, with its numbering systems when it has any."""
        numbers = element.get("numbers")
        return (element.text or "") + ("\x1f" + numbers if numbers else "")

    def take(self, entries, key, element):
        """Stores a pattern. A pattern that is inherited can still give numbering systems of its own
        (ja, the Japanese calendar, long date): then the text is filled in when all locales are read."""
        if element.text == cldr.INHERIT and element.get("numbers") and not element.get("alt") and element.get("draft") not in cldr.SKIPPED_DRAFTS:
            self.inherited_with_numbers.append((entries, key, element.get("numbers")))
        elif cldr.usable(element, self.skipped):
            entries[key] = self.pattern(element)

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        calendars = root.findall("./dates/calendars/calendar")
        for calendar in calendars:
            name = calendar.get("type")
            for a_set, length_tag, format_tag in ((SETS["dateFormats"], "dateFormatLength", "dateFormat"),
                                                  (SETS["timeFormats"], "timeFormatLength", "timeFormat")):
                for length in calendar.findall("./%s/%s" % (tables.PATTERN_SETS[a_set], length_tag)):
                    for element in length.findall("./%s/pattern" % format_tag):
                        self.take(entries, (name, a_set, tables.LENGTHS.index(length.get("type"))), element)
            for length in calendar.findall("./dateTimeFormats/dateTimeFormatLength"):
                for one in length.findall("./dateTimeFormat"):
                    kind = one.get("type") or "standard"
                    a_set = SETS["dateTimeFormats" if kind == "standard" else "dateTimeFormats-" + kind]
                    for element in one.findall("./pattern"):
                        if cldr.usable(element, self.skipped):
                            entries[(name, a_set, tables.LENGTHS.index(length.get("type")))] = self.pattern(element)
            for element in calendar.findall("./dateTimeFormats/availableFormats/dateFormatItem"):
                if cldr.usable(element, self.skipped):
                    skeleton = element.get("id") + ("|" + element.get("count") if element.get("count") else "")
                    self.skeletons.add(skeleton)
                    entries[(name, SETS["availableFormats"], skeleton)] = element.text or ""
            for element in calendar.findall("./dateTimeFormats/appendItems/appendItem"):
                if cldr.usable(element, self.skipped):
                    entries[(name, SETS["appendItems"], tables.APPEND_ITEMS.index(element.get("request")))] = element.text or ""
        if locale == "und":
            self.calendars = {tables.CALENDARS[calendar.get("type")] for calendar in calendars}
            self.fallbacks = cldr.set_fallbacks(calendars, list(set_paths()), tables.CALENDARS, DEFAULT_TYPES)
            # The alias of a date-time format is at each length. The set has one fallback, so all lengths must agree.
            for calendar in calendars:
                for one in calendar.findall("./dateTimeFormats/dateTimeFormatLength/dateTimeFormat"):
                    alias = one.find("alias")
                    if alias is not None and alias.get("path") != "../dateTimeFormat[@type='standard']":
                        sys.exit("a date-time format with another alias: %s" % alias.get("path"))

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.calendars = self.calendars
        table.fallbacks = self.fallbacks
        table.strings = sorted(self.skeletons)
        index = {skeleton: i for i, skeleton in enumerate(table.strings)}
        keyed = {}
        for locale, entries in self.own.items():
            keyed[locale] = {tables.calendar_key(calendar, a_set, index[item] if isinstance(item, str) else item): text
                             for (calendar, a_set, item), text in entries.items()}
        # A pattern that is inherited, with numbering systems of its own: the text that the parents
        # give, or else the text of the fallback of its set, from the locale itself.
        table.entries = keyed
        by_entries = {id(entries): locale for locale, entries in self.own.items()}
        for entries, (calendar, a_set, item), numbers in self.inherited_with_numbers:
            locale = by_entries[id(entries)]
            key = tables.calendar_key(calendar, a_set, item)
            text, _ = table.direct(locales, locales.parents[locale], key)
            if text is None and key >> 16 in table.fallbacks:
                text, _ = table.lookup(locales, locale, table.fallbacks[key >> 16] << 16 | item)
            if text is None:
                sys.exit("%s: no pattern to inherit for %s" % (locale, calendar))
            keyed[locale][key] = text.split("\x1f")[0] + "\x1f" + numbers
        table.entries = cldr.without_inherited(keyed, locales.parents)
        print("dates/patterns: %d patterns read, %d skeletons, skipped: %s. Root: %d sets that are the same as another set" % (
            sum(len(v) for v in self.own.values()), len(table.strings), self.skipped, len(self.fallbacks)))
        return table
