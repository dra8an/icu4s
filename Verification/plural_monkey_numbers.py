# Random numbers for the comparison of plural rules with ICU4C: decimal texts with 1 to 18 digits before the point and 0
# to 7 after it (zeros at the end kept: "1.50" has 2 fraction digits, which the rules see), small numbers more often,
# since the rules look at the last digits and at small values. One on each line. Seeded.
# Usage: python3 -I -B Verification/plural_monkey_numbers.py <count> > Verification/plural-monkey-numbers.txt
import os
import random, sys

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        r = rng.random()
        if r < 0.4: whole = str(rng.randint(0, 200))
        elif r < 0.7: whole = str(rng.randint(0, 10 ** rng.randint(3, 7)))
        else: whole = str(rng.randint(0, 10 ** 18))
        fraction = ""
        if rng.random() < 0.6:
            fraction = "".join(rng.choice("0123456789" if rng.random() < 0.7 else "0015") for _ in range(rng.randint(1, 7)))
        text = whole + ("." + fraction if fraction else "")
        if text not in seen:
            seen.add(text)
            print(text)

main()
