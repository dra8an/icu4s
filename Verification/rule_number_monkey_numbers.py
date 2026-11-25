"""Writes random numbers for the monkey of the numbering systems written by rules (Scripts/verify-icu4c.sh numbers): small
and large integers (to 18 digits, beyond a system's range: its decimal fallback), negatives, decimals, round numbers.
Found on its first run (2026-11-25): the decimal fallback wrote a Double above 2^53 with its exact digits, ICU4C with the
shortest ones.

    python3 -I -B Verification/rule_number_monkey_numbers.py <count> > Verification/rule-number-monkey-numbers.txt
"""
import os
import random, sys

count = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
# Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
# the default).
r = random.Random(int(os.environ.get("MONKEY_SEED", "31")))
out = []
for _ in range(count):
    k = r.random()
    if k < 0.4: n = str(r.randrange(0, 10 ** r.randint(1, 6)))
    elif k < 0.6: n = str(r.randrange(0, 10 ** r.randint(7, 18)))
    elif k < 0.75: n = "-" + str(r.randrange(1, 10 ** r.randint(1, 9)))
    elif k < 0.9: n = "%d.%s" % (r.randrange(0, 10 ** r.randint(1, 5)), "".join(r.choice("0123456789") for _ in range(r.randint(1, 4))))
    else: n = str(r.choice([10, 100, 1000, 10000, 100000, 10 ** 8, 10 ** 12, 10 ** 16, 9999, 99999, 100001, 1001, 110, 1010, 20000, 200000000]))
    out.append(n)
print("\n".join(out))
