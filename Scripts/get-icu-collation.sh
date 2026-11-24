#!/bin/bash
# The collation data of ICU4C 80 for the data build (DataBuild/kind_collation.py): ucadata.icu and, for each locale of the
# data, the compiled tailoring that ICU4C's collator of that locale uses, into work/icu-collation (not in git; as
# Scripts/get-icu-mappings.sh does for the converters). Decision 129.
cd "$(dirname "$0")/.."
ICU=${ICU:-experiments/02-icu4c-manifest/work/icu-full}
BUILD=${BUILD:-experiments/02-icu4c-manifest/work/build-full/data/out/build/icudt80l}
OUT=work/icu-collation
rm -rf $OUT && mkdir -p $OUT/tailorings
cc -O2 -o work/collation_export DataBuild/tools/collation_export.c -I$ICU/include -L$ICU/lib -licui18n -licuuc -licudata || exit 1
# The locales of the pack (with the aliases and run-time fallbacks, which build.py adds): a pack must exist (git has one).
python3 -I -B -c "
import sys; sys.path.insert(0, 'DataBuild')
import tables
pack = tables.read_pack('Data/full.pack')
print('\n'.join(sorted(pack.locales.parents)))" > $OUT/locales.txt
DYLD_LIBRARY_PATH=$ICU/lib work/collation_export $OUT/tailorings < $OUT/locales.txt > $OUT/index.tsv || exit 1
cp $BUILD/coll/ucadata.icu $OUT/ucadata.icu
# ICU4C's other root, implicithan (Han in code point order; decision 168): ICU4C's data built with it differs only in this
# file (its 176 collation bundles are the same bytes on both roots), so it is the root alone.
cp ${ICU_SOURCE:-experiments/02-icu4c-manifest/work/src/icu4c/source}/data/in/coll/ucadata-implicithan.icu $OUT/ucadata-implicithan.icu
mkdir -p $OUT/types
TYPES=$(DYLD_LIBRARY_PATH=$ICU/lib work/collation_export --types | tr '\n' ' ')
[ "$TYPES" = "standard compat search traditional phonebook emoji eor unihan searchjl phonetic dictionary pinyin stroke zhuyin " ] || { echo "ICU4C's collation types changed: update TYPES of DataBuild/kind_collation.py and the module Collation: $TYPES"; exit 1; }
DYLD_LIBRARY_PATH=$ICU/lib work/collation_export --types $OUT/types $TYPES < $OUT/locales.txt > $OUT/types.tsv || exit 1
echo "work/icu-collation: $(ls $OUT/tailorings | wc -l | tr -d ' ') tailorings, $(du -sk $OUT/tailorings | cut -f1) KB; root $(stat -f%z $OUT/ucadata.icu) bytes; $(wc -l < $OUT/index.tsv | tr -d ' ') locales"
