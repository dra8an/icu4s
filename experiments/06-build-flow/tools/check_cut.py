#!/usr/bin/env python3
"""Checks the cut of experiment 06 against the full table, for every locale of CLDR.

For a cut and a locale, a lookup reports "complete" or "not complete", as the Swift component does.
The check: when a lookup reports "complete", every name is the same as with the full table.
When it reports "not complete", every name comes from the locale that the full table would use
for it, if that locale is in the cut.

Usage: check_cut.py <full pack>
"""
import importlib.util
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv, saved = ["icu_data.py", "check", "--package", ".", "--data-target", "x", "--pack", "x"], sys.argv
spec = importlib.util.spec_from_file_location("icu_data_module", os.path.join(HERE, "icu_data.py"))
source = open(os.path.join(HERE, "icu_data.py")).read().split("parser = argparse.ArgumentParser")[0]
tool = {"__file__": os.path.join(HERE, "icu_data.py"), "__name__": "icu_data_module"}
exec(compile(source, "icu_data.py", "exec"), tool)
sys.argv = saved
pack = tool["pack"]

full = pack.read_pack(open(sys.argv[1], "rb").read())[0]
codes = sorted({code for names in full.names.values() for code in names})
CUTS = [["de", "en", "ja", "sv", "es-MX"], ["zh-Hant-HK"], ["sr", "pt-PT"], ["en-GB"], ["es-419", "en-150", "nb"], []]
for asked in CUTS:
    cut, whole, redirects = tool["cut_table"](full, asked)
    data = cut.to_bytes()
    cut = pack.Table.from_bytes(data)   # through the bytes, as the app reads it
    complete = wrong = compared = 0
    for locale in full.parents:
        start = tool["start_locale"](cut.parents, locale)
        is_complete = start == locale and not cut.flags.get(start, 0)
        complete += is_complete
        for code in codes:
            expected, source = full.lookup(locale, code)
            got, _ = cut.lookup(start, code)
            compared += 1
            if is_complete and got != expected:
                wrong += 1
            elif not is_complete and source in cut.names and cut.names[source] and got != expected:
                wrong += 1
    print("cut to %-28s %7s bytes, %3d whole, %3d redirects: %4d of %d locales complete, %d names compared, %d wrong" % (
        " ".join(asked) or "(root only)", format(len(data), ","), whole, redirects, complete, len(full.parents), compared, wrong))
