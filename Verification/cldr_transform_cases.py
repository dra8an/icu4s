"""Writes the cases of CLDR's transform tests (common/testData/transforms of a CLDR checkout), each with the ICU
identifier of its -t- locale, for the transliterators that ICU4C has (work/verify/translit-ids.txt). The identifier comes
from the alias attributes of CLDR's common/transforms/*.xml: an alias that is not a BCP 47 one, else source-target and
the variant. A line: identifier, input, expected.

    python3 -I -B Verification/cldr_transform_cases.py <cldr checkout> <translit-ids.txt> > <cases>
"""
import glob, os, re, sys

cldr, ids_file = sys.argv[1], sys.argv[2]
available = {line.strip().lower(): line.strip() for line in open(ids_file, encoding="utf-8") if line.strip()}
by_bcp = {}
for path in glob.glob(os.path.join(cldr, "common/transforms/*.xml")):
    text = open(path, encoding="utf-8").read()
    for m in re.finditer(r"<transform ([^>]*)>", text):
        attrs = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
        source, target, variant = attrs.get("source", ""), attrs.get("target", ""), attrs.get("variant")
        for key, forward in (("alias", True), ("backwardAlias", False)):
            if key not in attrs:
                continue
            tokens = attrs[key].split()
            icu = [t for t in tokens if "-t-" not in t]
            plain = (source + "-" + target if forward else target + "-" + source) + ("/" + variant if variant else "")
            candidates = icu + [plain]
            for t in tokens:
                if "-t-" in t:
                    by_bcp[t.lower()] = candidates
skipped = 0
for path in sorted(glob.glob(os.path.join(cldr, "common/testData/transforms/*.txt"))):
    name = os.path.basename(path)[:-4]
    found = next((available[c.lower()] for c in by_bcp.get(name.lower(), []) if c.lower() in available), None)
    if found is None:
        skipped += 1
        print("no identifier: " + name, file=sys.stderr)
        continue
    for line in open(path, encoding="utf-8").read().splitlines():
        if line and not line.startswith("#") and "\t" in line:
            source, expected = line.split("\t", 1)
            print("\t".join([found, source, expected]))
print("skipped files: %d" % skipped, file=sys.stderr)
