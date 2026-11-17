#!/usr/bin/env python3
"""Writes the list of the locales that ICU ships: the files of data/locales of the ICU source
that are also locales of CLDR. The other files of ICU are alias locales (iw, zh_TW, ...).

    icu_locales.py <data/locales of the ICU source> <common/main of CLDR> <out file>
"""
import os
import sys


sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cldr  # noqa: E402


def locales(folder, extension):
    return {cldr.locale_of_file(name[:-len(extension)]) for name in os.listdir(folder) if name.endswith(extension)}


icu, cldr = locales(sys.argv[1], ".txt"), locales(sys.argv[2], ".xml")
with open(sys.argv[3], "w") as output:
    output.write("\n".join(sorted(icu & cldr)) + "\n")
print("locales of CLDR: %d. Files of ICU: %d. In both, written to the list: %d. Only in ICU (alias locales): %d" % (
    len(cldr), len(icu), len(icu & cldr), len(icu - cldr)))
