#!/bin/bash
# ICU4C 80's character names for the data build (DataBuild/kind_names.py): DataBuild/tools/names_export.c against ICU4C,
# into work/icu-names/names.txt (not in git). Decision 177.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
mkdir -p work/icu-names
cc -O2 -o work/names_export DataBuild/tools/names_export.c -I$ICU/include -L$ICU/lib -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/names_export > work/icu-names/names.txt || exit 1
echo "work/icu-names/names.txt: $(wc -l < work/icu-names/names.txt | tr -d ' ') code points, $(wc -c < work/icu-names/names.txt | tr -d ' ') bytes"
