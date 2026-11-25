# Random points in time for the comparison of time zone names with ICU4C: seconds from 1970, from the year 1880 to
# 2040, most of them after 1970 (where most zones change their rules), on one line. Seeded.
# Usage: python3 -I -B Verification/zone_monkey_instants.py <count>
import random, sys

def main():
    count = int(sys.argv[1])
    rng = random.Random(20261125)
    values = [rng.randint(-2840140800, 0) if rng.random() < 0.3 else rng.randint(0, 2208988800) for _ in range(count)]
    print(" ".join(str(v) for v in values))

main()
