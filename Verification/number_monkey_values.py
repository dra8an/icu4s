# Random numbers for the comparison of number formatting with ICU4C: decimal texts with 1 to 30 digits, an exponent from
# -30 to 30 and either sign, values that end in 5 (halfway for rounding) and ones near powers of ten; and a fixed list
# of skeletons that round, scale, abbreviate and write them in many ways. Seeded.
# Usage: python3 -I -B Verification/number_monkey_values.py <count> <numbers file> <skeletons file>
import os
import random, sys

SKELETONS = [
    "", "compact-short", "compact-long", "scientific", "engineering", "scientific/+ee/sign-always", "E0", "EE0",
    "precision-integer", ".00", ".0#", ".##", "@@@", "@@#", "@@@@@@@@", "@@*", ".00/@@@r", ".##/@@@s", ".00*",
    "precision-increment/0.05", "precision-increment/5", "precision-increment/0.0025", "precision-increment/50",
    "rounding-mode-half-even .0", "rounding-mode-half-up .0", "rounding-mode-half-down .0", "rounding-mode-ceiling .0",
    "rounding-mode-floor .0", "rounding-mode-up .0", "rounding-mode-down .0", "rounding-mode-half-odd .0",
    "rounding-mode-half-ceiling .0", "rounding-mode-half-floor .0", "rounding-mode-unnecessary",
    "currency/USD", "currency/JPY", "currency/EUR unit-width-full-name", "currency/CHF precision-currency-cash",
    "percent", "percent scale/100", "permille", "scale/0.001", "scale/1000 .0", "integer-width/00", "integer-width/*000",
    "integer-width-trunc", "integer-width/##0", "group-off", "group-min2", "group-on-aligned", "group-thousands",
    "sign-always", "sign-except-zero", "sign-accounting currency/USD", "sign-accounting-always currency/EUR",
    "sign-negative", "decimal-always", "compact-short currency/USD", "compact-long .00", "unit/kilometer unit-width-full-name",
    "measure-unit/length-meter compact-short", "numbering-system/arab", "latin compact-long", "precision-integer/@##",
]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    values = set()
    while len(values) < count:
        r = rng.random()
        digits = "".join(rng.choice("0123456789") for _ in range(rng.randint(1, 30))).lstrip("0") or "0"
        if r < 0.15: digits = digits[:-1] + "5" if len(digits) > 1 else "5"       # halfway
        elif r < 0.25: digits = "9" * rng.randint(1, 8)                           # near a power of ten
        elif r < 0.3: digits = "1" + "0" * rng.randint(0, 8)
        exponent = rng.randint(-30, 30)
        # The text as plain decimal digits with a point (both tools read it as a decimal number).
        if exponent >= 0: text = digits + "0" * exponent
        else:
            point = len(digits) + exponent
            text = ("0." + "0" * -point + digits) if point <= 0 else digits[:point] + "." + digits[point:]
        if "." in text: text = text.rstrip("0").rstrip(".")
        text = text.lstrip("0") or "0"
        if text.startswith("."): text = "0" + text
        if rng.random() < 0.4: text = "-" + text
        values.add(text)
    open(sys.argv[2], "w").write("\n".join(sorted(values, key=lambda t: (len(t), t))) + "\n")
    open(sys.argv[3], "w").write("\n".join(SKELETONS) + "\n")

main()
