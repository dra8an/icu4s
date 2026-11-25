# Random date patterns for the comparison of date formatting with ICU4C: each line a calendar and a pattern (tab
# between), the pattern 1 to 6 fields of random letters and widths (every field of UTS #35: eras, years of each kind,
# quarters, months, weeks, days, day periods, hours, minutes, seconds, fractions, milliseconds in day; not the zones, which the comparison of zones covers: icu4s-verify pattern has no zone) with
# literals and quoted text between them; and a line of the instants (seconds since 1970, from the years 1000 to 3000).
# Seeded.
# Usage: python3 -I -B Verification/date_monkey_patterns.py <count> > Verification/date-monkey-patterns.txt
import os
import random, sys

FIELDS = {"G": 5, "y": 4, "Y": 4, "u": 4, "U": 5, "r": 3, "Q": 5, "q": 5, "M": 5, "L": 5, "w": 2, "W": 1, "d": 2, "D": 3, "F": 1,
          "g": 7, "E": 6, "e": 6, "c": 6, "a": 5, "b": 5, "B": 5, "h": 2, "H": 2, "K": 2, "k": 2, "m": 2, "s": 2, "S": 6, "A": 8}
LITERALS = [" ", " ", ", ", "-", "/", ".", ":", " 'at' ", "''", " '' ", "'o''clock'", "", " (", ") "]
CALENDARS = ["gregorian", "gregorian", "gregorian", "japanese", "buddhist", "roc", "hebrew", "chinese", "dangi", "islamic", "islamic-civil",
             "islamic-umalqura", "persian", "indian", "coptic", "ethiopic"]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: --seed N (the committed lists use the default).
    seed = int(sys.argv[sys.argv.index("--seed") + 1]) if "--seed" in sys.argv else int(os.environ.get("MONKEY_SEED", "20261125"))
    rng = random.Random(seed)
    print("# Verification/date_monkey_patterns.py %d" % count)
    print("instants\t" + " ".join(str(rng.randint(-30610224000, 32503680000)) for _ in range(8)) + " 0 1700000000 -1 951782400")
    for _ in range(count):
        parts = []
        for k in range(rng.randint(1, 6)):
            if k: parts.append(rng.choice(LITERALS))
            letter = rng.choice(sorted(FIELDS))
            parts.append(letter * rng.randint(1, FIELDS[letter] + 2))   # also wider than the widest form
        if rng.random() < 0.05: parts.append(rng.choice(["J", "j", "C", "l", "P", "R"]))   # letters that are not fields, or not in patterns
        print(rng.choice(CALENDARS) + "\t" + "".join(parts))

main()
