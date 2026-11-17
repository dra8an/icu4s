"""The cases of ICU4C's data-driven date format test (icu4c/source/test/testdata/format.txt), as lines.

    python3 format_txt.py <format.txt>

Each line of the output: the test, the number of the case in the test, locale, zone, spec, date, the expected text.
Only the tests that format (their settings have the type "date_format").
"""
import re
import sys


def unescape(text):
    return re.sub(r"\\u([0-9A-Fa-f]{4})", lambda match: chr(int(match.group(1), 16)), text).replace('\\"', '"')


def main():
    text = open(sys.argv[1], encoding="utf-8-sig").read()
    text = re.sub(r"^\s*//.*$", "", text, flags=re.M)          # whole-line comments
    for match in re.finditer(r"^        (Test\w+) ?\{(.*?)^        \}", text, re.S | re.M):
        name, body = match.group(1), match.group(2)
        settings = body[body.index("Settings"):body.index("Headers")]
        if '"date_format"' not in settings:
            continue
        cases = body[body.index("Cases {"):]
        number = 0
        for case in re.finditer(r"\{\s*((?:\"(?:[^\"\\]|\\.)*\"\s*,?\s*(?://[^\n]*)?\s*)+)\}", cases):
            strings = [unescape(s) for s in re.findall(r"\"((?:[^\"\\]|\\.)*)\"", re.sub(r"//[^\n\"]*$", "", case.group(1), flags=re.M))]
            number += 1
            if len(strings) != 5:
                sys.exit("%s, case %d: %d strings" % (name, number, len(strings)))
            print("\t".join([name, str(number)] + strings))


main()
