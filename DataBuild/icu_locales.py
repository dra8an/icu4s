#!/usr/bin/env python3
"""Writes the list of the locales that ICU ships: the files of data/locales of the ICU source
that are also locales of CLDR. The other files of ICU are alias locales (iw, zh_TW, ...): another
name for a locale. They go to a second file, each with the locale that it is a name for.

    icu_locales.py <data/locales of the ICU source> <common/main of CLDR> <out file> <out file of the aliases>
                   [<out file of the calendar defaults>]

The calendar defaults: the locales whose file has "calendar/default", each with that calendar. ICU4C's pattern generator
takes the patterns of that calendar (the one of the locale or its nearest parent that has one) when the identifier names
no calendar; CLDR's files do not have them.
"""
import os
import re
import sys


sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cldr  # noqa: E402

locale_of_file = cldr.locale_of_file


def locales(folder, extension):
    return {cldr.locale_of_file(name[:-len(extension)]) for name in os.listdir(folder) if name.endswith(extension)}


icu, cldr = locales(sys.argv[1], ".txt"), locales(sys.argv[2], ".xml")
with open(sys.argv[3], "w") as output:
    output.write("\n".join(sorted(icu & cldr)) + "\n")
# The alias locales: a file with one line, "%%ALIAS"{"zh_Hant_TW"}.
aliases = {}
for name in sorted(os.listdir(sys.argv[1])):
    if name.endswith(".txt"):
        match = re.search(r'"%%ALIAS"\{"([^"]+)"\}', open(os.path.join(sys.argv[1], name), encoding="utf-8").read())
        if match:
            aliases[locale_of_file(name[:-4])] = locale_of_file(match.group(1))
for alias, target in aliases.items():
    if alias in icu & cldr or (target not in icu & cldr and target not in aliases):
        sys.exit("an alias that the list cannot have: %s = %s" % (alias, target))
with open(sys.argv[4], "w") as output:
    output.write("".join("%s\t%s\n" % pair for pair in sorted(aliases.items())))
print("alias locales written: %d" % len(aliases))
print("locales of CLDR: %d. Files of ICU: %d. In both, written to the list: %d. Only in ICU (alias locales): %d" % (
    len(cldr), len(icu), len(icu & cldr), len(icu - cldr)))
if len(sys.argv) > 5:
    defaults = {}
    for name in sorted(os.listdir(sys.argv[1])):
        if name.endswith(".txt"):
            text = open(os.path.join(sys.argv[1], name), encoding="utf-8").read()
            start = text.find("\n    calendar{\n")
            if start >= 0:
                block = text[start:text.find("\n    }\n", start)]
                match = re.search(r'\n        default\{"([^"]+)"\}', block)
                if match:
                    defaults[locale_of_file(name[:-4])] = match.group(1)
    # A locale whose file is empty, and whose parent by truncation has another parent ("%%Parent"): ICU4C's
    # ures_getFunctionalEquivalent ends at root's default, not the parent's ("uz_Arab_AF" is "gregorian", though
    # "uz_Arab" is "persian"; found 2026-11-25 by calling it for every identifier of the comparison).
    def body(name):
        text = open(os.path.join(sys.argv[1], name + ".txt"), encoding="utf-8").read()
        return text[text.find("{") + 1:text.rfind("}")].strip()
    for name in sorted(os.listdir(sys.argv[1])):
        stem = name[:-4]
        if name.endswith(".txt") and "_" in stem and body(stem) == "":
            parent = stem.rsplit("_", 1)[0]
            if os.path.exists(os.path.join(sys.argv[1], parent + ".txt")) and "%%Parent" in body(parent) \
                    and locale_of_file(parent) in defaults and locale_of_file(stem) not in defaults:
                defaults[locale_of_file(stem)] = defaults.get("und", "gregorian")
    with open(sys.argv[5], "w") as output:
        output.write("".join("%s\t%s\n" % pair for pair in sorted(defaults.items())))
    print("calendar defaults written: %d" % len(defaults))
