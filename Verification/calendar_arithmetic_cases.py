"""The cases of the comparison of calendar arithmetic with ICU4C (overnight T27; PROGRESS D3): for each calendar that
both have, seeded random days of 1950-2050 (Julian day numbers) with durations to add, and pairs of days for the
difference. A duration has one sign (Temporal's rule); a third of them have one field only (ICU4C's add of one field),
the rest years, months, weeks and days together. The lines are the input of Verification/oracle/icu_calendar_arithmetic.cpp
and of `icu4s-verify calendar-arithmetic`.

    python3 -I -B Verification/calendar_arithmetic_cases.py [seed] > cases.txt
"""
import random
import sys

CALENDARS = ["gregorian", "buddhist", "japanese", "roc", "iso8601", "persian", "islamic-civil", "islamic-tbla",
             "islamic-umalqura", "hebrew", "chinese", "dangi", "coptic", "ethiopic", "ethiopic-amete-alem", "indian"]
FIRST, LAST = 2433283, 2470172   # 1950-01-01, 2050-12-31


def main():
    rng = random.Random(int(sys.argv[1]) if len(sys.argv) > 1 else 20261207)
    out = []
    for calendar in CALENDARS:
        for _ in range(1500):
            day = rng.randint(FIRST, LAST)
            sign = rng.choice([1, -1])
            if rng.random() < 1 / 3:
                field = rng.randrange(4)
                amount = [rng.randint(1, 5), rng.randint(1, 30), rng.randint(1, 10), rng.randint(1, 400)][field]
                duration = [0, 0, 0, 0]
                duration[field] = amount
            else:
                duration = [rng.randint(0, 3), rng.randint(0, 15), rng.randint(0, 4), rng.randint(0, 40)]
            out.append("A\t%s\t%d\t%s" % (calendar, day, "\t".join(str(sign * n) for n in duration)))
        for _ in range(1000):
            day = rng.randint(FIRST, LAST)
            other = day + rng.choice([1, -1]) * rng.randint(0, 4000)
            out.append("U\t%s\t%d\t%d" % (calendar, day, other))
    print("\n".join(out))


if __name__ == "__main__":
    main()
