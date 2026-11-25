# Random numbers for the comparison of relative time (RelativeDateTimeFormatter) with ICU4C: small whole numbers, large
# ones, decimals with 1 to 4 fraction digits, either sign, and some fixed edge cases (-0, 1.0, exponents). One on each
# line, written as they are. Seeded.
# Usage: python3 -I -B Verification/relative_time_monkey_numbers.py <count> > Verification/relative-time-monkey-numbers.txt
import os
import random, sys

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    out = set()
    while len(out) < count:
        r = rng.random()
        if r < 0.3: t = str(rng.randint(-3, 3))
        elif r < 0.6: t = str(rng.randint(-100000, 100000))
        elif r < 0.85: t = "%.*f" % (rng.randint(1, 4), rng.uniform(-50, 50))
        else: t = rng.choice(["-0", "0.0", "1.0", "-1.0", "2.50", "1000000", "-1e3", "1.5e2", "0.001", "123456789.125"])
        out.add(t)
    print("\n".join(sorted(out, key=lambda x: (len(x), x))))

main()
