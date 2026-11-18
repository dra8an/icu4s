"""Takes the cases of one measure out of ICU4C's intltest/measfmttest.cpp: TestGram, TestGreek, Test20332_PersonUnits,
TestSimplePer, TestNumeratorPlurals, TestUnitPerUnitResolution, TestIndividualPluralFallback, Test10219FractionalPlurals.
MeasureFormat with a width is a number skeleton here: "unit/<identifier> unit-width-full-name" (WIDE),
"unit-width-short" (SHORT), "unit-width-narrow" (NARROW).

    python3 measfmttest_cases.py <icu4c/source> > Tests/Golden/measfmttest-cases.tsv

A line, with tabs: the test, the locale, the skeleton, the number, the expected text.
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/intltest/measfmttest.cpp"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
WIDTH = {"UMEASFMT_WIDTH_WIDE": "unit-width-full-name", "UMEASFMT_WIDTH_SHORT": "unit-width-short", "UMEASFMT_WIDTH_NARROW": "unit-width-narrow"}
# MeasureUnit::createX: the identifier of the unit, where it is not X in lower case with dashes.
SPECIAL = {"GForce": "g-force", "GenericTemperature": "generic"}


def unit(creator):
    name = re.match(r"(?:MeasureUnit::)?create(\w+)", creator.strip()).group(1)
    return SPECIAL.get(name) or re.sub(r"(?<!^)(?=[A-Z])", "-", name).lower()


def text(literal):
    value = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', literal)).encode().decode("unicode_escape").encode("latin-1").decode("utf-8")
    # A text that the test unescapes at run time ("\\u03B4" in the C source).
    return value.encode("latin-1", "backslashreplace").decode("unicode_escape") if "\\u" in value else value


def body(name):
    return re.search(r"\nvoid MeasureFormatTest::%s\s*\(\s*\)\s*\{(.*?)\n\}" % name, src, flags=re.S).group(1)


def out(test, locale, skeleton, number, expected):
    print("\t".join([test, locale.replace("_", "-"), skeleton, number, expected]))


# TestGram: en, short.
for creator, expected in [("createGram", "1 g"), ("createGForce", "1 G")]:
    out("TestGram", "en", "unit/%s unit-width-short" % unit(creator), "1", expected)
# TestGreek: 2 locales x 2 widths x 2 numbers x 7 units, in that order of loops (locale, width, number, unit).
b = body("TestGreek")
units = [unit(c) for c in re.findall(r"MeasureUnit::(create\w+)\(status\)", b)]
expected = [text(e) for e in re.findall(r'^\s*("[^\n]*"),?\s*$', re.search(r"expected\[\]\s*=\s*\{(.*?)\};", b, flags=re.S).group(1), flags=re.M)]
assert len(units) == 7 and len(expected) == 56, (len(units), len(expected))
i = 0
for locale in ["el_GR", "el"]:
    for number in ["1", "7"]:
        for width in ["unit-width-full-name", "unit-width-short"]:
            for u in units:
                out("TestGreek", locale, "unit/%s %s" % (u, width), number, expected[i])
                i += 1
# Test20332_PersonUnits.
for locale, creator, width, expected in re.findall(r'\{"([^"]+)",\s*(MeasureUnit::create\w+\(status\)),\s*(UMEASFMT_WIDTH_\w+),\s*"([^"]*)"\}', body("Test20332_PersonUnits")):
    out("Test20332_PersonUnits", locale, "unit/%s %s" % (unit(creator), WIDTH[width]), "25", expected)
# helperTestSimplePer(locale, width, value, unit, perUnit, expected) in TestSimplePer and TestNumeratorPlurals.
for test, locale in [("TestSimplePer", "en"), ("TestNumeratorPlurals", "pl")]:
    b = body(test)
    names = dict(re.findall(r"LocalPointer<MeasureUnit>\s+(\w+)\(MeasureUnit::(create\w+)\(status\)\)", b))
    for width, value, u, per, expected in re.findall(r"helperTestSimplePer\(\s*\w+,\s*(UMEASFMT_WIDTH_\w+),\s*([0-9.]+),\s*\*(\w+),\s*\*(\w+),\s*(\"[^)]*)\)", b):
        out(test, locale, "unit/%s-per-%s %s" % (unit(names[u]), unit(names[per]), WIDTH[width]), value.rstrip("0").rstrip(".") if "." in value else value, text(expected))
out("TestUnitPerUnitResolution", "en", "unit/pound-force-per-square-inch unit-width-short", "50", "50 psi")
out("TestIndividualPluralFallback", "fr_CA", "unit/generic unit-width-short", "2", "2°")
# Test10219FractionalPlurals: rounding down, exactly 0, 1, 2 fraction digits.
for value, row in [("1.588", ["1 minute", "1.5 minutes", "1.58 minutes"]), ("1.011", ["1 minute", "1.0 minutes", "1.01 minutes"])]:
    for digits, expected in enumerate(row):
        precision = "precision-integer" if digits == 0 else "." + "0" * digits
        out("Test10219FractionalPlurals", "en", "unit/minute unit-width-full-name %s rounding-mode-down" % precision, value, expected)
