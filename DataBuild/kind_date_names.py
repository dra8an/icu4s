"""The kind dates/names: the names of months, days, quarters and eras, and am/pm, for every calendar.

How a date name is found in CLDR, and so in the table: a locale holds a name, or its parent
does, up to root. When no locale of that chain holds it, root can say "the same as another set"
(an alias, for example: the months of the Buddhist calendar are the months of the Gregorian
calendar). Then the search starts again at the first locale, for the other set.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import kind_plurals
import tables

DAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
# The items of the day periods: am and pm, then the others in the order that ICU has them.
DAY_PERIODS = {name: index for index, name in enumerate(
    ["am", "pm", "midnight", "noon", "morning1", "afternoon1", "evening1", "night1", "morning2", "afternoon2", "evening2", "night2"])}
ERA_WIDTHS = {"eraNames": "wide", "eraAbbr": "abbreviated", "eraNarrow": "narrow"}
ERA_ELEMENTS = {width: element for element, width in ERA_WIDTHS.items()}
# type -> (the element of the context, the element of the width, the element of the item)
SHAPES = {
    "months": ("monthContext", "monthWidth", "month"),
    "days": ("dayContext", "dayWidth", "day"),
    "quarters": ("quarterContext", "quarterWidth", "quarter"),
    "dayPeriods": ("dayPeriodContext", "dayPeriodWidth", "dayPeriod"),
}


YEAR_NAMES_PATH = [("cyclicNameSets", None), ("cyclicNameSet", "years"), ("cyclicNameContext", "format"), ("cyclicNameWidth", "abbreviated")]
DAY_OF_MONTH_PATH = [("dayOfMonths", None), ("dayOfMonthContext", "format"), ("dayOfMonthWidth", "abbreviated")]
LEAVES = {"eras": "era", "cyclicNameSets": "cyclicName", "monthPatterns": "monthPattern", "dayOfMonths": "dayOfMonth"}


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
    # The Chinese calendar: the names of the years of a cycle (ICU4C has only this width), the patterns of a leap month.
    yield tables.YEAR_NAMES_SET, YEAR_NAMES_PATH
    for (context, width), a_set in tables.LEAP_PATTERN_SETS.items():
        yield a_set, [("monthPatterns", None), ("monthPatternContext", context), ("monthPatternWidth", width)]
    # The day of a month as a name ("1st"). ICU4C has only this width.
    yield tables.DAY_OF_MONTH_SET, DAY_OF_MONTH_PATH


def set_of_path(path):
    """The reverse of all_sets: a path below a calendar gives the set."""
    if path[0][0] == "eras":
        return tables.set_id("eras", "format", ERA_WIDTHS[path[1][0]])
    if path[0][0] == "cyclicNameSets":
        if path != YEAR_NAMES_PATH:
            sys.exit("an alias to cyclic names that the table does not have: %s" % path)
        return tables.YEAR_NAMES_SET
    if path[0][0] == "monthPatterns":
        return tables.LEAP_PATTERN_SETS[(path[1][1], path[2][1])]
    if path[0][0] == "dayOfMonths":
        if path != DAY_OF_MONTH_PATH:
            sys.exit("an alias to names of days of the month that the table does not have: %s" % path)
        return tables.DAY_OF_MONTH_SET
    return tables.set_id(path[0][0], path[1][1], path[2][1])


def item_of(kind, element, skipped):
    """The item number of a leaf element, or None when the table does not take it."""
    value = element.get("type")
    if kind == "dayOfMonths":
        if element.get("ordinal"):
            return tables.ORDINAL_CATEGORIES.index(element.get("ordinal"))
        return 100 + int(value)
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
    if kind == "cyclicNameSets":
        return int(value) - 1
    if kind == "monthPatterns":
        return 0 if value == "leap" else None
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
        leaf = LEAVES[kind] if kind in LEAVES else SHAPES[kind][2]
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
    # The names of the days of the month ("1st"): CLDR 49's root links every calendar's to the Gregorian ones but the
    # dangi calendar's, which has none. ICU4C falls back to the Gregorian calendar at run time for what a calendar lacks,
    # so a calendar with neither its own nor a link gets the Gregorian ones (found 2026-11-25 by the date monkey: "ddd"
    # in dangi is "2nd" in ICU4C).
    for name, calendar in by_name.items():
        key = tables.CALENDARS[name] << 8 | tables.DAY_OF_MONTH_SET
        if name != "gregorian" and key not in fallbacks and calendar.find("dayOfMonths") is None:
            fallbacks[key] = tables.CALENDARS["gregorian"] << 8 | tables.DAY_OF_MONTH_SET
    return fallbacks


def day_period_rules(cldr_folder):
    """The rules that say which day period an hour is in, for each locale that CLDR names: locale -> text.

    The text has 26 letters. Letter 1 is M when the locale has "midnight", letter 2 is N when it
    has "noon", else "-". Then one letter for each hour from 0 to 23: "a" + the item of its day period.
    """
    root = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "dayPeriods.xml")).getroot()
    rule_set = next(element for element in root.findall("dayPeriodRuleSet") if element.get("type") is None)
    result = {}
    for rules in rule_set.findall("dayPeriodRules"):
        hours = [None] * 24
        flags = ["-", "-"]
        for rule in rules.findall("dayPeriodRule"):
            name = rule.get("type")
            if rule.get("at"):
                flags[0 if name == "midnight" else 1] = "M" if name == "midnight" else "N"
                continue
            start, end = int(rule.get("from")[:2]), int(rule.get("before")[:2])
            if rule.get("from")[3:] != "00" or rule.get("before")[3:] != "00":
                sys.exit("a day period that does not start at a full hour: %s" % rules.get("locales"))
            hour = start
            while hour != end % 24 or (start == end % 24 and hours[hour] is None):
                hours[hour] = chr(ord("a") + DAY_PERIODS[name])
                hour = (hour + 1) % 24
                if hour == start:
                    break
        if None in hours:
            sys.exit("the day periods of %s do not cover the day" % rules.get("locales"))
        for locale in rules.get("locales").split():
            result[cldr.locale_of_file(locale)] = "".join(flags) + "".join(hours)
    return result


class DateNames:
    kind = "dates/names"

    def __init__(self, cldr_folder):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "other day period": 0}
        self.calendars = set()
        self.fallbacks = {}
        self.rules = day_period_rules(cldr_folder)
        # The week rules: by region. The first day of the week, and the days that the first week of a year must have.
        self.cldr_folder = cldr_folder
        self.first_day, self.min_days = {}, {}
        supplemental = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalData.xml")).getroot()
        for element in supplemental.findall("./weekData/firstDay"):
            if not element.get("alt"):
                for territory in element.get("territories").split():
                    self.first_day[territory] = DAYS.index(element.get("day"))
        for element in supplemental.findall("./weekData/minDays"):
            if not element.get("alt"):
                for territory in element.get("territories").split():
                    self.min_days[territory] = int(element.get("count"))
        # The hour cycle: by region, or by language and region. The preferred hour letter and the allowed forms.
        self.hours = {}
        for element in supplemental.findall("./timeData/hours"):
            for region in element.get("regions").split():
                self.hours[region] = "%s|%s" % (element.get("preferred"), element.get("allowed"))
        # The calendars that a region prefers, the first first.
        self.calendar_preferences = {}
        for element in supplemental.findall("./calendarPreferenceData/calendarPreference"):
            for region in element.get("territories").split():
                self.calendar_preferences[region] = element.get("ordering").split()
        # A calendar can inherit the eras of another one (the Japanese calendar: the Gregorian eras).
        self.inherited_eras = {}
        supplemental = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalData.xml")).getroot()
        for calendar in supplemental.findall("./calendarData/calendar"):
            for element in calendar.findall("inheritEras"):
                self.inherited_eras[calendar.get("type")] = element.get("calendar")

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        # The capitalization of names for a list or menu and for a text alone (contextTransforms): ICU4C reads the whole
        # table of the nearest locale that has one, so a locale with a table has a value, and the others inherit it.
        usages = {}
        for usage in root.findall("./contextTransforms/contextTransformUsage"):
            usable = [element for element in usage.findall("contextTransform") if cldr.usable(element, self.skipped)]
            if usable:
                usages[usage.get("type")] = sum({"uiListOrMenu": 1, "stand-alone": 2}.get(element.get("type"), 0)
                                                for element in usable if element.text == "titlecase-firstword")
        if usages:
            entries[tables.CAPITALIZATION_KEY] = "".join(str(usages.get(name, 0)) for name in tables.CAPITALIZATION_USAGES)
        # The relative date styles read "contextTransforms/relative" by its path, so a locale without it has its parent's.
        if "relative" in usages:
            entries[tables.RELATIVE_CAPITALIZATION_KEY] = str(usages["relative"])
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
        # The names of the fields of a date.
        for field in root.findall("./dates/fields/field"):
            if field.get("type") in tables.FIELD_NAMES:
                for element in field.findall("displayName"):
                    if cldr.usable(element, self.skipped):
                        entries[1 << 16 | tables.FIELD_NAMES.index(field.get("type"))] = element.text or ""

    def calendar_of(self, region):
        """The calendars that a region prefers, in order, or else those of the world: "buddhist gregorian"."""
        return " ".join(self.calendar_preferences.get(region, self.calendar_preferences["001"]))

    def hour_cycle(self, language, region):
        """The hour cycle of a language in a region, or else of the region, or else of the world (\"H|H\")."""
        return self.hours.get("%s_%s" % (language, region), self.hours.get(region, "H|H"))

    def week_rule(self, region):
        """The week rule of a region, or else of the world: the first day of the week and the days of the first week."""
        return "%d%d" % (self.first_day.get(region, self.first_day["001"]), self.min_days.get(region, self.min_days["001"]))

    def finish(self, locales):
        # The rules of the day periods: ICU finds them by the identifier without its last part,
        # again and again, and never takes the rules of root. A locale with no rules has "".
        for locale in locales.parents:
            name, rule = locale, ""
            while True:
                if name in self.rules and name != "und":
                    rule = self.rules[name]
                    break
                if "-" not in name:
                    break
                name = name.rsplit("-", 1)[0]
            self.own.setdefault(locale, {})[tables.DAY_PERIOD_RULES_KEY] = rule
        # The week rule of each locale, from its region.
        for locale, region in cldr.regions_of(self.cldr_folder, locales.parents).items():
            self.own[locale][tables.WEEK_RULE_KEY] = self.week_rule(region)
        # The calendar of each locale with no keyword (Calendar::getCalendarTypeFromLocale of ICU4C): the first that its
        # region prefers ("fa" is IR: Persian). Root has the calendar of the world.
        for locale, region in cldr.regions_of(self.cldr_folder, locales.parents).items():
            self.own[locale][tables.CALENDAR_KEY] = self.calendar_of(region)
        # The hour cycle of each locale, as ICU4C finds it: by language and region, then by region.
        # With no region in the identifier, the language and the region are those of the likely subtags.
        for locale, region in cldr.regions_of(self.cldr_folder, locales.parents, root_region=None).items():
            language = locale.split("-")[0]
            if locale == "und":
                region = "001"   # root has the hour cycle of the world, as in ICU4C
            self.own[locale][tables.HOUR_CYCLE_KEY] = self.hours.get("%s_%s" % (language, region), self.hours.get(region, "H|H"))
        # The plural rules for ordinal numbers, for the locales that have names for the days of a month.
        ordinals = kind_plurals.Plurals(self.cldr_folder)
        has_names = {locale for locale, entries in self.own.items() if any(key >> 16 & 0xFF == tables.DAY_OF_MONTH_SET for key in entries)}
        for locale in locales.parents:
            if any(step in has_names for step in locales.chain(locale)):
                self.own[locale][tables.ORDINAL_RULES_KEY] = ordinals.rule_for(1, locale)
        table = tables.Table(self.kind)
        table.calendars = self.calendars
        table.fallbacks = self.fallbacks
        for calendar, other in self.inherited_eras.items():
            for width in ERA_ELEMENTS:
                a_set = tables.set_id("eras", "format", width)
                table.fallbacks[tables.CALENDARS[calendar] << 8 | a_set | tables.INHERITS] = tables.CALENDARS[other] << 8 | a_set
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("dates/names: %d names read, skipped: %s. Root: %d calendars, %d sets that are the same as another set" % (
            sum(len(v) for v in self.own.values()), self.skipped, len(self.calendars), len(self.fallbacks)))
        return table
