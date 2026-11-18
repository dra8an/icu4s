"""The kind dates/intervals: the patterns of date intervals ("Jan 10 – 20, 2007"), from the intervalFormats of each
calendar in CLDR (dates/calendars/calendar/dateTimeFormats/intervalFormats), as ICU4C's intervalFormats resources.

A key is a key of a kind with calendars (tables.calendar_key): the calendar, the set, the item.

    set 0   intervalFormatItem: item = the index of its skeleton in the list of strings of the section << 5 |
            the index of its greatest difference in LETTERS ("Jan 10 – 20" is the skeleton "MMMd", difference "d")
    set 1   intervalFormatFallback, item 0: "{0} – {1}"

A pattern is found as a date pattern is: in the locale or its parents, and then through the fallbacks of root (the
Buddhist calendar has the date-time formats of the generic calendar). CLDR 49's intervalFormatRanges are not in
ICU4C 80's data and not here.
"""
import cldr
import tables

LETTERS = "GyQMwWdDEFaBhHkKmsSzv"
ITEMS, FALLBACK = 0, 1
# Each set with a path of its own below a calendar (set_fallbacks tells the sets apart by their paths).
SET_PATHS = [(ITEMS, [("dateTimeFormats", None), ("intervalFormats", None), ("intervalFormatItem", None)]),
             (FALLBACK, [("dateTimeFormats", None), ("intervalFormats", None), ("intervalFormatFallback", None)])]


class DateIntervals:
    kind = "dates/intervals"

    def __init__(self):
        self.own = {}        # locale -> {(calendar, set, item): text}; item: (skeleton, letter) for set 0
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.skeletons = set()
        self.calendars = set()
        self.fallbacks = {}

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        calendars = root.findall("./dates/calendars/calendar")
        for calendar in calendars:
            name = calendar.get("type")
            for intervals in calendar.findall("./dateTimeFormats/intervalFormats"):
                for element in intervals.findall("./intervalFormatFallback"):
                    if cldr.usable(element, self.skipped):
                        entries[(name, FALLBACK, 0)] = element.text or ""
                for item in intervals.findall("./intervalFormatItem"):
                    skeleton = item.get("id")
                    for element in item.findall("./greatestDifference"):
                        if cldr.usable(element, self.skipped):
                            letter = element.get("id")
                            if letter not in LETTERS:
                                raise SystemExit("%s: a greatest difference with no code: %s" % (locale, letter))
                            self.skeletons.add(skeleton)
                            entries[(name, ITEMS, (skeleton, letter))] = element.text or ""
        if locale == "und":
            self.calendars = {tables.CALENDARS[calendar.get("type")] for calendar in calendars}
            self.fallbacks = cldr.set_fallbacks(calendars, SET_PATHS, tables.CALENDARS)

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.calendars = self.calendars
        table.fallbacks = self.fallbacks
        table.strings = sorted(self.skeletons, key=lambda text: text.encode("utf-8"))
        index = {skeleton: i for i, skeleton in enumerate(table.strings)}
        keyed = {}
        for locale, entries in self.own.items():
            keyed[locale] = {tables.calendar_key(calendar, a_set, index[item[0]] << 5 | LETTERS.index(item[1]) if a_set == ITEMS else item): text
                             for (calendar, a_set, item), text in entries.items()}
        table.entries = cldr.without_inherited(keyed, locales.parents)
        print("dates/intervals: %d patterns read, %d skeletons, skipped: %s. Root: %d sets that are the same as another set" % (
            sum(len(v) for v in self.own.values()), len(table.strings), self.skipped, len(self.fallbacks)))
        return table
