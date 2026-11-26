"""Runs CLDR's transform tests (Verification/cldr_transform_cases.py writes the cases) through icu4s-verify translit and
ICU4C's oracle, each transliterator on its own inputs, and compares icu4s with ICU4C, and ICU4C with CLDR's expected text.

    python3 -I -B Verification/compare_cldr_transforms.py <cases> <icu4s-verify> <ICU4C lib> <icu_translit> <work folder>
"""
import collections, os, subprocess, sys
cases = collections.OrderedDict()
for line in open(sys.argv[1], encoding="utf-8").read().splitlines():
    i, s, e = line.split("\t", 2)
    cases.setdefault(i, []).append((s, e))
env = dict(os.environ, DYLD_LIBRARY_PATH=sys.argv[3])
verify, oracle, work = sys.argv[2], sys.argv[4], sys.argv[5]
def esc(t): return t.replace("\\", "\\u005C")
total = collections.Counter(); report = []
for ident, items in cases.items():
    open(work + "/cldr-tr-id.txt", "w").write(ident + "\n")
    open(work + "/cldr-tr-in.txt", "w", encoding="utf-8").write("".join(esc(s) + "\n" for s, _ in items))
    def run(cmd):
        out = subprocess.run(cmd, capture_output=True, env=env).stdout.decode("utf-8", "replace").split("\n")
        return [l.split("\t", 2)[2] if l.count("\t") >= 2 else None for l in out if l]
    ours = run([verify, "translit", work + "/cldr-tr-id.txt", work + "/cldr-tr-in.txt"])
    icu = run([oracle, work + "/cldr-tr-id.txt", work + "/cldr-tr-in.txt"])
    n = len(items)
    if len(ours) != n or len(icu) != n:
        report.append((ident, "line counts %d %d %d" % (n, len(ours), len(icu)))); continue
    exp = [e.replace("\t", "\\t") for _, e in items]
    oi = sum(o == c for o, c in zip(ours, icu)); ie = sum(c == x for c, x in zip(icu, exp)); oe = sum(o == x for o, x in zip(ours, exp))
    total["cases"] += n; total["ours=ICU4C"] += oi; total["ICU4C=CLDR"] += ie; total["ours=CLDR"] += oe
    if oi != n:
        k = next(k for k in range(n) if ours[k] != icu[k])
        report.append((ident, "ours=ICU4C %d of %d; e.g. %r: ours %r, ICU4C %r" % (oi, n, items[k][0][:40], ours[k][:40], icu[k][:40])))
print("cases: %d (transliterators: %d). icu4s = ICU4C: %d. ICU4C = CLDR's expected text: %d (the checkout can be newer than the data)" % (total["cases"], len(cases), total["ours=ICU4C"], total["ICU4C=CLDR"]))
for r in report: print(r)
