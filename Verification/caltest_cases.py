"""Takes the cases of the TestBasicConversion tests out of ICU4C's intltest/caltest.cpp: the calendar and the 25
expected fields of AsssertCalendarFieldValue at test_time (1 November 2022, 04:44:51.323 GMT), in its order:
era, year, month (from 0), week of year, week of month, date, day of year, day of week (1 Sunday), day of week in
month, am/pm, hour, hour of day, minute, second, millisecond, zone offset, DST offset, year of the week, local day
of week, extended year, Julian day, milliseconds in day, is leap month.

    python3 caltest_cases.py <icu4c/source> > Tests/Golden/caltest-basic-conversion.tsv
"""
import os
import re
import sys

src = open(os.path.join(sys.argv[1], "test/intltest/caltest.cpp"), encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
src = re.sub(r"//[^\n]*", "", src)
time = re.search(r"test_time\s*=\s*([0-9]+)", src).group(1)
for m in re.finditer(r"AsssertCalendarFieldValue\(\s*cal\.getAlias\(\),\s*test_time,\s*\"([^\"]+)\",(.*?)\);", src, flags=re.S):
    values = [v.strip() for v in m.group(2).split(",") if v.strip()]
    print("\t".join([m.group(1), time] + [str(int(v)) for v in values]))
