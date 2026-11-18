"""The tables of ICU4C's compact decimal format test (icu4c/source/test/intltest/compactdecimalformattest.cpp), as lines.

    python3 compactdecimalformattest_cases.py <compactdecimalformattest.cpp>

Each test calls CheckLocale or CheckLocaleWithCurrency with a locale, a style (short, long), a currency, and a table
of numbers and expected texts; the format has at most 2 significant digits. Each line of the output: the test, the
locale, the skeleton of the format ("compact-short @#", with "currency/USD"), the number, the expected text.
"""
import re
import sys

LOCALES = {"Locale::getJapan()": "ja-JP"}


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    tables = {}
    for name, body in re.findall(r"ExpectedResult (\w+)\[\] = \{(.*?)\};", source, re.S):
        rows = []
        for value, text in re.findall(r"\{\s*([-0-9.Ee]+),\s*\"((?:[^\"\\\\]|\\\\.)*)\"\s*\}", body):
            text = re.sub(r"\\\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), text)
            rows.append((value, text))
        tables[name] = rows
    for test, body in re.findall(r"^void CompactDecimalFormatTest::(\w+)\(\) \{(.*?)^\}", source, re.S | re.M):
        call = re.search(r"CheckLocale(WithCurrency)?\(\s*([^,]+),\s*UNUM_(SHORT|LONG),\s*(?:u\"(\w+)\",\s*)?(\w+),", body)
        if not call:
            continue
        locale = LOCALES.get(call.group(2).strip(), call.group(2).strip().strip('"').replace("_", "-"))
        skeleton = "compact-%s" % call.group(3).lower() + (" currency/%s" % call.group(4) if call.group(4) else "") + " @#"
        for value, text in tables[call.group(5)]:
            print("\t".join([test, locale, skeleton, value, text]))


main()
