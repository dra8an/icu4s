"""The lists of valid and of invalid number skeletons of ICU4C's skeleton test
(icu4c/source/test/intltest/numbertest_skeletons.cpp), as lines: the test, the skeleton.

    python3 numbertest_skeleton_lists.py <numbertest_skeletons.cpp>
"""
import re
import sys

source = open(sys.argv[1], encoding="utf-8").read()
parts = re.split(r"^void NumberSkeletonTest::(\w+)\(", source, flags=re.M)
for name, body in zip(parts[1::2], parts[2::2]):
    if name not in ("validTokens", "invalidTokens"):
        continue
    array = re.search(r"cases\[\] = \{(.*?)\n\s*\};", body, re.S)
    for item in re.findall(r'u"((?:[^"\\]|\\.)*)"', re.sub(r"//[^\n]*", "", array.group(1))):
        text = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), item).replace('\\"', '"')
        print("%s\t%s" % (name, text))
