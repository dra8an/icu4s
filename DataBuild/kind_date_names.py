"""The kind dates/names: the names of months, days, quarters and eras, and am/pm, for every calendar.

How a date name is found in CLDR, and so in the table: a locale holds a name, or its parent
does, up to root. When no locale of that chain holds it, root can say "the same as another set"
(an alias, for example: the months of the Buddhist calendar are the months of the Gregorian
calendar). Then the search starts again at the first locale, for the other set.
"""
import re
import sys

import cldr
import tables

DAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
DAY_PERIODS = {"am": 0, "pm": 1}
ERA_WIDTHS = {"eraNames": "wide", "eraAbbr": "abbreviated", "eraNarrow": "narrow"}
ERA_ELEMENTS = {width: element for element, width in ERA_WIDTHS.items()}
# type -> (the element of the context, the element of the width, the element of the item)
SHAPES = {
    "months": ("monthContext", "monthWidth", "month"),
    "days": ("dayContext", "dayWidth", "day"),
    "quarters": ("quarterContext", "quarterWidth", "quarter"),
    "dayPeriods": ("dayPeriodContext", "dayPeriodWidth", "dayPeriod"),
}


def all_sets():
    """Every set, with its path below a calendar element: a list of (element, type)."""
    for kind, (context_element, width_element, _) in SHAPES.items():
        for context in tables.CONTEXTS:
            for width in tables.WIDTHS:
                if width == "short" and kind != "days":
                    continue
                yield tables.set_id(kind, context, width), [(kind, None), (context_element, context), (width_element, width)]
    for width, element in ERA_ELEMENTS.items():
        yield tables.set_id("eras", "format", width), [("eras", None), (element, None)]


def set_of_path(path):
    """The reverse of all_sets: a path below a calendar gives the set."""
    if path[0][0] == "eras":
        return tables.set_id("eras", "format", ERA_WIDTHS[path[1][0]])
    return tables.set_id(path[0][0], path[1][1], path[2][1])


def item_of(kind, element, skipped):
    """The item number of a leaf element, or None when the table does not take it."""
    value = element.get("type")
    if kind == "months":
        if element.get("yeartype") == "leap":
            if value != "7":
                sys.exit("a leap month that is not the month 7: %s" % value)
            return 13
        return int(value) - 1
    if kind == "days":
        return DAYS.index(value)
    if kind == "quarters":
        return int(value) - 1
    if kind == "eras":
        return int(value)
    if value not in DAY_PERIODS:
        skipped["other day period"] += 1
        return None
    return DAY_PERIODS[value]


def read_calendar(calendar, entries, skipped):
    """The names that one calendar element holds itself: {key: text}."""
    name = calendar.get("type")
    for a_set, path in all_sets():
        kind = path[0][0]
        xpath = "/".join(step if value is None else "%s[@type='%s']" % (step, value) for step, value in path)
        leaf = "era" if kind == "eras" else SHAPES[kind][2]
        for element in calendar.findall("./%s/%s" % (xpath, leaf)):
            if cldr.usable(element, skipped):
                item = item_of(kind, element, skipped)
                if item is not None:
                    entries[tables.date_key(name, a_set, item)] = element.text or ""


def read_fallbacks(calendars):
    """The aliases of root, for each set: calendar * 256 + set -> calendar * 256 + set."""
    by_name = {calendar.get("type"): calendar for calendar in calendars}
    fallbacks = {}
    for name, calendar in by_name.items():
        for a_set, path in all_sets():
            full = [("calendar", name)] + path
            element, alias, depth = calendar, None, 1
            while True:
                found = element.find("alias")
                if found is not None:
                    alias = found
                    break
                if depth == len(full):
                    break
                step, value = full[depth]
                element = next((child for child in element if child.tag == step and child.get("type") == value), None)
                if element is None:
                    break
                depth += 1
            if alias is None:
                continue
            if alias.get("source") != "locale":
                sys.exit("an alias with another source: %s" % alias.get("source"))
            target = full[:depth]            # the element that holds the alias
            for token in alias.get("path").split("/"):
                if token == "..":
                    target.pop()
                else:
                    match = re.fullmatch(r"(\w+)(?:\[@type='([^']+)'\])?", token)
                    target.append((match.group(1), match.group(2)))
            target += full[depth:]
            if target[0][0] != "calendar" or target[0][1] not in by_name:
                sys.exit("an alias that leaves the calendars: %s" % alias.get("path"))
            fallbacks[tables.CALENDARS[name] << 8 | a_set] = tables.CALENDARS[target[0][1]] << 8 | set_of_path(target[1:])
    return fallbacks


class DateNames:
    kind = "dates/names"

    def __init__(self):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "other day period": 0}
        self.calendars = set()
        self.fallbacks = {}

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        calendars = root.findall("./dates/calendars/calendar")
        for calendar in calendars:
            if calendar.get("type") not in tables.CALENDARS:
                sys.exit("%s: a calendar with no code: %s" % (locale, calendar.get("type")))
            read_calendar(calendar, entries, self.skipped)
        if locale == "und":
            self.calendars = {tables.CALENDARS[calendar.get("type")] for calendar in calendars}
            self.fallbacks = read_fallbacks(calendars)
        elif any(next(calendar.iter("alias"), None) is not None for calendar in calendars):
            sys.exit("%s: an alias outside of root" % locale)

    def finish(self, locales):
        table = tables.Table(self.kind)
        table.calendars = self.calendars
        table.fallbacks = self.fallbacks
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("dates/names: %d names read, skipped: %s. Root: %d calendars, %d sets that are the same as another set" % (
            sum(len(v) for v in self.own.values()), self.skipped, len(self.calendars), len(self.fallbacks)))
        return table
