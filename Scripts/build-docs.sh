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
    python3 -I -B - $D/*.json <<'PYFILTER'
import json, sys
for path in sys.argv[1:]:
    graph = json.load(open(path))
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
rows, total = [], [0, 0, 0]
generated = 0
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
    entries = [e for e in entries if e not in made]
    with_abstract = sum(1 for e in entries if e["hasAbstract"])
    curated = sum(1 for e in entries if e["isCurated"])
    rows.append((m, len(entries), with_abstract, curated))
    total[0] += len(entries); total[1] += with_abstract; total[2] += curated
    links.append('<li><a href="%s.doccarchive/documentation/%s/index.html">%s</a> (%d public symbols)</li>' % (m, m.lower(), m, len(entries)))
with open("Verification/docs-coverage.txt", "w") as f:
    f.write("# Scripts/build-docs.sh: the public symbols of each module, those with a documentation comment (an abstract) and\n")
    f.write("# those curated on a page of the module (DocC's experimental documentation coverage)\n")
    f.write("# module\tsymbols\twith a comment\tcurated\n")
    for m, n, a, c in rows:
        f.write("%s\t%d\t%d (%d%%)\t%d\n" % (m, n, a, 100 * a // max(n, 1), c))
    f.write("all\t%d\t%d (%d%%)\t%d\n" % (total[0], total[1], 100 * total[1] // max(total[0], 1), total[2]))
    f.write("# and %d generated identifier constants (LocaleIdentifier.de, CurrencyIdentifier.eur, ...), not counted\n" % generated)
with open("work/docs/index.html", "w") as f:
    f.write("<!doctype html><meta charset=utf-8><title>icu4s API</title><h1>icu4s: the modules</h1><ul>%s</ul>\n" % "".join(links))
print("Verification/docs-coverage.txt: %d modules, %d public symbols, %d with a comment" % (len(rows), total[0], total[1]))
PYEND
