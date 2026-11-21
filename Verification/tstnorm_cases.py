"""Takes the tables canonTests, compatTests and hangulCanon out of ICU4C's test/intltest/tstnorm.cpp, for
NormalizationBasicTests (Tests/Golden/tstnorm-cases.tsv).

    python3 -I -B Verification/tstnorm_cases.py <icu4c/source> > Tests/Golden/tstnorm-cases.tsv

Each line: the table, the row, the source, its decomposition (NFD or NFKD), its composition (NFC or NFKC), as code points
in hexadecimal separated by spaces.
"""
import os
import re
import sys

text = open(os.path.join(sys.argv[1], "test", "intltest", "tstnorm.cpp"), encoding="utf-8").read()
rows = {}
for table, row, column, value in re.findall(r'(canonTests|compatTests|hangulCanon)\[(\d+)\]\[(\d)\]\s*=\s*str\("((?:[^"\\]|\\.)*)"\)', text):
    value = re.sub(r"\\\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), value)
    value = re.sub(r"\\\\U([0-9a-fA-F]{8})", lambda m: chr(int(m.group(1), 16)), value)
    rows.setdefault((table, int(row)), {})[int(column)] = value
for (table, row), columns in sorted(rows.items()):
    print("\t".join([table, str(row)] + [" ".join("%X" % ord(c) for c in columns[i]) for i in range(3)]))
