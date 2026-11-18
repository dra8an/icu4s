"""Compares the tables that the data build makes from ICU4C's mapping files (DataBuild/makeconv.py) with the .cnv
files that ICU4C's own makeconv made from them, byte by byte (after the data header of a .cnv file).

    python3 converters_icu_data.py <icu4c/source/data/mappings> <folder of ICU4C's built .cnv files> [--show n]
    python3 converters_icu_data.py --aliases <convrtrs.txt> <ICU4C's cnvalias.icu>

The second form compares the alias table of the data build (DataBuild/gencnval.py) with ICU4C's.
"""
import collections
import glob
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DataBuild"))
import makeconv  # noqa: E402
import gencnval  # noqa: E402


def aliases():
    ours = gencnval.create_alias_table(sys.argv[2])
    theirs = makeconv.icu_cnv_payload(sys.argv[3])
    first = next((i for i in range(min(len(ours), len(theirs))) if ours[i] != theirs[i]), min(len(ours), len(theirs)))
    print("the alias table: %d bytes, ICU4C's: %d bytes. %s" % (len(ours), len(theirs), "The same." if ours == theirs else "The first difference at byte %d." % first))


def main():
    if sys.argv[1] == "--aliases":
        return aliases()
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 0
    results, examples, total = collections.Counter(), [], 0
    for path in sorted(glob.glob(os.path.join(sys.argv[1], "*.ucm"))):
        name = os.path.basename(path)[:-4]
        cnv = os.path.join(sys.argv[2], name + ".cnv")
        if not os.path.exists(cnv):
            results["no .cnv of ICU4C"] += 1
            continue
        try:
            ours, _, _ = makeconv.create_converter(path)
        except NotImplementedError as error:
            results["not done: " + str(error)] += 1
            continue
        theirs = makeconv.icu_cnv_payload(cnv)
        if ours == theirs:
            results["the same"] += 1
            total += len(ours)
        else:
            results["different"] += 1
            first = next((i for i in range(min(len(ours), len(theirs))) if ours[i] != theirs[i]), min(len(ours), len(theirs)))
            examples.append("    %s: %d and %d bytes, the first difference at byte %d" % (name, len(ours), len(theirs), first))
    print("converters with a mapping table: %d. %s. Bytes that are the same: %d" % (sum(results.values()), ", ".join("%s %d" % item for item in sorted(results.items())), total))
    for line in examples[:show]:
        print(line)


main()
