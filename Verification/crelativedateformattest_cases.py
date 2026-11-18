"""Takes the cases of TestRelDateFmt out of ICU4C's cintltst/crelativedateformattest.c: for each item of fmtTestItems
(locale, decimal places or -1, width, capitalization, unit, and its table), each offset: ureldatefmt_format and
ureldatefmt_formatNumeric.

    python3 crelativedateformattest_cases.py <icu4c/source> > Tests/Golden/crelativedateformattest-cases.tsv

A line, with tabs: the locale (without its keywords), the decimal places (-1: the default number format; else exactly
that many, rounded down), the width (long, short, narrow), the capitalization context of ICU4C, the unit (the number of
URelativeDateTimeUnit), the offset, the text of format, the text of formatNumeric.
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/cintltst/crelativedateformattest.c"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
header = re.sub(r"/\*.*?\*/|//[^\n]*", "", open(os.path.join(sys.argv[1], "i18n/unicode/ureldatefmt.h"), encoding="utf-8").read(), flags=re.S)
units = re.search(r"typedef enum URelativeDateTimeUnit\s*\{(.*?)\}", header, flags=re.S).group(1)
UNITS = {name: i for i, name in enumerate(n for n in (re.sub(r"#.*", "", item).split("=")[0].strip() for item in units.split(",")) if n)}
WIDTHS = {"UDAT_STYLE_LONG": "long", "UDAT_STYLE_SHORT": "short", "UDAT_STYLE_NARROW": "narrow"}
offsets = re.search(r"offsets\[\]\s*=\s*\{(.*?)\};", src, flags=re.S).group(1).split(",")
offsets = [o.strip() for o in offsets if o.strip()]


def table(name):
    body = re.search(r"\b%s\[[^\]]*\]\s*=\s*\{(.*?)\};" % name, src, flags=re.S).group(1)
    return [s.encode("latin-1", "backslashreplace").decode("unicode_escape") for s in re.findall(r'"((?:[^"\\]|\\.)*)"', body)]


items = re.search(r"fmtTestItems\[\]\s*=\s*\{(.*?)\n\};", src, flags=re.S).group(1)
for row in re.findall(r"\{\s*\"([^\"]+)\",\s*(-?\d+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+),\s*(\w+)\s*\}", items):
    locale, places, width, context, unit, results, _ = row
    texts = table(results)
    assert len(texts) == 2 * len(offsets), (results, len(texts))
    # A text with "\\u" escapes of its own: the test unescapes it (u_unescape).
    texts = [t.encode("latin-1", "backslashreplace").decode("unicode_escape") if "\\u" in t else t for t in texts]
    for i, offset in enumerate(offsets):
        print("\t".join([locale.split("@")[0].replace("_", "-"), places, WIDTHS[width], context, str(UNITS[unit]), offset, texts[2 * i], texts[2 * i + 1]]))
