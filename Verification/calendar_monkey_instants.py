"""Writes random points in time from 1600 to 2400 (seconds since 1970, one line), for the calendar monkey of
Scripts/verify-icu4c.sh dates: every date field of the 18 calendars at these points, against ICU4C. Found on its first
run (2026-11-25): Hebrew years that began a day late, and ICU4C's related year of the Amete Alem calendar.

    python3 -I -B Verification/calendar_monkey_instants.py <count> > Verification/calendar-monkey-instants.txt
"""
import random, sys

count = int(sys.argv[1]) if len(sys.argv) > 1 else 3000
r = random.Random(20261125)
low, high = -11676096000, 13574563200          # 1600-01-01 and 2400-03-01
print(" ".join(str(r.randrange(low, high)) for _ in range(count)))
