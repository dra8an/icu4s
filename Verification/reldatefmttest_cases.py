"""Takes the table cases out of ICU4C's intltest/reldatefmttest.cpp, with the locale, style and capitalization that
each test gives its table.

    python3 reldatefmttest_cases.py <icu4c/source> > Tests/Golden/reldatefmttest-cases.tsv

A line, with tabs: the test, the locale, the style (long, short, narrow, cap: long with the capital at the start of a
sentence, decimal: long with exactly 1 fraction digit), the function (q: format(quantity, direction, unit); a:
format(direction, absolute unit); n: formatNumeric(offset, unit); o: format(offset, unit)), its arguments as numbers
(the enums of ICU4C: UDateDirection, UDateRelativeUnit, UDateAbsoluteUnit, URelativeDateTimeUnit), the expected text.
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/intltest/reldatefmttest.cpp"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
header = "".join(open(os.path.join(sys.argv[1], "i18n/unicode", name), encoding="utf-8").read() for name in ["reldatefmt.h", "ureldatefmt.h"])
header = re.sub(r"/\*.*?\*/", "", header, flags=re.S)
header = re.sub(r"//[^\n]*", "", header)


def enum(name):
    """The values of an enum of reldatefmt.h or ureldatefmt.h, in order (they count from 0, as written there)."""
    body = re.search(r"typedef enum %s\s*\{(.*?)\}" % name, header, flags=re.S).group(1)
    names = [re.sub(r"#.*", "", item).split("=")[0].strip() for item in body.split(",")]
    return {n: i for i, n in enumerate(n for n in names if n and not n.startswith("#"))}


VALUES = {**enum("UDateDirection"), **enum("UDateRelativeUnit"), **enum("UDateAbsoluteUnit"), **enum("URelativeDateTimeUnit")}
TESTS = [("TestEnglish", "en", "long", "q", "kEnglish"), ("TestEnglishCaps", "en", "cap", "q", "kEnglishCaps"),
         ("TestEnglishShort", "en", "short", "q", "kEnglishShort"), ("TestEnglishNarrow", "en", "narrow", "q", "kEnglishNarrow"),
         ("TestSerbian", "sr", "long", "q", "kSerbian"), ("TestSerbianFallback", "sr", "narrow", "q", "kSerbianNarrow"),
         ("TestEnglishNoQuantity", "en", "long", "a", "kEnglishNoQuantity"), ("TestEnglishNoQuantityCaps", "en", "cap", "a", "kEnglishNoQuantityCaps"),
         ("TestEnglishNoQuantityShort", "en", "short", "a", "kEnglishNoQuantityShort"),
         ("TestEnglishNoQuantityNarrow", "en", "narrow", "a", "kEnglishNoQuantityNarrow"),
         ("TestSpanishNoQuantity", "es", "long", "a", "kSpanishNoQuantity"), ("TestAfrikaans", "af", "long", "q", "kAfrikaans"),
         ("TestAfrikaans", "af", "long", "a", "kAfrikaansNoQuantity"), ("TestAfrikaans", "af", "long", "n", "kAfrikaansFormatNumeric"),
         ("TestCustomNumberFormat", "en", "decimal", "q", "kEnglishDecimal"), ("TestCustomNumberFormat", "es", "long", "a", "kSpanishNoQuantity"),
         ("TestFormatNumeric", "en", "long", "n", "kEnglishFormatNumeric"), ("TestFormat", "en", "long", "o", "kEnglishFormat")]


def text(literal):
    value = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', literal))
    value = value.encode("latin-1", "backslashreplace").decode("unicode_escape")
    # The test unescapes "\\u0437" at run time.
    return value.encode("latin-1", "backslashreplace").decode("unicode_escape") if "\\u" in value else value


for test, locale, style, kind, table in TESTS:
    body = re.search(r"\b%s\[\]\s*=\s*\{(.*?)\n\};" % table, src, flags=re.S).group(1)
    for row in re.findall(r"\{([^{}]*)\}", body):
        parts = [p.strip() for p in re.split(r",(?=(?:[^\"]*\"[^\"]*\")*[^\"]*$)", row) if p.strip()]
        numbers = [p if re.fullmatch(r"-?[0-9.]+", p) else str(VALUES[p]) for p in parts[:-1]]
        print("\t".join([test, locale, style, kind, " ".join(numbers), text(parts[-1])]))
