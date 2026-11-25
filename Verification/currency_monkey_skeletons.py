# Skeletons for the comparison of currency formatting with ICU4C: every currency code that CLDR's en.xml names, and
# some codes that no locale names (XXX, XTS, ABC, ZZZ), each with a random unit width and at times cash rounding, a
# compact notation or accounting signs. One on each line. Seeded.
# Usage: python3 -I -B Verification/currency_monkey_skeletons.py <en.xml of CLDR> > Verification/currency-monkey-skeletons.txt
import os
import random, sys
import xml.etree.ElementTree as ET

WIDTHS = ["", "unit-width-narrow", "unit-width-short", "unit-width-full-name", "unit-width-iso-code", "unit-width-formal",
          "unit-width-variant", "unit-width-hidden"]
EXTRAS = ["", "", "", "precision-currency-cash", "compact-short", "sign-accounting", "precision-integer", ".000"]

def main():
    root = ET.parse(sys.argv[1]).getroot()
    codes = sorted({c.get("type") for c in root.iter("currency")}) + ["XXX", "XTS", "ABC", "ZZZ"]
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    for code in codes:
        for width in rng.sample(WIDTHS, 3):
            print(" ".join(t for t in ["currency/" + code, width, rng.choice(EXTRAS)] if t))

main()
