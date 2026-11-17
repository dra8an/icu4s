"""The unit identifiers of ICU4C's MeasureFormat test (icu4c/source/test/intltest/measfmttest.cpp):
the cases of TestIdentifiers (an identifier and its one form) and of TestInvalidIdentifiers, as lines:
"valid", identifier, the one form; "invalid", identifier.

    python3 measfmttest_identifiers.py <measfmttest.cpp>
"""
import re
import sys

source = open(sys.argv[1], encoding="utf-8").read()


def body(name):
    return re.search(r"^void MeasureFormatTest::%s\(\).*?^}" % name, source, re.S | re.M).group(0)


def strings(text):
    return re.findall(r'"((?:[^"\\]|\\.)*)"', re.sub(r"//[^\n]*", "", text))


cases = re.search(r"cases\[\] = \{(.*?)\n    \};", body("TestIdentifiers"), re.S).group(1)
for pair in re.findall(r"\{\s*(\"[^}]*)\}", cases):
    identifier, normal = strings(pair)
    print("valid\t%s\t%s" % (identifier, normal))
inputs = re.search(r"inputs\[\] = \{(.*?)\n    \};", body("TestInvalidIdentifiers"), re.S).group(1)
for identifier in strings(inputs):
    print("invalid\t%s" % identifier)
