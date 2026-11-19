"""Takes the table of caltest.cpp TestChineseCalendarMapping out of ICU4C's intltest/caltestdata.h: Gregorian dates
and their Chinese dates (from the Hong Kong Observatory), 7,306 rows.

    python3 -I -B caltest_chinese_mapping.py <icu4c/source> > Tests/Golden/caltest-chinese-mapping.tsv

A line, with tabs: the Gregorian year, month (from 1), day; the Chinese year of the cycle, month (from 1), 1 for a leap
month, day. The rows that ICU4C comments out (the cases that it fails) are left out.
"""
import os
import re
import sys

text = open(os.path.join(sys.argv[1], "test/intltest/caltestdata.h"), encoding="utf-8").read()
# The rows that ICU4C comments out ("//#": the cases that it fails) are left out too.
text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
text = re.sub(r"//[^\n]*", "", text)
rows = re.findall(r"\{\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\s*\}", text)
for row in rows:
    if row[0] != "0":
        print("\t".join(row))
