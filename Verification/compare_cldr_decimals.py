"""Runs CLDR's decimal formatting tests (common/testData/decimal/decimals*.tsv of a CLDR checkout: locale, format, compact
length, input, expected) through icu4s-verify numbers and ICU4C's oracle, with the skeleton of each format (decimal:
"group-auto", the default, as the tools skip an empty skeleton; percent: "percent scale/100"; scientific; compact-short, compact-long), and compares icu4s with ICU4C, and
ICU4C with CLDR's text.

    python3 -I -B Verification/compare_cldr_decimals.py <cldr checkout> <icu4s-verify> <ICU4C lib> <icu_numbers> <work folder>
"""
import collections, glob, os, subprocess, sys

cldr, verify, lib, oracle, work = sys.argv[1:6]
env = dict(os.environ, DYLD_LIBRARY_PATH=lib)
SKELETONS = {("decimal", ""): "group-auto", ("percent", ""): "percent scale/100", ("scientific", ""): "scientific",
             ("decimal", "short"): "compact-short", ("decimal", "long"): "compact-long"}
cases = []
for path in sorted(glob.glob(os.path.join(cldr, "common/testData/decimal/decimals*.tsv"))):
    for line in open(path, encoding="utf-8").read().splitlines()[1:]:
        f = line.split("\t")
        if len(f) == 5 and (f[1], f[2]) in SKELETONS:
            cases.append((f[0].replace("_", "-"), SKELETONS[(f[1], f[2])], f[3], f[4]))
locales = sorted({c[0] for c in cases})
skeletons = sorted(set(SKELETONS.values()))
numbers = sorted({c[2] for c in cases})
open(work + "/cldr-dec-loc.txt", "w").write("\n".join(locales) + "\n")
open(work + "/cldr-dec-sk.txt", "w").write("\n".join(skeletons) + "\n")
open(work + "/cldr-dec-num.txt", "w").write("\n".join(numbers) + "\n")
results = []
for tool in ([verify, "numbers"], [oracle]):
    out = subprocess.run(tool + [work + "/cldr-dec-sk.txt", work + "/cldr-dec-num.txt"], stdin=open(work + "/cldr-dec-loc.txt"),
                         capture_output=True, env=env).stdout.decode("utf-8", "replace")
    table = {}
    for line in out.splitlines():
        f = line.split("\t")
        if len(f) >= 4:
            table[(f[0], f[1], f[2])] = f[3]
    results.append(table)
ours, icu = results
count = collections.Counter()
examples = []
for locale, skeleton, number, expected in cases:
    o, i = ours.get((locale, skeleton, number)), icu.get((locale, skeleton, number))
    count["missing"] += o is None or i is None
    count["cases"] += 1
    count["same"] += o == i
    count["icu=cldr"] += i == expected
    if o != i and len(examples) < 8:
        examples.append("    %s %r %s: icu4s %r, ICU4C %r, CLDR %r" % (locale, skeleton, number, o, i, expected))
print("cases: %d (locales: %d). icu4s = ICU4C: %d. ICU4C = CLDR's text: %d. Not run: %d" % (count["cases"], len(locales), count["same"], count["icu=cldr"], count["missing"]))
for line in examples:
    print(line)
