"""Writes Verification/formatter-cases.txt: the cases of the small number formatters of decision 109 (DecimalFormatter,
PercentFormatter, ScientificFormatter, CompactDecimalFormatter, CurrencyFormatter, UnitsFormatter), each with the number
skeleton of ICU4C's NumberFormatter that writes the same text.

    python3 -I -B Verification/formatter_cases.py > Verification/formatter-cases.txt

Each line: the formatter ("decimal group-off", "currency EUR long"), the skeleton for ICU4C, the number as DecimalNumber
reads it. icu4s-verify reads the first and the third column, the oracle (icu_formatters.cpp) the second and the third.
A skeleton that starts with "~ " is formatted by ICU4C as a range of the number to itself with the approximately sign.
A range ("range decimal auto", the number "1..5") has a skeleton for each end ("first | second").

The skeleton says what the claim is: a DecimalNumber is written as it is. Its digits after the decimal point are an
exact count (".00"), its digits before it a minimum ("integer-width/*000"), a plus sign is "sign-always". Scientific
notation has exactly the significant digits that the number shows ("@@@"). Compact notation rounds as ICU4C does by
default, so its skeleton has no precision.
"""

NUMBERS = ["0", "-0", "+0", "5", "+5", "-5", "1", "0.5", "1.50", "-1.50", "0042", "0042.10", "1234", "12345",
           "1234567.891", "-1234.5000", "0.00120", "1500", "999.995", "1e-7", "1.5e3", "123456789012345678901234.5"]
# A Double that is not a number or infinite (2026-11-24, the Double overloads of the formatters): icu4s-verify gives it
# to format(_: Double), and ICU4C gets the formatter's settings without digits.
NONFINITE = ["NaN", "Infinity", "-Infinity"]
NUMBERS += NONFINITE


def shape(number):
    """The digits that the number shows before and after the decimal point, as DecimalNumber reads it."""
    text = number.lstrip("+-")
    exponent = 0
    if "e" in text:
        text, e = text.split("e")
        exponent = int(e)
    whole, _, fraction = text.partition(".")
    return max(1, len(whole) + exponent), max(0, len(fraction) - exponent)


def significant(number):
    """The significant digits that the number shows (DecimalNumber.significantDigitsShown)."""
    from decimal import Decimal
    if number in NONFINITE:
        return 0
    text = number.lstrip("+-")
    value = Decimal(text)
    if value == 0:
        return 1
    top = value.adjusted()
    digits = value.as_tuple().digits
    exponent = value.as_tuple().exponent
    # The lowest digit that is not 0.
    lowest_nonzero = exponent + next(i for i, d in enumerate(reversed(digits)) if d != 0)
    lowest_shown = -shape(number)[1]
    lowest = min(lowest_nonzero, lowest_shown) if lowest_shown < 0 else lowest_nonzero
    return top - lowest + 1


def exact(number):
    """The skeleton that writes the number with the digits that it shows."""
    if number in NONFINITE:
        return []
    integer, fraction = shape(number)
    parts = ["." + "0" * fraction if fraction else "precision-integer"]
    if integer > 1:
        parts.append("integer-width/*" + "0" * integer)
    if number.startswith("+"):
        parts.append("sign-always")
    return parts


FORMATTERS = []
for grouping, skeleton in [("auto", None), ("off", "group-off"), ("min2", "group-min2"), ("onAligned", "group-on-aligned"), ("thousands", "group-thousands")]:
    FORMATTERS.append((f"decimal {grouping}", lambda n, s=skeleton: exact(n) + ([s] if s else [])))
FORMATTERS += [
    ("percent standard", lambda n: ["percent"] + exact(n)),
    ("percent explicitSign", lambda n: ["percent"] + [p for p in exact(n) if p != "sign-always"] + (["sign-always"] if not n.startswith("-") else [])),
    ("percent approximate", lambda n: ["~", "percent"] + exact(n)),
    ("scientific", lambda n: ["scientific", "@" * significant(n)] + (["sign-always"] if n.startswith("+") else [])),
    ("engineering", lambda n: ["engineering", "@" * significant(n)] + (["sign-always"] if n.startswith("+") else [])),
    ("compact short", lambda n: ["compact-short"] + (["sign-always"] if n.startswith("+") else [])),
    ("compact long", lambda n: ["compact-long"] + (["sign-always"] if n.startswith("+") else [])),
]
for currency in ["EUR", "USD", "JPY", "CHF"]:
    for width, skeleton in [("short", None), ("narrow", "unit-width-narrow"), ("long", "unit-width-full-name")]:
        # ICU4C's own precision of the currency (its digits from CLDR, half to even), not the digits that the number
        # shows: CurrencyFormatter rounds as ICU4C's NumberFormatter and ICU4X's CurrencyFormatter do (2026-11-24: with
        # the number's own digits here, ICU4C was told to write "€5" and the comparison could not find that
        # CurrencyFormatter did not round). Only the integer width and the sign of `exact` stay.
        FORMATTERS.append((f"currency {currency} {width}", lambda n, c=currency, s=skeleton: [f"currency/{c}"] + ([s] if s else [])
                           + [p for p in exact(n) if not p.startswith(".") and p != "precision-integer"]))
for unit, category in [("meter", "length"), ("kilogram", "mass"), ("hour", "duration"), ("kilometer-per-hour", "speed"), ("percent", "concentr")]:
    for width, skeleton in [("short", None), ("narrow", "unit-width-narrow"), ("long", "unit-width-full-name")]:
        FORMATTERS.append((f"units {unit} {width}", lambda n, u=unit, c=category, s=skeleton:
                           [f"measure-unit/{c}-{u}" if "-per-" not in u else f"unit/{u}"] + ([s] if s else []) + exact(n)))

for name, make in FORMATTERS:
    for number in NUMBERS:
        parts = make(number)
        skeleton = ("~ " if parts[:1] == ["~"] else "") + " ".join(p for p in parts if p not in ("~", ""))
        print(f"{name}\t{skeleton}\t{number}")

# Ranges ("range decimal auto"): the 2 numbers as "a..b", and the skeleton of each end ("first | second"). ICU4C formats
# them with NumberRangeFormatter (collapse auto, identity fallback approximately), a formatter for each end.
PAIRS = [("1", "5"), ("1.50", "2"), ("5", "5"), ("5", "5.0"), ("0042", "7"), ("-5", "5"), ("1234", "12345"), ("-0", "0"), ("1500", "2500000"),
         ("1", "NaN"), ("-Infinity", "Infinity"), ("Infinity", "Infinity")]   # the last 3 through formatRange(_: Double, _: Double)
RANGED = ["decimal auto", "decimal off", "percent standard", "compact short", "compact long", "currency EUR short", "currency USD long", "currency JPY narrow"]
for name, make in FORMATTERS:
    if name not in RANGED:
        continue
    for a, b in PAIRS:
        first, second = make(a), make(b)
        if name.startswith("percent"):
            first, second = [p for p in first if p != "~"], [p for p in second if p != "~"]
        print(f"range {name}\t{' '.join(first)} | {' '.join(second)}\t{a}..{b}")
