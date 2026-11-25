"""Writes Tests/Golden/icu4x-plurals.tsv: ICU4X's plural fixtures (components/plurals/tests/fixtures: operands.json,
rules.json and categories.json), for Tests/PortedTests/ICU4XPluralTests.swift.
    python3 -I -B Verification/icu4x_plural_cases.py [<icu4x checkout>] > Tests/Golden/icu4x-plurals.tsv
Lines: "operands", the number in decimal notation (the "from_test" cases as from × 10^pow10, their digits kept), and ICU4X's
i, v, w, f, t ("" for c where the case has none); "rule", the rule, the operands as "i=1,f=2" or a number in decimal
notation, and ICU4X's result: "true", "false", or the name of its parse error.
"""
import json, os, sys

def decimal(value, power):
    """from × 10^pow10 with every digit of `from`: 2500 and -2 is "25.00"."""
    sign = "-" if value < 0 else ""
    digits = str(abs(value))
    if power >= 0: return sign + digits + "0" * power
    if len(digits) <= -power: digits = "0" * (-power - len(digits) + 1) + digits
    return sign + digits[:power] + "." + digits[power:]

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Projects/dra8an/icu4x")
    folder = os.path.join(root, "components/plurals/tests/fixtures")
    operands = json.load(open(os.path.join(folder, "operands.json"), encoding="utf-8"))
    for kind in ("string", "int", "floats"):
        for case in operands[kind]:
            out = case["output"]
            print("\t".join(["operands", str(case["input"])] + [str(x) for x in out]))
    for case in operands["from_test"]:
        e = case["expected"]
        print("\t".join(["operands", decimal(case["input"]["from"], case["input"]["pow10"])] + [str(e[k]) for k in "ivwft"] + [""]))
    for case in json.load(open(os.path.join(folder, "rules.json"), encoding="utf-8")):
        value = case["input"]
        value = ",".join("%s=%s" % kv for kv in value.items()) if isinstance(value, dict) else str(value)
        output = case["output"]
        print("\t".join(["rule", case["rule"], value, "true" if output is True else "false" if output is False else str(output)]))
    for case in json.load(open(os.path.join(folder, "categories.json"), encoding="utf-8")):
        print("\t".join(["categories", case["langid"], case["plural_type"].lower(), " ".join(case["categories"])]))

main()
