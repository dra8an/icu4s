"""The tables of TestFormatPeriodEn of ICU4C's measure format test (icu4c/source/test/intltest/measfmttest.cpp), as lines.

    python3 measfmttest_periods.py <measfmttest.cpp>

Each line of the output: the table, the locale, the width (wide, short, narrow, numeric), the measures ("1 minute,
59.9996 second"), the expected text. The test formats each with a MeasureFormat of the locale and the width, and a
NumberFormat of the locale with at most 4 fraction digits. The 2 tables with a spelled-out number format (RBNF) are
not taken: the library has no spell-out.
"""
import re
import sys

TABLES = {"fullData": ("en", "wide"), "abbrevData": ("en", "short"), "narrowData": ("en", "narrow"), "numericData": ("en", "numeric"),
          "fullDataDe": ("de", "wide"), "numericDataDe": ("de", "numeric"), "numericDataBn": ("bn", "numeric"),
          "numericDataBnLatn": ("bn-u-nu-latn", "numeric")}


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    body = source[source.index("void MeasureFormatTest::TestFormatPeriodEn()"):]
    body = body[:body.index("\nvoid MeasureFormatTest::", 10)]
    measures = {}
    for name, items in re.findall(r"Measure (t_\w+)\[\] = \{(.*?)\};", body, re.S):
        values = re.findall(r"Measure\(\s*(?:static_cast<double>\()?\s*(-?[\d.]+)\)?,\s*(?:MeasureUnit::create(\w+)\(status\)|TimeUnit::createInstance\(\s*TimeUnit::UTIMEUNIT_(\w+), status\))", items)
        measures[name] = ",".join("%s %s" % (value, (unit or other).lower()) for value, unit, other in values)
    for table, items in re.findall(r"ExpectedResult (\w+)\[\] = \{(.*?)\};", body, re.S):
        if table not in TABLES:
            continue
        locale, width = TABLES[table]
        for name, text in re.findall(r"\{(t_\w+), UPRV_LENGTHOF\(\w+\), \"((?:[^\"\\\\]|\\\\.)*)\"\}", items):
            # "\\u0995" in the C file is unescaped by the test at run time.
            text = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), text.replace("\\\\", "\\"))
            print("\t".join([table, locale, width, measures[name], text]))


main()
