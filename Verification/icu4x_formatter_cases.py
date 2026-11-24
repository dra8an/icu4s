"""Writes Tests/Golden/icu4x-formatter-tests.json: ICU4X's tests of its number, percent, units, relative time and compact
formatters, for Tests/PortedTests/ICU4XFormatterTests.swift (2026-11-24: after icu4s's CurrencyFormatter was found to
differ from ICU4X, the ICU4X tests of the other ICU4X-shaped formatters were ported too).

    python3 -I -B Verification/icu4x_formatter_cases.py [<icu4x checkout>]

ICU4X writes these tests in many shapes (doc examples, tables, macros), so each case is listed here by hand: the
formatter and its settings, the locale, the input, and the place of ICU4X's expected text (file and line); the script
reads the text from that line, so that every expected string is ICU4X's own. A line must hold exactly one string literal
after the input, or the index of the literal is given.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICU4X = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(ROOT), "icu4x")

DECIMAL = "components/decimal/src/lib.rs"
DECIMAL_F = "components/decimal/src/decimal_formatter.rs"
PERCENT = "components/experimental/src/dimension/percent/format.rs"
RELATIVE = "components/experimental/tests/relativetime/tests.rs"
UNITS = "components/experimental/src/dimension/units/categorized_formatter.rs"
COMPACT = "components/decimal/src/compact_formatter.rs"

# (formatter, settings, locale, input, file, line, literal index on the line)
CASES = [
    ("decimal", "", "bn", "1000007", DECIMAL, 29, -1),
    ("decimal", "", "und", "2000.50", DECIMAL, 50, -1),
    ("decimal", "", "th-u-nu-thai", "1000007", DECIMAL, 71, -1),
    ("decimal", "", "en", "1234", DECIMAL_F, 268, -1),
    ("decimal", "", "en-u-nu-arab", "1234", DECIMAL_F, 270, -1),
    ("decimal", "", "ar-EG", "1234", DECIMAL_F, 272, -1),
    ("decimal", "", "ar-EG-u-nu-latn", "1234", DECIMAL_F, 274, -1),
    ("decimal", "", "ar-EG-u-nu-thai", "1234", DECIMAL_F, 276, -1),
    ("decimal", "", "en-u-nu-wxyz", "1234", DECIMAL_F, 278, -1),
    ("decimal", "", "ar-EG-u-nu-wxyz", "1234", DECIMAL_F, 279, -1),
    ("percent", "standard", "en-US", "12345.67", PERCENT, 117, -1),
    ("percent", "standard", "en-US", "-12345.67", PERCENT, 122, -1),
    ("percent", "approximate", "en-US", "12345.67", PERCENT, 134, -1),
    ("percent", "explicitSign", "en-US", "12345.67", PERCENT, 145, -1),
    ("percent", "standard", "tr", "12345.67", PERCENT, 155, -1),
    ("percent", "standard", "tr", "-12345.67", PERCENT, 160, -1),
    ("percent", "approximate", "tr", "12345.67", PERCENT, 172, -1),
    ("percent", "explicitSign", "tr", "12345.67", PERCENT, 183, -1),
    ("percent", "standard", "blo", "12345.67", PERCENT, 193, -1),
    ("percent", "standard", "blo", "-12345.67", PERCENT, 198, -1),
    ("percent", "approximate", "blo", "12345.67", PERCENT, 210, -1),
    ("percent", "explicitSign", "blo", "12345.67", PERCENT, 221, -1),
    ("relative", "long day always", "bn", "55", RELATIVE, 1160, -1),
    ("relative", "long day always", "bn-u-nu-latn", "55", RELATIVE, 1161, -1),
    ("relative", "long day always", "en", "1500", RELATIVE, 1170, -1),
    ("relative", "long day always grouping=min2", "en", "1500", RELATIVE, 1177, -1),
    ("relative", "long day always grouping=min2", "en", "15000", RELATIVE, 1178, -1),
    ("relative", "long day auto grouping=never", "en", "1", RELATIVE, 1187, -1),
    ("relative", "long day auto grouping=never", "en", "15000", RELATIVE, 1188, -1),
    ("relative", "long day auto", "en", "-1", RELATIVE, 1205, -1),
    ("relative", "long day auto", "en", "5", RELATIVE, 1212, -1),
    ("relative", "long day auto", "en", "-1234.5", RELATIVE, 1220, -1),
    ("relative", "long year always", "ar", "-1", RELATIVE, 1235, -1),
    ("relative", "long day auto", "en", "0", RELATIVE, 1252, -1),
    ("relative", "long day auto", "en", "-0", RELATIVE, 1253, -1),
    ("relative", "long day always", "en", "0", RELATIVE, 1254, -1),
    ("relative", "long day always", "en", "-0", RELATIVE, 1255, -1),
    ("relative", "long day auto", "en", "1", RELATIVE, 1259, -1),
    ("relative", "long day auto", "en", "1.0", RELATIVE, 1260, -1),
    ("compact", "short", "fr", "35357670", COMPACT, 61, -1),
    ("compact", "long", "fr", "35357670", COMPACT, 64, -1),
    ("compact", "long", "ja", "35357670", COMPACT, 67, -1),
    ("compact", "long", "bn", "35357670", COMPACT, 71, -1),
    ("compact", "long", "fr", "1000", COMPACT, 75, -1),
    ("compact", "short", "sv", "1234", COMPACT, 105, -1),
    ("compact", "long", "sv", "1234", COMPACT, 190, -1),
    ("compact", "short", "en", "0", COMPACT, 275, -1),
    ("compact", "short", "en", "2", COMPACT, 276, -1),
    ("compact", "short", "en", "843", COMPACT, 277, -1),
    ("compact", "short", "en", "2207", COMPACT, 278, -1),
    ("compact", "short", "en", "15127", COMPACT, 279, -1),
    ("compact", "short", "en", "3010349", COMPACT, 280, -1),
    ("compact", "short", "en", "-13132", COMPACT, 281, -1),
    ("compact", "short", "en", "+2500", COMPACT, 288, -1),
    ("compact", "short", "en", "999499.99", COMPACT, 306, -1),
    ("compact", "short", "en", "999500.00", COMPACT, 310, -1),
    ("compact", "short", "en", "1650", COMPACT, 314, -1),
    ("compact", "short", "en", "1750", COMPACT, 318, -1),
    ("compact", "short", "en", "1950", COMPACT, 320, -1),
    ("compact", "short", "en", "-1172700", COMPACT, 323, -1),
    ("compact", "short", "en", "0.2222", COMPACT, 327, -1),
    ("compact", "short", "en", "999499.99", COMPACT, 348, -1),
    ("compact", "short", "en", "1000000000000000", COMPACT, 658, -1),
    ("compact", "short", "en", "10000000000000000", COMPACT, 659, -1),
    ("compact", "short grouping=always", "en", "1000000000000000", COMPACT, 664, -1),
    ("compact", "short grouping=always", "en", "10000000000000000", COMPACT, 665, -1),
    ("compact", "short grouping=never", "en", "1000000000000000", COMPACT, 670, -1),
    ("compact", "short grouping=never", "en", "10000000000000000", COMPACT, 671, -1),
    ("compact", "long", "en", "1000000000000000", COMPACT, 676, -1),
    ("compact", "long", "en", "10000000000000000", COMPACT, 677, -1),
    ("compact", "long grouping=always", "en", "1000000000000000", COMPACT, 682, -1),
    ("compact", "long grouping=always", "en", "10000000000000000", COMPACT, 683, -1),
    ("compact", "long grouping=never", "en", "1000000000000000", COMPACT, 688, -1),
    ("compact", "long grouping=never", "en", "10000000000000000", COMPACT, 689, -1),
    ("compact", "short", "ar", "3000000", COMPACT, 743, -1),
    ("compact", "short", "lo", "12345", COMPACT, 759, -1),
    ("compact", "short", "lo-u-nu-laoo", "12345", COMPACT, 760, -1),
]


def rust_string(text):
    text = re.sub(r"\\u\{([0-9a-fA-F]+)\}", lambda m: chr(int(m.group(1), 16)), text)
    return text.replace('\\"', '"').replace("\\\\", "\\")


def relative_macro_cases():
    """The cases of generate_test! in ICU4X's relative time tests: for each test, the constructor (width and unit), the
    Numeric option, and the (number, text) pairs of en and of ar-EG, each on its own line."""
    lines = open(os.path.join(ICU4X, RELATIVE), encoding="utf-8").read().split("\n")
    cases, i = [], 0
    while i < len(lines):
        if lines[i].startswith("generate_test!("):
            constructor = re.match(r"\s*try_new_(long|short|narrow)_(\w+),", lines[i + 2]).groups()
            numeric = re.match(r"\s*Numeric::(Always|Auto),", lines[i + 3]).group(1).lower()
            locale, j = None, i + 4
            while not lines[j].startswith(");"):
                if lines[j].strip() == "[":
                    locale = "en" if locale is None else "ar-EG"
                pair = re.match(r'\s*\((-?\d+), "((?:[^"\\]|\\.)*)"\)', lines[j])
                if pair:
                    cases.append(("relative", "%s %s %s" % (constructor[0], constructor[1], numeric), locale, pair.group(1),
                                  RELATIVE, j + 1, -1))
                j += 1
            i = j
        i += 1
    return cases


def units_cases():
    """The (locale, Category::unit(), "value", options, "text") tuples of ICU4X's CategorizedFormatter tests."""
    text = open(os.path.join(ICU4X, UNITS), encoding="utf-8").read()
    tests = text[text.index("mod tests"):]
    offset = text[:text.index("mod tests")].count("\n")
    cases = []
    for m in re.finditer(r'\(\s*locale!\("([^"]+)"\),\s*\w+::(\w+)\(\),\s*"([^"]+)",\s*(?:UnitsFormatterOptions::default\(\)|'
                         r'UnitsFormatterOptions \{\s*width: Width::(\w+),[^}]*\}),\s*"((?:[^"\\]|\\.)*)",\s*\)', tests):
        locale, unit, value, width, expected = m.groups()
        line = offset + tests[:m.end()].count("\n")   # the line of the expected text, just before ")"
        cases.append(("units", "%s %s" % (unit.replace("_", "-"), (width or "Short").lower()), locale, value, UNITS, line, -1))
    written = len(re.findall(r'^\s*locale!\("', tests, re.M))   # not the lines that ICU4X has commented out
    if len(cases) != written:
        raise SystemExit("read %d of %d unit cases" % (len(cases), written))
    return cases


def main():
    out, files = [], {}
    macro = relative_macro_cases()
    if len(macro) != 48 * 14:
        raise SystemExit("read %d cases of generate_test!, not 672" % len(macro))
    for formatter, settings, locale, value, path, line, index in CASES + macro + units_cases():
        lines = files.setdefault(path, open(os.path.join(ICU4X, path), encoding="utf-8").read().split("\n"))
        literals = re.findall(r'"((?:[^"\\]|\\.)*)"', lines[line - 1])
        if not literals:
            raise SystemExit("%s:%d has no string literal: %s" % (path, line, lines[line - 1]))
        out.append({"formatter": formatter, "settings": settings, "locale": locale, "value": value,
                    "expected": rust_string(literals[index]), "source": "%s:%d" % (path, line)})
    json.dump(out, open(os.path.join(ROOT, "Tests/Golden/icu4x-formatter-tests.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=0)
    print("%d cases" % len(out))


main()
