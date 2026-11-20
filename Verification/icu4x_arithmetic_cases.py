"""Takes the date arithmetic cases out of ICU4X's snapshot files (components/calendar/src/tests/snapshots, ICU4X 2.4.0),
for the tests of PlainDate (decision 102): the bar for date arithmetic is ICU4X.

    python3 -I -B icu4x_arithmetic_cases.py <icu4x> <Tests/Golden>

It writes 3 files:
- icu4x-arithmetic.tsv, from test_arithmetic: calendar; start (extended year, month code, day); the duration (sign,
  years, months, weeks, days); the end with constrain (extended year, month code, day); the duration that until gives
  back (sign, years, months, weeks, days); 1 if adding with reject fails. The largest unit of until is years when the
  duration has years, months when it has months, else days.
- icu4x-date-add.tsv, from date_add_snapshot: calendar; the start as an ISO date; the duration (years, months, weeks,
  days); the result: the year (era year, or year of the cycle), the era or the related ISO year, the month as its
  position in the year, the day.
- icu4x-date-until.tsv, from test_date_until_snapshot: calendar; 2 day numbers (from, to); the largest unit; the
  duration (sign, years, months, weeks, days).
"""
import os
import re
import sys

folder = os.path.join(sys.argv[1], "components/calendar/src/tests/snapshots")
out = sys.argv[2]


def body(path):
    text = open(path, encoding="utf-8").read()
    return text.split("\n---\n", 1)[1] if text.startswith("---") else text


arithmetic, adds, untils = [], [], []
date_re = r"(-?\d+)\.(M\d\dL?)\.(\d+)"
duration_re = r"([+-])\s*(\d+)y\s+(\d+)m\s+(\d+)w\s+(\d+)d"
for name in sorted(os.listdir(folder)):
    path = os.path.join(folder, name)
    if "__test_arithmetic__date_arithmetic_" in name:
        for line in body(path).split("\n"):
            m = re.match(r"\s*" + date_re + r"\s+" + duration_re + r"\s+=\s+" + date_re + r"\s+\(([^)]+(?:\))?)\)(.*)$", line)
            if not m:
                assert not line.strip(), line
                continue
            g = m.groups()
            calendar, rest = g[11], g[12]
            back = list(g[3:8])
            r = re.search(r"round-trip duration: " + duration_re, rest)
            if r:
                back = list(r.groups())
            rejected = "1" if "; rejected" in rest else "0"
            arithmetic.append([calendar, *g[0:3], *g[3:8], *g[8:11], *back, rejected])
    elif "__date_add_snapshot_" in name:
        calendar = None
        iso = None
        for line in body(path).split("\n"):
            if re.match(r"^\d+-\d+-\d+$", line.strip()):
                iso = line.strip().split("-")
            m = re.match(r"\s+\+(.*?) → Date\((-?\d+)-(\d+)-(\d+), (.*?), for calendar (.*)\)$", line)
            if m:
                text, year, month, day, era, calendar = m.groups()
                parts = {u: 0 for u in "ymwd"}
                for amount, unit in re.findall(r"(\d+)([ymwd])", text):
                    parts[unit] = int(amount)
                era = era[len("ISO year "):] if era.startswith("ISO year ") else era.removesuffix(" era")
                adds.append([calendar, *iso, *(str(parts[u]) for u in "ymwd"), year, era, month, day])
    elif "__date_until_snapshot_" in name:
        calendar = re.search(r"__date_until_snapshot_(.*)\.snap$", name).group(1)
        pair = None
        for line in body(path).split("\n"):
            m = re.match(r"^(-?\d+) R\.D\. .* - (-?\d+) R\.D\. ", line)
            if m:
                pair = (m.group(2), m.group(1))   # "to - from": from is the second
            m = re.match(r"\s+(Years|Months|Weeks|Days): DateDuration \{ is_negative: (\w+), years: (\d+), months: (\d+), weeks: (\d+), days: (\d+) \}", line)
            if m:
                unit, negative, *ymwd = m.groups()
                untils.append([calendar, *pair, unit.lower(), "-" if negative == "true" else "+", *ymwd])

for filename, rows in (("icu4x-arithmetic.tsv", arithmetic), ("icu4x-date-add.tsv", adds), ("icu4x-date-until.tsv", untils)):
    with open(os.path.join(out, filename), "w", encoding="utf-8") as f:
        for row in rows:
            f.write("\t".join(row) + "\n")
    print(filename, len(rows))
