"""Takes the date tables out of ICU4C's intltest/incaltst.cpp:
  quasi   the tables of quasiGregorianTest (TestGregorian, TestBuddhist, TestTaiwan, TestJapanese):
          calendar, era, year, Gregorian year, month (from 0), day
  persian the table of TestPersian: Gregorian year, month, day, Persian year, month, day
  rd      persianTestCases1 (TestPersianJulianDayToYMD, TestPersianYMDToJulianDay): R.D. day, Persian year, month, day
  jan1    persianTestCases2 (TestPersianJan1ToGregorian, TestGregorianToPersian): a Persian year, 1 if it is a leap
          year, and the Gregorian year, month, day of its first day

    python3 incaltst_cases.py <icu4c/source> > Tests/Golden/incaltst-cases.tsv
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/intltest/incaltst.cpp"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
MONTHS = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
CONSTANTS = {"GregorianCalendar::AD": 1, "GregorianCalendar::BC": 0, "JapaneseCalendar_MEIJI": 232, "JapaneseCalendar_TAISHO": 233,
             "JapaneseCalendar_SHOWA": 234, "JapaneseCalendar_HEISEI": 235, "JapaneseCalendar_REIWA": 236}
CONSTANTS.update({"UCAL_" + m: i for i, m in enumerate(MONTHS)})
CONSTANTS.update({"true": 1, "false": 0})


def numbers(text):
    return [CONSTANTS[t] if t in CONSTANTS else int(t) for t in (x.strip() for x in text.split(",")) if t]


def body(name):
    return re.search(r"\nvoid IntlCalendarTest::%s\s*\(\s*\)\s*\{(.*?)\n\}" % name, src, flags=re.S).group(1)


for name, calendar in [("TestGregorian", "gregorian"), ("TestBuddhist", "buddhist"), ("TestTaiwan", "roc"), ("TestJapanese", "japanese")]:
    data = numbers(re.search(r"data\[\]\s*=\s*\{(.*?)\};", body(name), flags=re.S).group(1))
    data = data[:data.index(-1)]
    for i in range(0, len(data), 5):
        print("\t".join(["quasi", calendar] + [str(v) for v in data[i:i + 5]]))
data = numbers(re.search(r"data\[\]\s*=\s*\{(.*?)\};", body("TestPersian"), flags=re.S).group(1))
data = data[:data.index(-1)]
for i in range(0, len(data), 6):
    print("\t".join(["persian"] + [str(v) for v in data[i:i + 6]]))
for name, kind in [("persianTestCases1", "rd"), ("persianTestCases2", "jan1")]:
    table = re.search(r"%s\[\]\s*=?\s*\{(.*?)\};" % name, src, flags=re.S).group(1)
    for row in re.findall(r"\{([^{}]*)\}", table):
        print("\t".join([kind] + [str(v) for v in numbers(row)]))
