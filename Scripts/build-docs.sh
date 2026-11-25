#!/bin/bash
# The API documentation of the library's modules with DocC (decision 179; no package dependency: the toolchain's
# `swift package dump-symbol-graph` and `xcrun docc convert`). Writes one archive for each library module into
# work/docs/<Module>.doccarchive (static hosting: open work/docs/index.html through a local web server, for example
# `python3 -m http.server -d work/docs`, or `xcrun docc preview` for one module), and the coverage of the public API's
# comments into Verification/docs-coverage.txt. A module's overview page is Sources/<Module>/<Module>.docc/<Module>.md.
#     bash Scripts/build-docs.sh [Module ...]
set -e
cd "$(dirname "$0")/.."
MODULES=${*:-$(grep -o '\.library(name: "[A-Za-z]*"' Package.swift | sed 's/.*"\(.*\)"/\1/')}
swift package dump-symbol-graph --minimum-access-level public > /dev/null
GRAPHS=.build/out/symbolgraph
mkdir -p work/docs work/docs-graphs
for M in $MODULES; do
    D=work/docs-graphs/$M
    rm -rf $D && mkdir -p $D
    cp $GRAPHS/$M.symbols.json $D/
    cp $GRAPHS/$M@*.symbols.json $D/ 2>/dev/null || true
    # Not the C symbols of the data (icu4s_*: the anchors that the data tool reads), which an app never calls.
    python3 -I -B - $GRAPHS $D/*.json <<'PYFILTER'
import glob, json, sys
# The comments of every module of the package, by the symbol's precise identifier: a module's graph has the symbols
# that it re-exports (Dates: CalendarCore's PlainDate, the calendars of CalendarComplex) without their comments, which
# are in the graph of the module that declares them (found 2026-11-24: Dates showed 2% though PlainDate has a comment).
comments, titles, requirements, refines, locations = {}, {}, {}, {}, {}
for other in glob.glob(sys.argv[1] + "/*.symbols.json"):
    data = json.load(open(other))
    for symbol in data["symbols"]:
        titles[symbol["identifier"]["precise"]] = symbol["names"]["title"]
        if symbol.get("location"):
            locations.setdefault(symbol["identifier"]["precise"], symbol["location"])
        if symbol.get("docComment"):
            comments.setdefault(symbol["identifier"]["precise"], symbol["docComment"])
    for r in data["relationships"]:
        if r["kind"] in ("requirementOf", "optionalRequirementOf"):
            requirements.setdefault(r["target"], set()).add(r["source"])
        elif r["kind"] == "inheritsFrom":
            refines.setdefault(r["source"], set()).add(r["target"])
def protocols(start):
    seen, todo = set(), list(start)
    while todo:
        p = todo.pop()
        if p not in seen: seen.add(p); todo += refines.get(p, ())
    return seen
for path in sys.argv[2:]:
    graph = json.load(open(path))
    for symbol in graph["symbols"]:
        if not symbol.get("docComment") and symbol["identifier"]["precise"] in comments:
            symbol["docComment"] = comments[symbol["identifier"]["precise"]]
        # Their source location too (Scripts/docs-missing.py lists by file).
        if not symbol.get("location") and symbol["identifier"]["precise"] in locations:
            symbol["location"] = locations[symbol["identifier"]["precise"]]
    # A member with no comment that implements a requirement of a protocol of this package gets the requirement's
    # comment, as Xcode's Quick Help shows it (the 19 calendars implement CalendarProtocol's requirements; DocC's
    # --enable-inherited-docs does not cover them).
    conforms, members, extends = {}, {}, {}
    for r in graph["relationships"]:
        if r["kind"] == "conformsTo": conforms.setdefault(r["source"], set()).add(r["target"])
        elif r["kind"] == "memberOf": members[r["source"]] = r["target"]
        elif r["kind"] == "extensionTo": extends[r["source"]] = r["target"]
    # An extension's page shows the extended type's comment (a type of another module, or a C type of the data, whose
    # comments come from DataBuild/build.py header).
    for symbol in graph["symbols"]:
        target = extends.get(symbol["identifier"]["precise"])
        if not symbol.get("docComment") and target in comments:
            symbol["docComment"] = comments[target]
    for symbol in graph["symbols"]:
        if symbol.get("docComment"): continue
        owner = members.get(symbol["identifier"]["precise"])
        for protocol in protocols(conforms.get(owner, ())):
            found = [comments[q] for q in requirements.get(protocol, ()) if titles.get(q) == symbol["names"]["title"] and q in comments]
            if found:
                symbol["docComment"] = found[0]
                break
    gone = {s["identifier"]["precise"] for s in graph["symbols"] if s["pathComponents"][0].startswith("icu4s_")}
    graph["symbols"] = [s for s in graph["symbols"] if s["identifier"]["precise"] not in gone]
    graph["relationships"] = [r for r in graph["relationships"] if r["source"] not in gone and r["target"] not in gone]
    # The source ranges of the comments' lines: DocC 2026's convert traps on a line with emoji whose range counts other
    # units than it does (the comment of GraphemeClusterSegmenter, "🇩🇪"); it reads them only for its diagnostics.
    for symbol in graph["symbols"]:
        for line in (symbol.get("docComment") or {}).get("lines", []):
            line.pop("range", None)
    # In UTF-8: DocC 2026 traps on emoji written as escaped surrogate pairs ("\\ud83c\\udde9").
    json.dump(graph, open(path, "w", encoding="utf-8"), ensure_ascii=False)
PYFILTER
    CATALOG=""
    [ -d Sources/$M/$M.docc ] && CATALOG=Sources/$M/$M.docc
    rm -rf work/docs/$M.doccarchive
    xcrun docc convert $CATALOG --additional-symbol-graph-dir $D --fallback-display-name $M --fallback-bundle-identifier org.icu4s.$M \
        --output-path work/docs/$M.doccarchive --transform-for-static-hosting --hosting-base-path $M.doccarchive \
        --experimental-documentation-coverage --coverage-summary-level none > work/docs-graphs/$M.log 2>&1 || {
        # DocC 2026 traps on the extensions of Segmentation to the C types of the data (Segmentation@CData): again without
        # the module's extensions of C types (their initializers are then not on the pages).
        echo "$M: docc failed; again without its extensions of the C types"
        rm -f $D/$M@CData.symbols.json
        rm -rf work/docs/$M.doccarchive
        xcrun docc convert $CATALOG --additional-symbol-graph-dir $D --fallback-display-name $M --fallback-bundle-identifier org.icu4s.$M \
            --output-path work/docs/$M.doccarchive --transform-for-static-hosting --hosting-base-path $M.doccarchive \
            --experimental-documentation-coverage --coverage-summary-level none > work/docs-graphs/$M.log 2>&1 || echo "$M: docc failed again"
    }
done
python3 -I -B - $MODULES <<'PYEND'
import json, os, sys
modules = sys.argv[1:]
# The generated constants (the identifiers of locales, currencies, transliterators, units, zones, calendars: members of
# the identifier types of Core) are counted apart from the API written by hand.
GENERATED_TYPES = {"LocaleIdentifier", "CurrencyIdentifier", "TransliteratorIdentifier", "UnitIdentifier", "TimeZoneIdentifier", "CalendarIdentifier"}
# And the cases of the C value types of Sources/CData/include/PropertyValues.h (Script, Block, ...: generated).
import re
GENERATED_TYPES |= {n for n in re.findall(r'swift_name\("([A-Z][A-Za-z]*)"\)', open("Sources/CData/include/PropertyValues.h").read())}
# Not counted either (D1, decision 179): the members that a protocol of the standard library defines (==, hash(into:),
# description, ...: DocC shows them under the protocol), and the initializers that Swift makes for a C type of the data
# (init(table:locales:)), which no comment can reach.
WITNESSES = {"==(_:_:)", "!=(_:_:)", "<(_:_:)", ">(_:_:)", "<=(_:_:)", ">=(_:_:)", "~=(_:_:)", "hash(into:)", "hashValue",
             "description", "debugDescription", "init(rawValue:)", "rawValue", "allCases", "encode(to:)", "init(from:)",
             "init(stringLiteral:)", "init(integerLiteral:)", "...(_:_:)", "..<(_:_:)", "...(_:)", "..<(_:)", "regex"}
# What an OptionSet gets from SetAlgebra; left out only when it has no comment of its own (UnicodeSet documents its own).
SET_ALGEBRA = {"insert(_:)", "remove(_:)", "update(with:)", "union(_:)", "intersection(_:)", "symmetricDifference(_:)",
               "formUnion(_:)", "formIntersection(_:)", "formSymmetricDifference(_:)", "subtracting(_:)", "subtract(_:)",
               "isSubset(of:)", "isSuperset(of:)", "isDisjoint(with:)", "isStrictSubset(of:)", "isStrictSuperset(of:)",
               "isEmpty", "contains(_:)", "init(_:)", "init()", "init(arrayLiteral:)"}
C_TYPES = set(re.findall(r'ICU4S_NAME\("([A-Z][A-Za-z0-9]*)"\)', open("Sources/CData/include/CData.h").read()))
rows, total = [], [0, 0, 0]
generated = 0
protocol_members = 0
# The check (the user, 2026-11-24): the public symbols without a comment may not grow. The committed file's counts,
# read before it is written again; the total, not each module, so that moving code between modules is not a failure.
# From the last commit, not the file on disk: a failed run has written the file already, and a second run must fail too.
import subprocess
before = {}
committed = subprocess.run(["git", "show", "HEAD:Verification/docs-coverage.txt"], capture_output=True, text=True)
if committed.returncode == 0:
    for line in committed.stdout.splitlines(keepends=True):
        fields = line.rstrip("\n").split("\t")
        if len(fields) == 4 and not line.startswith("#"):
            before[fields[0]] = int(fields[1]) - int(fields[2].split(" ")[0])
links = []
for m in modules:
    path = "work/docs/%s.doccarchive/documentation-coverage.json" % m
    if not os.path.exists(path):
        continue
    entries = [e for e in json.load(open(path)) if e["kind"]["isSymbol"]]
    def generated_member(e):
        parts = e["referencePath"].split("/documentation/", 1)[1].split("/")
        return len(parts) >= 3 and parts[1] in GENERATED_TYPES
    made = [e for e in entries if generated_member(e)]
    generated += len(made)
    def not_counted(e):
        parts = e["referencePath"].split("/documentation/", 1)[1].split("/")
        return (e["title"] in WITNESSES or (len(parts) >= 3 and parts[1] in C_TYPES and e["title"].startswith("init("))
                or (e["title"] in SET_ALGEBRA and not e["hasAbstract"]))
    left_out = [e for e in entries if e not in made and not_counted(e)]
    protocol_members += len(left_out)
    entries = [e for e in entries if e not in made and e not in left_out]
    with_abstract = sum(1 for e in entries if e["hasAbstract"])
    curated = sum(1 for e in entries if e["isCurated"])
    rows.append((m, len(entries), with_abstract, curated))
    total[0] += len(entries); total[1] += with_abstract; total[2] += curated
    # The folder, not ".../index.html": DocC's page script reads the address and finds no page named index.html.
    links.append('<li><a href="%s.doccarchive/documentation/%s/">%s</a> (%d public symbols)</li>' % (m, m.lower(), m, len(entries)))
with open("Verification/docs-coverage.txt", "w") as f:
    f.write("# Scripts/build-docs.sh: the public symbols of each module, those with a documentation comment (an abstract) and\n")
    f.write("# those curated on a page of the module (DocC's experimental documentation coverage)\n")
    f.write("# module\tsymbols\twith a comment\tcurated\n")
    for m, n, a, c in rows:
        f.write("%s\t%d\t%d (%d%%)\t%d\n" % (m, n, a, 100 * a // max(n, 1), c))
    f.write("all\t%d\t%d (%d%%)\t%d\n" % (total[0], total[1], 100 * total[1] // max(total[0], 1), total[2]))
    f.write("# and %d generated identifier constants (LocaleIdentifier.de, CurrencyIdentifier.eur, ...), not counted\n" % generated)
    f.write("# and %d members that a standard protocol defines (==, hash(into:), ...) or initializers that Swift makes for the\n"
            "# C types of the data (init(table:locales:)), not counted: no comment is written for them\n" % protocol_members)
with open("work/docs/index.html", "w") as f:
    f.write("<!doctype html><meta charset=utf-8><title>icu4s API</title><h1>icu4s: the modules</h1><ul>%s</ul>\n" % "".join(links))
print("Verification/docs-coverage.txt: %d modules, %d public symbols, %d with a comment" % (len(rows), total[0], total[1]))
missing = total[0] - total[1]
if "all" in before and missing > before["all"]:
    print("FAILED: %d public symbols without a comment, %d before (CLAUDE.md: every new public symbol gets a /// comment)" % (missing, before["all"]))
    for m, n, a, c in rows:
        if n - a > before.get(m, 0):
            print("  %s: %d without a comment, %d before" % (m, n - a, before.get(m, 0)))
    sys.exit(1)
print("without a comment: %d (before: %s)" % (missing, before.get("all", "none")))
PYEND
