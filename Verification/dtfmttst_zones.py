"""The cases of TestTimeZoneDisplayName of ICU4C's date format test (dtfmttst.cpp), as lines.

    python3 dtfmttst_zones.py <dtfmttst.cpp>

Each line: the locale, the zone, the date (UTC, "2004-01-15T00:00:00Z"), the pattern, the expected text.
The sixth text of a case in the C++ file is not used there, and is not taken.
"""
import re
import sys


def text_of(literal):
    body = re.sub(r"\\(.)", lambda m: m.group(0) if m.group(1) in "ux" else m.group(1), literal)
    return re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), body)


def main():
    source = open(sys.argv[1], encoding="utf-8").read()
    body = source[source.index("void DateFormatTest::TestTimeZoneDisplayName()"):source.index("void DateFormatTest::TestTimeZoneInLocale()")]
    body = re.sub(r"^\s*//.*$", "", body, flags=re.M)
    string = r'"((?:[^"\\]|\\.)*)"'
    for row in re.finditer(r"\{\s*" + r"\s*,\s*".join([string] * 6) + r"\s*\}", body):
        print("\t".join(text_of(part) for part in row.groups()[:5]))


main()
