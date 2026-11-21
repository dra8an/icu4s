#!/bin/bash
# The properties that ICU4C 80's spoof checker reads, for the data build (DataBuild/kind_spoof.py):
# DataBuild/tools/spoof_export.c against ICU4C, into work/icu-spoof/properties.txt (not in git). Decision 135.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
mkdir -p work/icu-spoof
cc -O2 -o work/spoof_export DataBuild/tools/spoof_export.c -I$ICU/include -L$ICU/lib -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/spoof_export > work/icu-spoof/properties.txt || exit 1
echo "work/icu-spoof/properties.txt: $(wc -l < work/icu-spoof/properties.txt | tr -d ' ') code points"
