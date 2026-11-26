"""Writes random number patterns (ICU4C's DecimalFormat syntax), one on each line, for the number pattern monkey of
Scripts/verify-icu4c.sh numbers: NumberOptionsFormatter(pattern:) against ICU4C's DecimalFormat. The pieces: literal and
quoted affixes, grouping (primary and secondary), integer and fraction digits, significant digits (@ and #), exponents
(E0, E+00, with ##0 for engineering), a rounding increment (0.05, 5, 0.25), padding (*x at the four places), percent and
per mille, a negative subpattern; a part of the patterns is corrupted on purpose. No currency signs: the plain number
formatter has no currency data.

    python3 -I -B Verification/number_pattern_monkey.py <count> > Verification/number-pattern-monkey.txt
"""
import os
import random
import sys

count = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
# Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed list uses the
# default).
rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))

AFFIXES = ["", "", "", "x", "'#'", "abc ", " ", "'''", "-", "+", "(", ")", "'%'", "'0'", "€ ", " m", " ", "'a b'"]


def body():
    k = rng.random()
    if k < 0.15:
        # Significant digits.
        return "#" * rng.randint(0, 2) + "@" * rng.randint(1, 4) + "#" * rng.randint(0, 3)
    integer = "#" * rng.randint(0, 4) + "0" * rng.randint(0, 3)
    if not integer:
        integer = "#"
    if rng.random() < 0.4 and len(integer) > 1:
        # Grouping: a comma, sometimes two (a secondary size).
        at = rng.randint(1, len(integer) - 1)
        integer = integer[:at] + "," + integer[at:]
        if rng.random() < 0.3:
            integer = "#" * rng.randint(1, 3) + "," + integer
    fraction = ""
    if rng.random() < 0.6:
        fraction = "." + "0" * rng.randint(0, 3) + "#" * rng.randint(0, 3)
    text = integer + fraction
    if rng.random() < 0.15:
        # A rounding increment in the digits.
        text = rng.choice(["0.05", "#,##0.25", "5", "#0.5", "0.10", "#,#50", "1.2"])
    if rng.random() < 0.2:
        text = rng.choice(["0", "##0", "#", "0.0##", "00.#"]) + "E" + rng.choice(["", "+"]) + "0" * rng.randint(1, 3)
    return text


def subpattern():
    prefix, suffix = rng.choice(AFFIXES), rng.choice(AFFIXES)
    if rng.random() < 0.15:
        (prefix if rng.random() < 0.5 else suffix)
        sign = rng.choice(["%", "‰", "‰"])
        if rng.random() < 0.5:
            prefix += sign
        else:
            suffix = sign + suffix
    text = prefix + body() + suffix
    if rng.random() < 0.12:
        pad = "*" + rng.choice(["x", " ", "0", "'", "_"])
        place = rng.randint(0, 3)
        if place == 0:
            text = pad + text
        elif place == 1:
            text = prefix + pad + body() + suffix
        elif place == 2:
            text = prefix + body() + pad + suffix
        else:
            text = text + pad
    return text


def pattern():
    text = subpattern()
    if rng.random() < 0.2:
        text += ";" + (rng.choice(["(", "-", "minus ", "'-'"]) + body() + rng.choice([")", "", " neg"]))
    if rng.random() < 0.1:
        at = rng.randrange(len(text))
        k = rng.random()
        text = text[:at] + text[at + 1:] if k < 0.33 else text[:at] + text[at] + text[at:] if k < 0.66 else text[:at] + rng.choice("#0.,;'*E@%") + text[at + 1:]
    return text


print("\n".join(pattern() for _ in range(count)))
