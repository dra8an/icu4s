#!/usr/bin/env python3
"""Estimates the size of icu4s tables for all text data of CLDR, and compares with the .res files of ICU4C.

Usage: estimate.py <CLDR common folder> <ICU4C source data folder> <ICU4C built data folder>

Each kind is stored as the region names table of experiment 03: for each locale only the values
that differ from its parent, a 16 bit key and a 32 bit text reference for each value, and one
pool of UTF-8 text for the kind, with equal texts stored once. This is an estimate: a real table
has a layout made for its component.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

cldr, icu_source, icu_built = sys.argv[1:4]
SKIPPED_DRAFTS = {"unconfirmed", "provisional"}
INHERIT = "↑↑↑"
IGNORED_ATTRIBUTES = {"draft", "references"}

# kind, the ICU tree that holds this data today, and the start of the CLDR path
KINDS = [
    ("names/regions", "region", r"localeDisplayNames/territories/"),
    ("names/languages", "lang", r"localeDisplayNames/languages/"),
    ("names/scripts", "lang", r"localeDisplayNames/scripts/"),
    ("names/other (variants, keys, types)", "lang", r"localeDisplayNames/"),
    ("dates/intervals", "locales", r"dates/calendars/calendar[^/]*/dateTimeFormats/intervalFormats/"),
    ("dates/patterns", "locales", r"dates/calendars/calendar[^/]*/(dateFormats|timeFormats|dateTimeFormats)/"),
    ("dates/names", "locales", r"dates/calendars/"),
    ("dates/relative", "locales", r"dates/fields/"),
    ("zones/names", "zone", r"dates/timeZoneNames/"),
    ("currencies", "curr", r"numbers/currencies/"),
    ("numbers", "locales", r"numbers/"),
    ("units", "unit", r"units/"),
    ("lists", "locales", r"listPatterns/"),
    ("other (characters, person names, labels)", "locales", r""),
]
KINDS = [(kind, tree, re.compile(prefix)) for kind, tree, prefix in KINDS]


def locale_of_file(stem):
    return "und" if stem == "root" else stem.replace("_", "-")


def kind_of(path):
    for kind, _, prefix in KINDS:
        if prefix.match(path):
            return kind


def walk(element, path, out):
    for child in element:
        if child.get("draft") in SKIPPED_DRAFTS or child.tag in ("identity", "alias", "special"):
            continue
        attributes = "".join("[%s=%s]" % item for item in sorted(child.attrib.items()) if item[0] not in IGNORED_ATTRIBUTES)
        here = path + child.tag + attributes
        if len(child):
            walk(child, here + "/", out)
        elif child.text and child.text != INHERIT:
            out[here] = child.text


explicit = {}
for group in ElementTree.parse(os.path.join(cldr, "supplemental", "supplementalData.xml")).getroot().findall("parentLocales"):
    if not group.get("component"):
        for element in group.findall("parentLocale"):
            for child in element.get("locales").split():
                explicit[locale_of_file(child)] = locale_of_file(element.get("parent"))

own = {}   # locale -> kind -> {path: text}
for name in sorted(os.listdir(os.path.join(cldr, "main"))):
    if name.endswith(".xml"):
        values = {}
        walk(ElementTree.parse(os.path.join(cldr, "main", name)).getroot(), "", values)
        by_kind = {}
        for path, text in values.items():
            by_kind.setdefault(kind_of(path), {})[path] = text
        own[locale_of_file(name[:-4])] = by_kind


def parent_of(locale):
    if locale == "und":
        return None
    if locale in explicit:
        return explicit[locale]
    while "-" in locale:
        locale = locale.rsplit("-", 1)[0]
        if locale in own:
            return locale
    return "und"


parents = {locale: parent_of(locale) for locale in own}


def table_size(kind, locales):
    """The size of the table of a kind for these locales and the locales that their lookups reach."""
    keep = set()
    for locale in locales:
        while locale is not None and locale not in keep:
            keep.add(locale)
            locale = parents[locale]
    resolved = {}

    def resolve(locale):
        if locale not in resolved:
            base = dict(resolve(parents[locale])) if parents[locale] else {}
            mine = own[locale].get(kind, {})
            kept[locale] = {path: text for path, text in mine.items() if base.get(path) != text}
            base.update(mine)
            resolved[locale] = base
        return resolved[locale]

    kept = {}
    for locale in keep:
        resolve(locale)
    entries = sum(len(v) for v in kept.values())
    keys = {path for v in kept.values() for path in v}
    texts = {text for v in kept.values() for text in v.values()}
    pool = sum(2 + len(text.encode("utf-8")) for text in texts)
    key_size = 2 if len(keys) < 65536 else 4
    return 48 + 16 * len(keep) + entries * (key_size + 4) + pool, entries, len(keys), len(keep)


def icu_locales(tree):
    folder = os.path.join(icu_source, tree)
    return {locale_of_file(n[:-4]) for n in os.listdir(folder) if n.endswith(".txt")} & set(own)


def icu_tree_size(tree):
    folder = icu_built if tree == "locales" else os.path.join(icu_built, tree)
    names = {n[:-4] for n in os.listdir(os.path.join(icu_source, tree)) if n.endswith(".txt")}
    return sum(os.path.getsize(os.path.join(folder, n)) for n in os.listdir(folder)
               if n.endswith(".res") and (n[:-4] in names or n == "pool.res") and (tree != "locales" or n[:-4] != "supplementalData"))


FORTY = "ar ca cs da de el en en-AU en-GB en-IN es es-419 fi fr fr-CA he hi hr hu id it ja ko ms nb nl pl pt pt-PT ro ru sk sv th tr uk vi zh zh-Hant zh-Hant-HK".split()
trees = {}
print("%-42s %-8s %10s %10s %8s %12s %10s %10s" % ("kind", "ICU tree", "table", "values", "keys", "40 locales", "de only", "all CLDR"))
for kind, tree, _ in KINDS:
    size, entries, keys, _ = table_size(kind, icu_locales(tree))
    forty = table_size(kind, FORTY)[0]
    one = table_size(kind, ["de"])[0]
    everything = table_size(kind, list(own))[0]
    trees.setdefault(tree, []).append(size)
    print("%-42s %-8s %10s %10s %8s %12s %10s %10s" % (kind, tree, format(size, ","), format(entries, ","), format(keys, ","), format(forty, ","), format(one, ","), format(everything, ",")))
print()
print("%-10s %8s %14s %14s %7s" % ("ICU tree", "locales", "ICU .res files", "icu4s tables", "ratio"))
total_icu = total_ours = 0
for tree in ("locales", "lang", "region", "curr", "zone", "unit"):
    icu = icu_tree_size(tree)
    ours = sum(trees[tree])
    total_icu += icu
    total_ours += ours
    print("%-10s %8d %14s %14s %7.2f" % (tree, len(icu_locales(tree)), format(icu, ","), format(ours, ","), ours / icu))
print("%-10s %8s %14s %14s %7.2f" % ("TOTAL", "", format(total_icu, ","), format(total_ours, ","), total_ours / total_icu))
