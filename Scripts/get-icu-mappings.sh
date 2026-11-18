#!/bin/bash
# Puts the mapping files of ICU4C's converters (data/mappings: the .ucm files and convrtrs.txt), which the data
# build reads for the kind converters, into work/icu-mappings.
# Usage: Scripts/get-icu-mappings.sh [the folder "source" of an ICU4C source tree]
# The default is the ICU4C 80 source of experiment 02.
set -e
cd "$(dirname "$0")/.."
SOURCE=${1:-experiments/02-icu4c-manifest/work/src/icu4c/source}
rm -rf work/icu-mappings && mkdir -p work/icu-mappings
cp "$SOURCE"/data/mappings/*.ucm "$SOURCE"/data/mappings/convrtrs.txt work/icu-mappings/
grep -o 'U_ICU_VERSION "[0-9.]*"' "$SOURCE/common/unicode/uvernum.h" | head -1 > work/icu-mappings/version.txt
echo "$(ls work/icu-mappings/*.ucm | wc -l | tr -d ' ') mapping files of $(cat work/icu-mappings/version.txt), in work/icu-mappings"
