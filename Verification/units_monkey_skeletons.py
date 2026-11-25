# Random unit skeletons for the comparison of unit formatting with ICU4C: "unit/<identifier> unit-width-<width>", the
# identifier built from CLDR's simple units (the long units of en.xml, without their category) with SI and binary
# prefixes, powers (square, cubic, pow4 to pow9), products, "per" and mixed units ("-and-"). One on each line. Seeded.
# Usage: python3 -I -B Verification/units_monkey_skeletons.py <en.xml of CLDR> <count> > Verification/units-monkey-skeletons.txt
import os
import random, sys
import xml.etree.ElementTree as ET

PREFIXES = ["quecto", "ronto", "yocto", "zepto", "atto", "femto", "pico", "nano", "micro", "milli", "centi", "deci", "deka", "hecto",
            "kilo", "mega", "giga", "tera", "peta", "exa", "zetta", "yotta", "ronna", "quetta", "kibi", "mebi", "gibi", "tebi", "pebi",
            "exbi", "zebi", "yobi"]
POWERS = ["square-", "cubic-", "pow4-", "pow5-", "pow9-"]
WIDTHS = ["unit-width-narrow", "unit-width-short", "unit-width-full-name"]

def main():
    root = ET.parse(sys.argv[1]).getroot()
    count = int(sys.argv[2])
    units = sorted({u.get("type").split("-", 1)[1] for ul in root.iter("unitLength") if ul.get("type") == "long" for u in ul.findall("unit")})
    simple = [u for u in units if "-per-" not in u and not u.startswith(("square-", "cubic-"))]
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))

    def single():
        # A simple unit, at times with a prefix and a power.
        unit = rng.choice(simple)
        if rng.random() < 0.3: unit = rng.choice(PREFIXES) + unit
        if rng.random() < 0.25: unit = rng.choice(POWERS) + unit
        return unit

    def product():
        return "-".join(single() for _ in range(rng.choice([1, 1, 1, 2, 3])))

    seen = set()
    while len(seen) < count:
        r = rng.random()
        if r < 0.25:
            identifier = rng.choice(units)                                   # a unit as CLDR has it
        elif r < 0.5:
            identifier = product()
        elif r < 0.85:
            identifier = product() + "-per-" + product() if rng.random() < 0.8 else "per-" + product()
        else:
            identifier = "-and-".join(rng.choice(simple) for _ in range(rng.choice([2, 2, 3])))   # mixed
        skeleton = "unit/" + identifier + " " + rng.choice(WIDTHS)
        if skeleton not in seen:
            seen.add(skeleton)
            print(skeleton)

main()
