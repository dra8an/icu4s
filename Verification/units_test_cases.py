"""The cases of 4 tests of ICU4C's units test (icu4c/source/test/intltest/units_test.cpp), as lines:
    convertibility  source  target  CONVERTIBLE | RECIPROCAL | UNCONVERTIBLE
    constant        source  the number of "per-100" (0: none)
    identifier      source  the identifier in its one form
    converter       source  target  the number  the expected number

    python3 units_test_cases.py <units_test.cpp>
"""
import re
import sys

source = open(sys.argv[1], encoding="utf-8").read()


def cases(name):
    body = re.search(r"^void UnitsTest::%s\(\).*?^}" % name, source, re.S | re.M).group(0)
    table = re.search(r"testCases\[\]\s*\{(.*?)\n    \};", body, re.S).group(1)
    for item in re.findall(r"\{([^{}]*)\}", re.sub(r"//[^\n]*", "", table)):
        yield [part.strip().strip('"') for part in item.split(",") if part.strip()]


def number(text):
    """A number as the C++ file writes it: "1.0 / 16", "1e-9"."""
    text = text.replace("uprv_getInfinity()", "float('inf')")
    if not re.fullmatch(r"[0-9eE.+\-*/ ()]+|-?float\('inf'\)", text):
        sys.exit("a number that the script does not read: " + text)
    return repr(float(eval(text)))


for a, b, state in cases("testExtractConvertibility"):
    print("convertibility\t%s\t%s\t%s" % (a, b, state))
for a, constant in cases("testUnitsConstantsDenomenator"):
    print("constant\t%s\t%d" % (a, int(constant)))
for a, b in cases("testUnitsConstantsDenomenator_getIdentifier"):
    print("identifier\t%s\t%s" % (a, b))
for a, b, value, expected in cases("testConverter"):
    print("converter\t%s\t%s\t%s\t%s" % (a, b, number(value), number(expected)))
