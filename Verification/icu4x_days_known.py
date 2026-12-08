"""The days of the Chinese and Korean calendars against ICU4X (overnight T28): every day of 1645-2100 (the years that
ICU4X does not approximate), as `icu4s-verify calendar-arithmetic` and the oracle write a day's fields ("F" lines).
The days before 1921 are known differences (Verification/known-differences.md): icu4s has ICU's days, computed for every
year (decision 105); ICU4X has published tables from 1900 (the Qing years) and 1912, and another computation before.

    python3 -I -B icu4x_days_known.py <icu4s output> <ICU4X output>    (with --cases: writes the cases)
"""
import sys

if sys.argv[1] == "--cases":
    first, last = int(1721425.5 + 365.2425 * 1644), int(1721425.5 + 365.2425 * 2100)
    print("\n".join("F\t%s\t%d" % (calendar, day) for calendar in ("chinese", "dangi") for day in range(first, last)))
    sys.exit(0)
ours = open(sys.argv[1], encoding="utf-8").read().splitlines()
theirs = open(sys.argv[2], encoding="utf-8").read().splitlines()
known, new = 0, []
for a, b in zip(ours, theirs):
    if a == b:
        continue
    year = int(a.split("\t")[3].rsplit("-", 2)[0])
    if year < 1921:
        known += 1
    else:
        new.append((a, b))
print("compared: %d days. The same: %d. Known (before 1921): %d. New: %d" % (len(ours), len(ours) - known - len(new), known, len(new)))
for a, b in new[:10]:
    print("  new: %s | ICU4X %s" % (a, b.split("\t")[-1]))
