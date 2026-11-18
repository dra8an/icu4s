"""Takes the conversion cases out of ICU4C's test/testdata/calendar.txt (TestCalendarConversion, run by
intltest/dadrcal.cpp): a locale with a calendar, the fields in that calendar, and the fields in the Gregorian
calendar (an empty value is the value of the other set, as CalendarFieldsSet::parseFrom does).

    python3 calendar_txt_cases.py <icu4c/source> > Tests/Golden/calendar-txt-convert.tsv

A line, with tabs: the calendar, the fields of the calendar, the Gregorian fields (each "NAME=value" with commas).
"""
import os
import re
import sys

text = open(os.path.join(sys.argv[1], "test/testdata/calendar.txt"), encoding="utf-8").read()
text = re.sub(r"//[^\n]*", "", text)
section = text[text.index("TestCalendarConversion"):text.index("TestCalendarOperations")]
cases = section[section.index("Cases"):]
for locale, source, gregorian in re.findall(r'\{\s*"([^"]+)"\s*,\s*"([^"]*)"\s*,\s*"([^"]*)"\s*,?\s*\}', cases):
    print("\t".join([locale.split("@calendar=")[1], source, gregorian]))
