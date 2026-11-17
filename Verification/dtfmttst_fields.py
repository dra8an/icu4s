"""The cases of TestNonGregoFmtParse of ICU4C's date format test (dtfmttst.cpp), as lines for
Verification/oracle/icu_resolve.cpp: a date as fields of a calendar, and the expected text.

    python3 dtfmttst_fields.py <dtfmttst.cpp>

Each line: the test, the number of the case, locale, zone (empty), spec, the fields, the expected text.
"""
import re
import sys


def text_of(literal):
    body = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', literal))
    body = re.sub(r"\\\\", "\\\\", body)
    return re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), body)


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    body = source[source.index("void DateFormatTest::TestNonGregoFmtParse()"):source.index("void DateFormatTest::TestFormatsWithNumberSystems()")]
    arrays = {}
    for match in re.finditer(r"const CalAndFmtTestItem (\w+)\[\] = \{(.*?)\n    \};", body, re.S):
        rows = re.findall(r"\{\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\w+\(\"(?:[^\"\\]|\\.)*\"\))\s*\}", match.group(2))
        arrays[match.group(1)] = [(row[:6], text_of(row[6])) for row in rows if row[1] != "0"]
    items = body[body.index("const TestNonGregoItem items[]"):]
    number = 0
    for locale, style, pattern, array in re.findall(r'\{ "([^"]+)",\s*DateFormat::(\w+),\s*(\w+\("(?:[^"\\]|\\.)*"\)),\s*(\w+) \}', items):
        spec = "DATE=LONG" if style == "kLong" else "PATTERN=" + text_of(pattern)
        if style not in ("kLong", "kNone"):
            sys.exit("a style that the script does not know: %s" % style)
        for (era, year, month, day, hour, minute), expected in arrays[array]:
            number += 1
            fields = "ERA=%s,YEAR=%s,MONTH=%s,DATE=%s,HOUR_OF_DAY=%s,MINUTE=%s" % (era, year, month, day, hour, minute)
            print("\t".join(["TestNonGregoFmtParse", str(number), locale, "", spec, fields, expected]))


main()
