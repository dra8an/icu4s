#!/bin/bash
# ICU4C 80's dictionaries of word breaking (the .dict files of its data build: Thai, Lao, Burmese, Khmer) and the
# character sets of its dictionary break engines (DataBuild/tools/dictionary_sets_export.cpp), for the data build
# (DataBuild/kind_segmentation_dictionaries.py), into work/icu-dictionaries (not in git). Overnight T6, decision 204.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
BUILT=${BUILT:-experiments/02-icu4c-manifest/work/build-full/data/out/build/icudt80l/brkitr}
mkdir -p work/icu-dictionaries
for name in thaidict laodict burmesedict khmerdict cjdict; do cp "$BUILT/$name.dict" work/icu-dictionaries/ || exit 1; done
c++ -std=c++17 -O2 -o work/dictionary_sets_export DataBuild/tools/dictionary_sets_export.cpp -I$ICU/include -L$ICU/lib -licuuc -licudata || exit 1
DYLD_LIBRARY_PATH=$ICU/lib work/dictionary_sets_export > work/icu-dictionaries/sets.txt || exit 1
echo "work/icu-dictionaries: $(ls work/icu-dictionaries/*.dict | wc -l | tr -d ' ') dictionaries, $(wc -l < work/icu-dictionaries/sets.txt | tr -d ' ') sets"
