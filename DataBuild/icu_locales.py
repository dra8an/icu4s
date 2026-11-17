#!/usr/bin/env python3
"""Writes the list of the locales that ICU ships: the files of data/locales of the ICU source
that are also locales of CLDR. The other files of ICU are alias locales (iw, zh_TW, ...): another
name for a locale. They go to a second file, each with the locale that it is a name for.

    icu_locales.py <data/locales of the ICU source> <common/main of CLDR> <out file> <out file of the aliases>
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
