#!/bin/bash
# The Unicode properties of ICU4C 80 for the data build (DataBuild/kind_properties.py): DataBuild/tools/properties_export.c
# against ICU4C, into work/icu-properties/properties.txt (not in git). Decision 132.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
mkdir -p work/icu-properties
cc -O2 -o work/properties_export DataBuild/tools/properties_export.c -I$ICU/include -L$ICU/lib -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/properties_export > work/icu-properties/properties.txt || exit 1
echo "work/icu-properties/properties.txt: $(grep -c '^binary' work/icu-properties/properties.txt) binary, $(grep -c '^int' work/icu-properties/properties.txt) enumerated properties, $(wc -c < work/icu-properties/properties.txt | tr -d ' ') bytes"
