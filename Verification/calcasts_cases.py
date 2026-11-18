"""Takes the cases out of ICU4C's intltest/calcasts.cpp: for each calendar of the file, its table of Julian dates
(days from 1 January 4713 BC, 12:00) and the expected era, year, month (from 1), day, day of the week (1 Sunday),
hour, minute, second. The Ethiopic table runs again for ethiopic-amete-alem, with the era 1 made 0 and 5500 added to
its years, as the test does.

    python3 calcasts_cases.py <icu4c/source> > Tests/Golden/calcasts-cases.tsv
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/intltest/calcasts.cpp"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
DAYS = {"SUN": 1, "MON": 2, "TUE": 3, "WED": 4, "THU": 5, "FRI": 6, "SAT": 7}
# The months of the calendar classes, from ICU4C's headers ("TISHRI, HESHVAN, ..." in their enums).
CLASS = {}
for header, name in [("hebrwcal.h", "HebrewCalendar"), ("indiancal.h", "IndianCalendar"), ("coptccal.h", "CopticCalendar"),
                     ("ethpccal.h", "EthiopicCalendar")]:
    text = re.sub(r"/\*.*?\*/|//[^\n]*", "", open(os.path.join(sys.argv[1], "i18n", header), encoding="utf-8").read(), flags=re.S)
    for enum in re.findall(r"enum\s*\w*\s*\{(.*?)\}", text, flags=re.S):
        names = [item.split("=")[0].strip() for item in enum.split(",") if item.strip()]
        if len(names) >= 12 and all(n.isupper() for n in names):
            for i, n in enumerate(names):
                CLASS["%s::%s" % (name, n)] = i


def evaluate(expression, constants):
    expression = expression.strip()
    for key in sorted(constants, key=len, reverse=True):
        expression = re.sub(r"(?<![\w:])%s(?![\w])" % re.escape(key), str(constants[key]), expression)
    if not re.fullmatch(r"[-+0-9 ()]+", expression):
        raise ValueError(expression)
    return eval(expression)
for function, calendar in [("IslamicCivil", "islamic-civil"), ("Hebrew", "hebrew"), ("Indian", "indian"), ("Coptic", "coptic"),
                           ("Ethiopic", "ethiopic")]:
    body = re.search(r"void CalendarCaseTest::%s\s*\(\s*\)\s*\{(.*?)\n\}" % function, src, flags=re.S).group(1)
    table = re.search(r"tests\[\]\s*=\s*\{(.*)\};", body[:body.index("doTestCases")], flags=re.S).group(1)
    constants = dict(DAYS)
    for name, expression in re.findall(r"static const int32_t\s+(\w+)\s*=\s*([^;]+);", body):
        constants[name] = evaluate(expression, {**CLASS, **constants})
    for row in re.findall(r"\{([^{}]*)\}", table):
        values = [v.strip() for v in row.split(",") if v.strip()]
        if evaluate(values[1], constants) < 0:
            break
        numbers = [values[0]] + [str(evaluate(v, constants)) for v in values[1:]]
        print("\t".join([calendar] + numbers))
        if calendar == "ethiopic":
            era, year = int(numbers[1]), int(numbers[2])
            if era == 1:
                era, year = 0, year + 5500
            print("\t".join(["ethiopic-amete-alem", values[0], str(era), str(year)] + numbers[3:]))
