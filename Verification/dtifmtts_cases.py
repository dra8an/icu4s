"""The data tables of ICU4C's date interval tests, as lines: icu4c/source/test/intltest/dtifmtts.cpp and
icu4c/source/test/cintltst/cdateintervalformattest.c.

    python3 dtifmtts_cases.py <dtifmtts.cpp> <cdateintervalformattest.c> <icu_parse_dates program> <folder of ICU4C's libraries>

Each line of the output is one case: the test, the locale, its calendar, the time zone, the capitalization (none,
begin, list, alone), the skeleton, the two points in time in milliseconds, the expected text.

- testFormat, testHourMetacharacters (dtifmtts.cpp): the tables of the helper `expect`: a pattern for the dates, then
  for each case a locale, two dates, a skeleton and the expected text. The test parses the dates with a formatter of
  root in the calendar of the locale, in the zone of ICU4C's tests (America/Los_Angeles); the program
  icu_parse_dates (Verification/oracle) does the same and gives the calendar and the points in time.
- testFormatMillisecond (dtifmtts.cpp): a date (the month from 0), two times with milliseconds, in English.
- TestDateIntervalFormat (cdateintervalformattest.c): locale, skeleton, capitalization, zone, two points in time.
- TestFPos_SkelWithSeconds (cdateintervalformattest.c): a start time and 9 differences, in GMT; the texts (the field
  positions of the test are not taken).

The script runs the program with the folder of ICU4C's libraries on its library path (macOS does not pass
DYLD_LIBRARY_PATH on to Python).
"""
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from dtfmttst_tables import c_strings

MACROS = {"JP_ERA_2019_ROOT": "Reiwa", "JP_ERA_2019_JA": "\\u4EE4\\u548C", "JP_ERA_2019_NARROW": "R"}
CONTEXTS = {"CAP_NONE": "none", "CAP_BEGIN": "begin", "CAP_LIST": "list", "CAP_ALONE": "alone"}
LOS_ANGELES = "America/Los_Angeles"


def unescape(text):
    return re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), text)


def number(expression, macros):
    """A C expression of numbers and the macros of the C file, as a number."""
    for name, value in macros.items():
        expression = re.sub(r"\b%s\b" % name, "(%s)" % value, expression)
    return float(eval(expression, {"__builtins__": {}}))


def parsed(requests):
    """The calendar and the points in time of (locale, pattern, date, date), from icu_parse_dates."""
    environment = dict(os.environ, DYLD_LIBRARY_PATH=sys.argv[4], LD_LIBRARY_PATH=sys.argv[4])
    text = "".join("\t".join(request) + "\n" for request in requests)
    answer = subprocess.run([sys.argv[3]], input=text, capture_output=True, text=True, check=True, env=environment).stdout.splitlines()
    assert len(answer) == len(requests)
    return [line.split("\t") for line in answer]


def cpp_cases(path):
    source = open(path, encoding="utf-8").read()
    for name, value in MACROS.items():
        source = source.replace(name, '"%s"' % value)
    functions = dict(zip(*[iter(re.split(r"^void DateIntervalFormatTest::(\w+)\(", source, flags=re.M)[1:])] * 2))
    tables = []
    for name, body in functions.items():
        if not re.search(r"^\s*expect\(DATA,", body, re.M):
            continue
        data = c_strings(re.search(r"const char\s*\*\s*DATA\[\]\s*=\s*\{(.*?)\n\s*\};", body, re.S).group(1))
        for at in range(1, len(data), 5):
            locale, first, second, skeleton, text = data[at:at + 5]
            tables.append((name, locale, data[0], first, second, skeleton, text))
    # testFormatMillisecond: the calendar of en (Gregorian) in the zone of the tests; the month is from 0.
    for row in re.finditer(r'\{\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*"(\w+)",\s*u"((?:[^"\\]|\\.)*)"\}',
                           functions["testFormatMillisecond"]):
        y, m, d, h1, n1, s1, ms1, h2, n2, s2, ms2 = (int(v) for v in row.groups()[:11])
        first = "CE %d %02d %02d %02d:%02d:%02d" % (y, m + 1, d, h1, n1, s1)
        second = "CE %d %02d %02d %02d:%02d:%02d" % (y, m + 1, d, h2, n2, s2)
        tables.append(("testFormatMillisecond", "en", "GGGGG y MM dd HH:mm:ss", first, second, row.group(12), unescape(row.group(13)), ms1, ms2))
    answers = parsed([(c[1], c[2], c[3], c[4]) for c in tables])
    for case, (calendar, a, b) in zip(tables, answers):
        extra = case[7:] or (0, 0)
        yield (case[0], case[1], calendar, LOS_ANGELES, "none", case[5], "%d" % (int(a) + extra[0]), "%d" % (int(b) + extra[1]), case[6])


def c_cases(path):
    source = open(path, encoding="utf-8").read()
    macros = dict(re.findall(r"^#define (\w+)\s+(\S[^/\n]*?)\s*(?:/\*.*)?$", source, re.M))
    zones = {"tzUSPacific": "US/Pacific", "tzAsiaTokyo": "Asia/Tokyo"}
    items = source[source.index("static const DateIntervalFormatTestItem testItems[]"):]
    items = items[:items.index("};")]
    for row in re.finditer(r'\{\s*"([\w-]+)",\s*"(\w+)",\s*(CAP_\w+),\s*(\w+),\s*([^,]+),\s*([^,]+),\s*u"((?:[^"\\]|\\.)*)"\s*\}', items):
        locale, skeleton, context, zone, first, second, text = row.groups()
        yield ("TestDateIntervalFormat", locale, "gregorian", zones[zone], CONTEXTS[context], skeleton,
               "%d" % number(first, macros), "%d" % number(second, macros), unescape(text))
    start = number(re.search(r"static const UDate startTime = ([^;]+);", source).group(1), {})
    deltas = [float(v) for v in re.findall(r"^\s*([0-9.]+), //", source[source.index("static const double deltas[]"):].split("};")[0], re.M)]
    expected = {}
    for name, body in re.findall(r"static const ExpectPosAndFormat (\w+)\[kNumDeltas\] = \{(.*?)\n\};", source, re.S):
        # Plain C strings with "\\uXXXX", which the test unescapes at run time (u_unescape).
        expected[name] = [unescape(text.replace("\\\\", "\\")) for text in re.findall(r'\{\s*\d+,\s*\d+,\s*"((?:[^"\\]|\\.)*)"\s*\}', body)]
    for locale, skeleton, name in re.findall(r'\{\s*"(\w+)",\s*"(\w+)",\s*UDAT_\w+,\s*(\w+)\s*\}', source):
        assert len(expected[name]) == len(deltas)
        for delta, text in zip(deltas, expected[name]):
            yield ("TestFPos_SkelWithSeconds", locale, "gregorian", "GMT", "none", skeleton, "%d" % start, "%d" % (start + delta), text)


def main():
    for case in list(cpp_cases(sys.argv[1])) + list(c_cases(sys.argv[2])):
        print("\t".join(case))


main()
