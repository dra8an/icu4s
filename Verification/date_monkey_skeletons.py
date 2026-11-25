# Random skeletons for the comparison of the pattern generator's best pattern with ICU4C: 1 to 5 fields, each a letter
# of a skeleton (eras, years, quarters, months, weeks, days, day periods, hours with j, J and C, minutes, seconds,
# fractions, zones) at a random width, in a random order (the generator orders them). One on each line. Seeded.
# Usage: python3 -I -B Verification/date_monkey_skeletons.py <count> > Verification/date-monkey-skeletons.txt
import os
import random, sys

FIELDS = {"G": 5, "y": 4, "Y": 4, "u": 4, "U": 5, "r": 3, "Q": 5, "q": 5, "M": 5, "L": 5, "w": 2, "W": 1, "d": 2, "D": 3, "F": 1,
          "g": 2, "E": 6, "e": 6, "c": 6, "a": 5, "b": 5, "B": 5, "h": 2, "H": 2, "K": 2, "k": 2, "j": 6, "J": 2, "C": 6,
          "m": 2, "s": 2, "S": 4, "A": 2, "z": 4, "Z": 5, "O": 4, "v": 4, "V": 4, "X": 5, "x": 5}
# The common fields come more often, so that most skeletons are near the ones apps use.
COMMON = "yMdEjhHmsaGQ"

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: --seed N (the committed lists use the default).
    seed = int(sys.argv[sys.argv.index("--seed") + 1]) if "--seed" in sys.argv else int(os.environ.get("MONKEY_SEED", "20261125"))
    rng = random.Random(seed)
    letters = sorted(FIELDS)
    seen = set()
    while len(seen) < count:
        chosen = []
        for _ in range(rng.randint(1, 5)):
            letter = rng.choice(COMMON) if rng.random() < 0.6 else rng.choice(letters)
            if letter not in chosen: chosen.append(letter)
        skeleton = "".join(letter * rng.randint(1, FIELDS[letter]) for letter in chosen)
        if skeleton not in seen:
            seen.add(skeleton)
            print(skeleton)

main()
