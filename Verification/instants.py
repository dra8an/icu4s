#!/usr/bin/env python3
"""Prints the points in time of the comparison of date formatting: seconds from 1 January 1970 UTC.

    instants.py            16 points, from 44 BC to the year 10000
    instants.py --weeks    232 points at the starts and ends of years, for the week fields
"""


def days(year, month, day):
    """The days from 1 January 1970 of a date of the Gregorian calendar, for any year."""
    year -= month <= 2
    era = year // 400
    year_of_era = year - era * 400
    day_of_year = (153 * (month + (-3 if month > 2 else 9)) + 2) // 5 + day - 1
    return era * 146097 + year_of_era * 365 + year_of_era // 4 - year_of_era // 100 + day_of_year - 719468


def at(year, month, day, hour=0, minute=0, second=0):
    return days(year, month, day) * 86400 + hour * 3600 + minute * 60 + second


POINTS = [
    at(2024, 1, 5, 9, 7, 3),           # single digits, a morning
    at(2024, 2, 29),                   # a leap day, midnight
    at(2024, 7, 14, 12),               # a Sunday, noon
    at(2024, 12, 31, 23, 59, 59),      # the last second of a year
    at(1999, 9, 9, 13, 5, 9),
    at(2000, 3, 1, 1, 1, 1),
    0,
    at(2038, 11, 23, 18, 30, 45),
    at(1900, 6, 15, 6),
    at(1582, 10, 15) - 1,              # the last second of the Julian calendar
    at(1582, 10, 15),
    at(1066, 10, 20, 15, 45),          # 14 October 1066 in the Julian calendar
    at(-43, 3, 13, 11),                # 15 March 44 BC
    at(10000, 1, 1, 20, 20, 20),       # a year with 5 digits
    at(2021, 10, 6, 0, 30),            # after midnight
    at(2022, 4, 12, 12, 30),           # after noon
]

def week_points():
    """The first and last 8 days of 12 years, and a day in each month of 2 years: where the week of the year is hard."""
    points = []
    for year in (1582, 1583, 1999, 2000, 2004, 2015, 2020, 2021, 2024, 2025, 2026, 2032):
        for day in range(1, 9):
            points.append(at(year, 1, day, 12))
            points.append(at(year, 12, 24 + day - 1, 12))
    for year in (2023, 2024):
        for month in range(1, 13):
            points.append(at(year, month, 1 + month, 7))
    return points


if __name__ == "__main__":
    import sys
    print(" ".join(str(point) for point in (week_points() if "--weeks" in sys.argv else POINTS)))
