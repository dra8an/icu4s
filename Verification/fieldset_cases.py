"""Writes the cases of the field sets of decision 108: Verification/fieldset-cases.txt (the field sets) and
Verification/fieldset-instants.txt (the instants, seconds since 1970), Verification/fieldset-pairs.txt (2 instants on each
line, for the ranges). icu4s-verify fieldsets and the oracle
icu_field_sets.cpp read both; the form of a field set is in the first comment of the oracle.

    python3 -I -B Verification/fieldset_cases.py
"""
import calendar
import datetime

sets = []
for kind in ["d", "md", "ymd", "de", "mde", "ymde", "e", "y", "m", "ym"]:
    for length in ["long", "medium", "short"]:
        sets.append(f"{kind} {length} auto auto - -")
for kind in ["ymd", "ymde", "y", "ym"]:
    for length in ["long", "medium", "short"]:
        for style in ["full", "withEra"]:
            sets.append(f"{kind} {length} auto {style} - -")
for kind in ["d", "md", "ymd"]:
    for length in ["medium", "short"]:
        sets.append(f"{kind} {length} column auto - -")
for precision in ["hour", "minute", "second", "subsecond3", "minuteOptional"]:
    for alignment in ["auto", "column"]:
        sets.append(f"t - {alignment} auto {precision} -")
for kind in ["ymdt", "mdet", "ymdet", "dt", "et"]:
    for length in ["long", "medium", "short"]:
        sets.append(f"{kind} {length} auto auto minute -")
sets += ["ymdt short auto auto second -", "ymdt medium auto auto minuteOptional -", "ymdt short column full minute -"]
for style in ["specificLong", "specificShort", "genericLong", "genericShort", "localizedOffsetLong", "localizedOffsetShort", "location", "exemplarCity"]:
    sets.append(f"zone - auto auto - {style}@Europe/Berlin")
sets += ["zone - auto auto - specificShort@America/Los_Angeles", "zone - auto auto - genericShort@America/Los_Angeles",
         "t - auto auto minute specificLong@Asia/Tokyo", "ymdt medium auto auto minute specificShort@America/New_York",
         "ymdt long auto auto second genericLong@Australia/Sydney"]
open("Verification/fieldset-cases.txt", "w").write("\n".join(sets) + "\n")


def seconds(year, month, day, hour=0, minute=0, second=0, fraction=0.0):
    # Proleptic Gregorian (datetime) for years from 1; the instants before are written by hand.
    return calendar.timegm(datetime.datetime(year, month, day, hour, minute, second).timetuple()) + fraction


instants = [seconds(2025, 1, 5, 15, 7, 9, 0.25), seconds(2024, 7, 14, 8, 0, 0), seconds(1900, 7, 14, 8, 0, 0),
            seconds(77, 6, 30, 0, 0, 0), seconds(2049, 12, 31, 23, 59, 59), 0, -93692592000 + 43200]
open("Verification/fieldset-instants.txt", "w").write("\n".join(repr(float(s)) if s != int(s) else str(int(s)) for s in instants) + "\n")
# Ranges: pairs that differ in the day, the month, the year, the hours of one day (morning and afternoon), and none.
pairs = [(seconds(2025, 1, 5, 15, 7, 9), seconds(2025, 1, 20, 10, 0, 0)), (seconds(2025, 1, 5, 15, 7), seconds(2025, 3, 1)),
         (seconds(2024, 12, 30), seconds(2025, 1, 2)), (seconds(2025, 1, 5, 9, 0), seconds(2025, 1, 5, 11, 30)),
         (seconds(2025, 1, 5, 9, 0), seconds(2025, 1, 5, 21, 0)), (seconds(2025, 1, 5, 9, 0), seconds(2025, 1, 5, 9, 0)),
         (seconds(1900, 7, 14), seconds(1900, 8, 1))]
open("Verification/fieldset-pairs.txt", "w").write("\n".join(f"{int(a)} {int(b)}" for a, b in pairs) + "\n")
print(len(sets), "field sets,", len(instants), "instants,", len(pairs), "pairs")
