# Random skeletons with a usage for the comparison of unit conversion with ICU4C: an input unit of a category of CLDR's
# unit preferences (units.xml: the units whose base unit is that of the category), a usage of that category (at times
# one of another category, which falls back to "default"), and at times a width, a precision, a sign or a notation.
# Writes the skeletons and the numbers (whole, decimal, negative, small, large, near the limits of the preferences).
# Seeded.
# Usage: python3 -I -B Verification/usage_monkey_skeletons.py <units.xml> <count> <skeletons out> <numbers out>
import os
import random, sys
import xml.etree.ElementTree as ET

EXTRAS = ["", "", "unit-width-full-name", "unit-width-narrow", "precision-integer", ".00", "@@@", "precision-unlimited", "sign-always",
          ".0#", "rounding-mode-floor"]
# Not "compact-short": the library has no compact notation with a usage (QUESTIONS.md, findings for later, 2026-11-25).

def main():
    root = ET.parse(sys.argv[1]).getroot()
    count = int(sys.argv[2])
    usages = {}
    for prefs in root.iter("unitPreferences"):
        usages.setdefault(prefs.get("category"), set()).add(prefs.get("usage"))
    quantity_of_base = {q.get("baseUnit"): q.get("quantity") for q in root.iter("unitQuantity")}
    units = {}
    for c in root.iter("convertUnit"):
        quantity = quantity_of_base.get(c.get("baseUnit"))
        if quantity: units.setdefault(quantity, []).append(c.get("source"))
    # The categories of the preferences that are quantities with units ("year-duration" takes the units of duration).
    categories = sorted(c for c in usages if c in units or c == "year-duration")
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        category = rng.choice(categories)
        unit = rng.choice(units["duration" if category == "year-duration" else category])
        usage = rng.choice(sorted(usages[category])) if rng.random() < 0.85 else rng.choice(sorted(usages[rng.choice(categories)]))
        skeleton = " ".join(t for t in ["unit/" + unit, "usage/" + usage, rng.choice(EXTRAS)] if t)
        seen.add(skeleton)
    open(sys.argv[3], "w").write("\n".join(sorted(seen)) + "\n")
    numbers = ["0", "1", "-1", "0.5", "1.5", "2", "12.345", "99.9", "100", "999.99", "1000", "123456.789", "0.001", "-40", "5280", "1e6"]
    open(sys.argv[4], "w").write("\n".join(numbers) + "\n")

main()
