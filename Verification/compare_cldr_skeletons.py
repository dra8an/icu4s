"""Runs CLDR's datetime skeleton tests (common/testData/datetime/skeletons*.tsv of a CLDR checkout: locale, calendar,
skeleton, the best pattern) through icu4s-verify skeletons and ICU4C's oracle, and compares icu4s with ICU4C, and ICU4C
with CLDR's pattern.

    python3 -I -B Verification/compare_cldr_skeletons.py <cldr checkout> <icu4s-verify> <ICU4C lib> <icu_skeletons> <work folder>
"""
import collections, glob, os, subprocess
import sys
env = dict(os.environ, DYLD_LIBRARY_PATH=sys.argv[3])
cldr, verify, oracle, work = sys.argv[1], sys.argv[2], sys.argv[4], sys.argv[5]
cases = []
for path in sorted(glob.glob(os.path.join(cldr, "common/testData/datetime/skeletons*.tsv"))):
    for line in open(path, encoding="utf-8").read().splitlines()[1:]:
        f = line.split("\t")
        if len(f) == 4: cases.append((os.path.basename(path), f[0].replace("_", "-"), f[1], f[2], f[3]))
by_cal = collections.defaultdict(lambda: (set(), set()))
for _, loc, cal, sk, _ in cases: by_cal[cal][0].add(loc); by_cal[cal][1].add(sk)
ours, icu = {}, {}
for cal, (locs, sks) in by_cal.items():
    open(work + "/cldr-sk-loc.txt", "w").write("\n".join(sorted(locs)) + "\n")
    open(work + "/cldr-sk-sk.txt", "w").write("\n".join(sorted(sks)) + "\n")
    for tool, dest in ((verify + " skeletons", ours), (oracle, icu)):
        out = subprocess.run(tool.split() + [cal, work + "/cldr-sk-sk.txt"], stdin=open(work + "/cldr-sk-loc.txt"), capture_output=True, env=env).stdout.decode()
        for l in out.splitlines():
            f = l.split("\t")
            if len(f) >= 4: dest[(f[0], f[1], f[2])] = f[3]
c = collections.Counter(); ex = collections.defaultdict(list)
for src, loc, cal, sk, exp in cases:
    o, i = ours.get((loc, cal, sk)), icu.get((loc, cal, sk))
    c["cases"] += 1; c["ours=ICU4C"] += o == i; c["ICU4C=CLDR"] += i == exp; c["ours=CLDR"] += o == exp
    c["missing"] += o is None or i is None
    if o != i: ex["ours≠ICU4C"].append((loc, cal, sk, o, i, exp))
    elif i != exp: ex["both≠CLDR"].append((loc, cal, sk, o, i, exp))
print("cases: %d. icu4s = ICU4C: %d. ICU4C = CLDR's pattern: %d (CLDR's generator and newer data). Not run: %d" % (c["cases"], c["ours=ICU4C"], c["ICU4C=CLDR"], c["missing"]))
for x in ex["ours≠ICU4C"][:8]: print("    icu4s ≠ ICU4C:", x)
