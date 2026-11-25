"""Writes Tests/Golden/icu4x-relativetime.tsv: the cases of ICU4X's relative time tests
(components/experimental/tests/relativetime/tests.rs, the generate_test! macros), for
Tests/PortedTests/ICU4XRelativeTimeTests.swift. A line: locale, width, unit, numeric, number, text.

    python3 -I -B Verification/icu4x_relativetime_cases.py [<icu4x folder>] > Tests/Golden/icu4x-relativetime.tsv
"""
import os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Projects/dra8an/icu4x")
src = open(os.path.join(root, "components/experimental/tests/relativetime/tests.rs"), encoding="utf-8").read()
pattern = r"generate_test!\(\s*(\w+),\s*try_new_(long|short|narrow)_(\w+),\s*Numeric::(\w+),\s*\[(.*?)\],\s*\[(.*?)\]\s*\);"
for m in re.finditer(pattern, src, re.S):
    name, width, unit, numeric, en, ar = m.groups()
    for locale, block in (("en", en), ("ar-EG", ar)):
        for n, text in re.findall(r'\((-?\d+),\s*"((?:[^"\\]|\\.)*)"\)', block):
            print("\t".join([locale, width, unit, numeric.lower(), n, text]))
