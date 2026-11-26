# Malformed and odd number skeletons for the comparison with ICU4C: 1 to 4 random tokens from a list of valid ones,
# ones with empty or bad options ("integer-width/", "scale/abc", "precision-increment/-5", "currency/EURO"), too many
# digits, settings given twice ("scale/0 %x100"), a usage without a unit, and stray characters. Both must reject the
# same ones and write the others alike. One on each line. Seeded.
# Usage: python3 -I -B Verification/number_malformed_skeletons.py <count> > Verification/number-malformed-skeletons.txt
import os, random, sys

TOKENS = ["precision-integer", ".00", ".#", "@@", "@#", ".0*", "@@@r", "@@@s", "precision-increment/", "precision-increment/0.0x", "precision-increment/-5",
          "scale/", "scale/abc", "scale/1e999", "scale/0", "measure-unit/", "unit/", "unit/-", "unit/meter-per-", "currency/", "currency/eu", "currency/EURO",
          "integer-width/", "integer-width/*", "integer-width/##", "integer-width/0#", "integer-width/+00", "numbering-system/", "numbering-system/xyz",
          "E", "E0", "EE+!0", "E+?00", "scientific/", "scientific/+e", "scientific/*ee", "compact-short", "compact-long", "percent", "%", "%x100",
          "sign-always", "+!", "()", "group-off", ",_", "decimal-always", "unit-width-hidden", "rounding-mode-", "K", "KK", "/", "//", " ", "  ",
          "precision-currency-standard/w", ".00/@@@x", ".00+", "@" * 38, "." + "0" * 1000, "integer-width/" + "0" * 1000,
          "usage/", "usage/road", "per-measure-unit/", "per-unit/", "permille", "base-unit", "latin", "rounding-mode-unnecessary", "", "ü", "😀"]

def main():
    count = int(sys.argv[1])
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261125)
    out = set()
    while len(out) < count:
        out.add(" ".join(rng.choice(TOKENS) for _ in range(rng.randint(1, 4))).strip())
    print("\n".join(sorted(out)))

main()
