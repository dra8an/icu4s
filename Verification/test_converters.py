"""Writes ICU4C's test converters (test/testdata/*.ucm: test1 ... test5, test4x, test1bmp, ibm9027), made by the
data build's port of makeconv, for the ported tests: one converter on each line, its name, a tab, its bytes in hex.

    python3 test_converters.py <icu4c/source/test/testdata> > Tests/Golden/icu4c-test-converters.tsv
"""
import glob
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import makeconv  # noqa: E402

for path in sorted(glob.glob(os.path.join(sys.argv[1], "*.ucm"))):
    data, _, _ = makeconv.create_converter(path)
    print("%s\t%s" % (os.path.basename(path)[:-4], data.hex()))
