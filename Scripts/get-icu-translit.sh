#!/bin/bash
# ICU4C 80's transliteration data as its runtime reads it, for the data build (DataBuild/kind_transliteration.py):
# DataBuild/tools/translit_export.cpp against ICU4C, into work/icu-translit/translit.jsonl (not in git). Decision 142.
# After a change of the rules or of the module Transliteration, renew the resolved property sets of the rules and the
# lists of dependencies (decision 144), each followed by a build of the pack:
#   .build/release/icu4s-verify translit-sets <ids> > DataBuild/transliteration-sets.txt   (ids: icu_translit ids)
#   .build/release/icu4s-verify translit-deps <ids> > DataBuild/transliteration-deps.txt
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
SOURCE=${SOURCE:-experiments/02-icu4c-manifest/work/src/icu4c/source}
mkdir -p work/icu-translit
c++ -std=c++17 -O2 -o work/translit_export DataBuild/tools/translit_export.cpp -I$ICU/include -I$SOURCE/common -L$ICU/lib -licui18n -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/translit_export > work/icu-translit/translit.jsonl || exit 1
echo "work/icu-translit/translit.jsonl: $(wc -l < work/icu-translit/translit.jsonl | tr -d ' ') lines"
