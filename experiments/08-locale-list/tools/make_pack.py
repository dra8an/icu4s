#!/usr/bin/env python3
"""Makes the full pack of experiment 08: one list of locales and 2 tables (see tools/tables.py).

    make_pack.py --cldr <common folder of CLDR> --regions <full pack of experiment 03> --locales <file> --out <pack>

The file lists the locales to ship, one on each line. It is the list of the locales that ICU
ships (decided on 2026-11-16: "go with ICU"). CLDR has more.

names/regions   the table of experiment 03, written again in table format 2
dates/names     new, from the CLDR XML: the names of months, days, quarters and eras, and am/pm,
                for every calendar and every locale

How a date name is found in CLDR, and so in the table: a locale holds a name, or its parent
does, up to root. When no locale of that chain holds it, root can say "the same as another set"
(an alias, for example: the months of the Buddhist calendar are the months of the Gregorian
calendar). Then the search starts again at the first locale, for the other set.
"""
import argparse
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tables  # noqa: E402

SKIPPED_DRAFTS = {"unconfirmed", "provisional"}   # as the data build of ICU does
INHERIT = "↑↑↑"                     # the CLDR marker for "use the value that is inherited"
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


def locale_of_file(stem):
    return "und" if stem == "root" else stem.replace("_", "-")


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
            if element.get("alt"):
                skipped["alt"] += 1
            elif element.get("draft") in SKIPPED_DRAFTS:
                skipped["draft"] += 1
            elif element.text == INHERIT:
                skipped["inherit"] += 1
            else:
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


def parents_of(cldr, locales):
    explicit = {}
    supplemental = ElementTree.parse(os.path.join(cldr, "supplemental", "supplementalData.xml")).getroot()
    for group in supplemental.findall("parentLocales"):
        if group.get("component"):
            continue   # parents that are only for collation, plurals and so on
        for element in group.findall("parentLocale"):
            for child in element.get("locales").split():
                explicit[locale_of_file(child)] = locale_of_file(element.get("parent"))

    def parent_of(locale):
        if locale == "und":
            return None
        if locale in explicit:
            return explicit[locale]
        while "-" in locale:
            locale = locale.rsplit("-", 1)[0]
            if locale in locales:
                return locale
        return "und"

    return {locale: parent_of(locale) for locale in locales}


def date_names(cldr, shipped):
    main = os.path.join(cldr, "main")
    own = {}
    skipped = {"draft": 0, "alt": 0, "inherit": 0, "other day period": 0}
    table = tables.Table("dates/names")
    for name in sorted(os.listdir(main)):
        if not name.endswith(".xml"):
            continue
        locale = locale_of_file(name[:-4])
        if locale not in shipped:
            continue
        own[locale] = {}
        path = os.path.join(main, name)
        if b"<calendars>" not in open(path, "rb").read():
            continue
        calendars = ElementTree.parse(path).getroot().findall("./dates/calendars/calendar")
        for calendar in calendars:
            if calendar.get("type") not in tables.CALENDARS:
                sys.exit("%s: a calendar with no code: %s" % (name, calendar.get("type")))
            read_calendar(calendar, own[locale], skipped)
        if locale == "und":
            table.calendars = {tables.CALENDARS[calendar.get("type")] for calendar in calendars}
            table.fallbacks = read_fallbacks(calendars)
        elif any(calendar.iter("alias") and next(calendar.iter("alias"), None) is not None for calendar in calendars):
            sys.exit("%s: an alias outside of root" % name)
    locales = tables.LocaleList(parents_of(cldr, own))
    for locale, parent in locales.parents.items():
        if parent is not None and parent not in own:
            sys.exit("the parent %s of %s is not in the list of locales" % (parent, locale))

    # A locale keeps only the names that differ from what its parents give for the same key.
    # A name that a parent gets through a fallback of root does not count: the fallback starts
    # again at the first locale, so it can give another name there.
    resolved = {}

    def resolve(locale):
        if locale not in resolved:
            parent = locales.parents[locale]
            base = dict(resolve(parent)) if parent else {}
            kept = {key: text for key, text in own[locale].items() if base.get(key) != text}
            if kept:
                table.entries[locale] = kept
            base.update(own[locale])
            resolved[locale] = base
        return resolved[locale]

    for locale in own:
        resolve(locale)
    print("CLDR, for the locales of the list: %d locale files, %d date names read, skipped: %s" % (len(own), sum(len(v) for v in own.values()), skipped))
    print("kept after removing names equal to the parent: %d" % sum(len(v) for v in table.entries.values()))
    print("root: %d calendars, %d sets that are the same as another set" % (len(table.calendars), len(table.fallbacks)))
    return locales, table


def regions(path, locales):
    """The table of experiment 03 (format 1), as a table of this experiment, for the locales of the list."""
    sys.path.insert(0, os.path.join(HERE, "..", "..", "03-region-names", "tools"))
    import pack
    old = pack.read_pack(open(path, "rb").read())[0]
    for locale, parent in locales.parents.items():
        if old.parents[locale] != parent:
            sys.exit("the parent of %s is %s in the region names and %s in the list" % (locale, old.parents[locale], parent))
    table = tables.Table("names/regions")
    table.entries = {locale: {tables.region_key(code): name for code, name in names.items()}
                     for locale, names in old.names.items() if names and locale in locales.parents}
    return table


def info(table, locales):
    stats = table.stats(locales)
    print("  %-16s %5d locales with entries %7d entries %9s bytes of text %9s bytes in total" % (
        table.kind, stats["locales"], stats["entries"], format(stats["pool"], ","), format(stats["bytes"], ",")))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cldr", required=True)
    parser.add_argument("--regions", required=True)
    parser.add_argument("--locales", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    shipped = set(open(args.locales).read().split())
    locales, dates = date_names(args.cldr, shipped)
    missing = sorted(shipped - set(locales.parents))
    if missing:
        sys.exit("locales of the list that CLDR does not have: %s" % " ".join(missing))
    result = tables.DataSet(locales, {"names/regions": regions(args.regions, locales), "dates/names": dates})
    with open(args.out, "wb") as output:
        output.write(result.to_bytes())
    print("  the list of locales: %d locales, %s bytes" % (len(locales.parents), format(len(locales.to_bytes()), ",")))
    for one in result.tables.values():
        info(one, locales)
