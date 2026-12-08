"""Random cases for the comparison of DecimalNumber with ICU4X's Decimal (overnight T28, decision 109): numbers with
up to 20 digits, a sign, zeros at both ends and a decimal point anywhere, each with 1 to 4 of the operations of ICU4X's
tests (Verification/icu4x_decimal_cases.py): rounding at a position with each mode and increment, multiplying by a
power of ten, padding, trimming, the max position, the sign display. The lines are the input of
`icu4x-oracle decimal` and `icu4s-verify decimal`.

    python3 -I -B Verification/icu4x_decimal_random.py [seed] [count] > cases.txt
"""
import random
import sys

MODES = ["Ceil", "Floor", "Expand", "Trunc", "HalfExpand", "HalfTrunc", "HalfEven", "HalfCeil", "HalfFloor"]
INCREMENTS = ["MultiplesOf1", "MultiplesOf2", "MultiplesOf5", "MultiplesOf25"]
SIGNS = ["Auto", "Never", "Always", "ExceptZero", "Negative"]


def number(rng):
    digits = "".join(rng.choice("0123456789") for _ in range(rng.randint(1, 20)))
    if rng.random() < 0.3:
        digits = "0" * rng.randint(1, 3) + digits
    if rng.random() < 0.3:
        digits += "0" * rng.randint(1, 3)
    if rng.random() < 0.6 and len(digits) > 1:
        point = rng.randint(1, len(digits) - 1)
        digits = digits[:point] + "." + digits[point:]
    if rng.random() < 0.1:
        digits = "0." + "0" * rng.randint(0, 4) + digits.replace(".", "")
    return ("-" if rng.random() < 0.4 else "") + digits


def operation(rng):
    position = rng.randint(-8, 8)
    kind = rng.randrange(11)
    if kind == 0:
        return "round_with_mode %d %s" % (position, rng.choice(MODES))
    if kind in (1, 2):
        return "round_with_mode_and_increment %d %s %s" % (position, rng.choice(MODES), rng.choice(INCREMENTS))
    if kind == 3:
        return "%s %d" % (rng.choice(["ceil", "floor", "expand", "trunc", "round"]), position)
    if kind == 4:
        return "multiply_pow10 %d" % rng.randint(-6, 6)
    if kind == 5:
        return "pad_start %d" % rng.randint(-2, 10)
    if kind == 6:
        return "pad_end %d" % rng.randint(-10, 2)
    if kind == 7:
        return "set_max_position %d" % rng.randint(-3, 10)
    if kind == 8:
        return rng.choice(["trim_start", "trim_end", "trim_end_if_integer"])
    return "sign_display %s" % rng.choice(SIGNS)


def main():
    rng = random.Random(int(sys.argv[1]) if len(sys.argv) > 1 else 20261207)
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 50000
    print("\n".join("%s\t%s" % (number(rng), "|".join(operation(rng) for _ in range(rng.randint(1, 4)))) for _ in range(count)))


if __name__ == "__main__":
    main()
