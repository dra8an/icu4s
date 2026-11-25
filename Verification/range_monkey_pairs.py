# Random pairs of numbers for the comparison of number ranges with ICU4C: pairs that are equal, equal after rounding,
# close, of either sign, reversed, at the edges of compact forms (999 and 1000, 1.2 million), large and small. One pair
# on each line, two numbers with a space. Seeded.
# Usage: python3 -I -B Verification/range_monkey_pairs.py <count> > Verification/range-monkey-pairs.txt
import os
import random, sys

def number(rng):
    r = rng.random()
    if r < 0.3: return round(rng.uniform(-10, 10), rng.randint(0, 4))
    if r < 0.6: return round(rng.uniform(0, 5000), rng.randint(0, 3))
    if r < 0.8: return rng.choice([999, 999.5, 1000, 1001, 999999, 1000000, 1200000, 1.5e9, 0.001, 0.0049, 0.005])
    return round(rng.uniform(-1e7, 1e7), rng.randint(0, 2))

def text(value):
    t = repr(float(value))
    return t[:-2] if t.endswith(".0") else t

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        a = number(rng)
        r = rng.random()
        if r < 0.15: b = a                                       # equal
        elif r < 0.35: b = a + rng.choice([0.0001, 0.004, 0.01, 0.4, 1])   # close: equal after rounding in some skeletons
        elif r < 0.45: b = -a                                     # the other sign
        else: b = number(rng)
        pair = text(a) + " " + text(b)
        if "e" not in pair and pair not in seen:
            seen.add(pair)
            print(pair)

main()
