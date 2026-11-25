# Random number skeletons for the comparison of number formatting with ICU4C: each skeleton takes at most one token of
# each group (notation, unit, unit width, precision, rounding mode, integer width, scale, grouping, sign display,
# decimal separator, numbering system), in random order. Seeded.
# Usage: python3 -I -B Verification/number_monkey_skeletons.py <count> > Verification/number-monkey-skeletons.txt
import os
import random, sys

GROUPS = [
    ["compact-short", "compact-long", "scientific", "scientific/sign-always", "scientific/*ee", "engineering", "engineering/+eee", "notation-simple"],
    ["percent", "permille", "currency/EUR", "currency/JPY", "currency/USD", "measure-unit/length-meter", "unit/kilometer", "unit/meter-per-second", "unit/celsius", "unit/kilogram"],
    ["unit-width-narrow", "unit-width-short", "unit-width-full-name", "unit-width-iso-code", "unit-width-hidden"],
    ["precision-integer", ".00", ".0#", ".##", "@@", "@@@#", "@#", ".00/@@@", ".#/@@@+", "precision-increment/0.05", "precision-increment/5", "precision-increment/0.50",
     "precision-currency-standard", "precision-currency-cash", "precision-unlimited", ".00*", "@@*", ".0/w"],
    ["rounding-mode-half-up", "rounding-mode-unnecessary", "rounding-mode-down", "rounding-mode-up", "rounding-mode-ceiling", "rounding-mode-floor", "rounding-mode-half-even", "rounding-mode-half-down", "rounding-mode-half-odd", "rounding-mode-half-ceiling", "rounding-mode-half-floor"],
    ["integer-width/00", "integer-width/*000", "integer-width/##0", "integer-width-trunc", "integer-width/+0"],
    ["scale/100", "scale/0.5", "scale/1E3", "scale/-1"],
    ["group-off", "group-min2", "group-auto", "group-on-aligned", "group-thousands"],
    ["sign-always", "sign-never", "sign-accounting", "sign-accounting-always", "sign-except-zero", "sign-negative", "sign-accounting-negative", "sign-accounting-except-zero", "sign-auto"],
    ["decimal-always", "decimal-auto"],
    ["numbering-system/arab", "numbering-system/deva", "latin"],
]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: --seed N (the committed lists use the default).
    seed = int(sys.argv[sys.argv.index("--seed") + 1]) if "--seed" in sys.argv else int(os.environ.get("MONKEY_SEED", "20261125"))
    rng = random.Random(seed)
    seen = set()
    while len(seen) < count:
        tokens = [rng.choice(g) for g in GROUPS if rng.random() < 0.3]
        rng.shuffle(tokens)
        skeleton = " ".join(tokens)
        if skeleton and skeleton not in seen:
            seen.add(skeleton)
            print(skeleton)

main()
