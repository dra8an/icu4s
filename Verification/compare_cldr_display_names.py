"""Runs CLDR's locale display name tests (common/testData/localeIdentifiers/localeDisplayName.txt of a CLDR checkout:
the display locale, standard or dialect names, an identifier and its name) through icu4s-verify localenames and ICU4C's
oracle, and compares icu4s with ICU4C, and ICU4C with CLDR's name.

    python3 -I -B Verification/compare_cldr_display_names.py <cldr checkout> <icu4s-verify> <ICU4C lib> <icu_locale_names> <work folder>
"""
import collections, os, subprocess, sys

cldr, verify, lib, oracle, work = sys.argv[1:6]
env = dict(os.environ, DYLD_LIBRARY_PATH=lib)
cases, locale, setting = [], "en", "std"
for line in open(os.path.join(cldr, "common/testData/localeIdentifiers/localeDisplayName.txt"), encoding="utf-8").read().splitlines():
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    if line.startswith("@locale="):
        locale = line[8:].replace("_", "-")
    elif line.startswith("@languageDisplay="):
        setting = "dialect" if line.endswith("dialect") else "std"
    elif ";" in line:
        identifier, expected = [x.strip() for x in line.split(";", 1)]
        cases.append((locale, setting, identifier, expected))
locales = sorted({c[0] for c in cases})
items = sorted({c[2] for c in cases})
open(work + "/cldr-dn-loc.txt", "w").write("\n".join(locales) + "\n")
open(work + "/cldr-dn-items.txt", "w", encoding="utf-8").write("".join("locale %s\n" % i for i in items))
tables = []
for tool in ([verify, "localenames"], [oracle]):
    out = subprocess.run(tool + [work + "/cldr-dn-items.txt"], stdin=open(work + "/cldr-dn-loc.txt"), capture_output=True, env=env).stdout.decode("utf-8", "replace")
    table = {}
    for line in out.splitlines():
        f = line.split("\t")
        if len(f) >= 4 and f[2].startswith("locale "):
            table[(f[0], f[1], f[2][7:])] = f[3]
    tables.append(table)
ours, icu = tables
count = collections.Counter()
examples = collections.defaultdict(list)
for locale, setting, identifier, expected in cases:
    o, i = ours.get((locale, setting, identifier)), icu.get((locale, setting, identifier))
    count["cases"] += 1
    count["missing"] += o is None or i is None
    count["same"] += o == i and o is not None
    count["icu=cldr"] += i == expected
    count["ours=cldr"] += o == expected
    if o != i:
        examples["icu4s ≠ ICU4C"].append((locale, setting, identifier, o, i, expected))
print("cases: %d (display locales: %d). icu4s = ICU4C: %d. ICU4C = CLDR's name: %d. icu4s = CLDR's name: %d. Not run: %d" % (
    count["cases"], len(locales), count["same"], count["icu=cldr"], count["ours=cldr"], count["missing"]))
for kind, rows in examples.items():
    for row in rows[:int(os.environ.get("SHOW", "8"))]:
        print("    %s: %s" % (kind, row))
