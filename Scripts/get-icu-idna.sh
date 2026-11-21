#!/bin/bash
# The UTS #46 data of ICU4C 80 for the data build (DataBuild/kind_idna.py): DataBuild/tools/idna_export.c against ICU4C,
# into work/icu-idna/idna.txt (not in git). Decision 134.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
mkdir -p work/icu-idna
cc -O2 -o work/idna_export DataBuild/tools/idna_export.c -I$ICU/include -L$ICU/lib -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/idna_export > work/icu-idna/idna.txt || exit 1
echo "work/icu-idna/idna.txt: $(wc -l < work/icu-idna/idna.txt | tr -d ' ') code points"
