#!/bin/bash
# The buckets of ICU4C 80's AlphabeticIndex for each locale of the pack (DataBuild/kind_alphaindex.py):
# DataBuild/tools/alphaindex_export.cpp against ICU4C, into work/icu-alphaindex/buckets.txt (not in git). Decision 136.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
mkdir -p work/icu-alphaindex
c++ -std=c++17 -O2 -o work/alphaindex_export DataBuild/tools/alphaindex_export.cpp -I$ICU/include -I${ICU_SOURCE:-experiments/02-icu4c-manifest/work/src/icu4c/source}/common -L$ICU/lib -licui18n -licuuc -licudata || exit 1
python3 -I -B -c "
import sys; sys.path.insert(0, 'DataBuild')
import tables
print('\n'.join(sorted(tables.read_pack('Data/full.pack').locales.parents)))" > work/icu-alphaindex/locales.txt
DYLD_LIBRARY_PATH=$ICU/lib work/alphaindex_export < work/icu-alphaindex/locales.txt > work/icu-alphaindex/buckets.txt || exit 1
# With the labels of English added (decision 155; the kind alphaindex/english).
DYLD_LIBRARY_PATH=$ICU/lib work/alphaindex_export english < work/icu-alphaindex/locales.txt > work/icu-alphaindex/buckets-english.txt || exit 1
echo "work/icu-alphaindex/buckets.txt: $(wc -l < work/icu-alphaindex/locales.txt | tr -d ' ') locales, $(grep -c '	L	' work/icu-alphaindex/buckets.txt) labels"
