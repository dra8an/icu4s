"""The public symbols without a documentation comment, by source file and line (overnight D1, decision 179).

    python3 -I -B Scripts/docs-missing.py [Module ...]      # after Scripts/build-docs.sh; no module: all

Reads the symbol graphs that Scripts/build-docs.sh filtered (work/docs-graphs/<Module>: with the comments of re-exported
symbols and of protocol requirements filled in), so it lists what DocC shows without a description. Left out, as in
the plan of D1: the members that a protocol of the standard library defines (==, hash(into:), description, ...), the
generated identifier constants, and the C types of the data (their comments come from DataBuild/build.py header).
"""
import glob
import json
import os
import re
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WITNESSES = {"==(_:_:)", "!=(_:_:)", "<(_:_:)", ">(_:_:)", "<=(_:_:)", ">=(_:_:)", "~=(_:_:)", "hash(into:)", "hashValue",
             "description", "debugDescription", "init(rawValue:)", "rawValue", "RawValue", "allCases", "AllCases",
             "encode(to:)", "init(from:)", "init(stringLiteral:)", "init(integerLiteral:)", "init(extendedGraphemeClusterLiteral:)",
             "init(unicodeScalarLiteral:)", "regex", "makeIterator()", "next()", "startIndex", "endIndex", "index(after:)",
             "index(before:)", "...(_:_:)", "..<(_:_:)", "...(_:)", "..<(_:)", "consuming(_:startingAt:in:)"}
WITNESSES |= {"insert(_:)", "remove(_:)", "update(with:)", "union(_:)", "intersection(_:)", "symmetricDifference(_:)",
              "formUnion(_:)", "formIntersection(_:)", "formSymmetricDifference(_:)", "subtracting(_:)", "subtract(_:)",
              "isSubset(of:)", "isSuperset(of:)", "isDisjoint(with:)", "isStrictSubset(of:)", "isStrictSuperset(of:)",
              "isEmpty", "contains(_:)", "init(arrayLiteral:)"}   # SetAlgebra's, on the OptionSets
GENERATED = {"LocaleIdentifier", "CurrencyIdentifier", "TransliteratorIdentifier", "UnitIdentifier", "TimeZoneIdentifier", "CalendarIdentifier"}
GENERATED |= set(re.findall(r'swift_name\("([A-Z][A-Za-z]*)"\)', open(os.path.join(ROOT, "Sources/CData/include/PropertyValues.h")).read()))

modules = sys.argv[1:] or sorted(os.path.basename(p) for p in glob.glob(os.path.join(ROOT, "work/docs-graphs/*")) if os.path.isdir(p))
seen, by_file, other = set(), defaultdict(list), defaultdict(int)
for module in modules:
    for path in glob.glob(os.path.join(ROOT, "work/docs-graphs", module, "*.json")):
        for symbol in json.load(open(path))["symbols"]:
            usr = symbol["identifier"]["precise"]
            if usr in seen or symbol.get("docComment") or symbol.get("accessLevel") != "public":
                continue
            seen.add(usr)
            title, parts = symbol["names"]["title"], symbol["pathComponents"]
            if title in WITNESSES or (len(parts) >= 2 and parts[0] in GENERATED):
                other["protocol members and generated constants"] += 1
                continue
            if symbol["kind"]["identifier"] == "swift.extension":
                other["extensions of types without a comment (they show the extended type's)"] += 1
                continue
            uri = (symbol.get("location") or {}).get("uri", "")
            if not uri or "/CData/" in uri:
                other["C types of the data (from the header generator)"] += 1
                continue
            file = uri.replace("file://", "").replace(ROOT + "/", "")
            by_file[file].append((symbol["location"]["position"]["line"] + 1, symbol["kind"]["displayName"], ".".join(parts)))
total = sum(len(v) for v in by_file.values())
for file in sorted(by_file, key=lambda f: -len(by_file[f])):
    print("%s (%d)" % (file, len(by_file[file])))
    for line, kind, name in sorted(by_file[file]):
        print("  %5d  %-18s %s" % (line, kind, name))
print("\n%d to write by hand in %d files; not listed: %s" % (total, len(by_file), ", ".join("%s %d" % kv for kv in other.items())))
