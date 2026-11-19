#!/bin/bash
# Puts the files of CLDR that the data build reads into work/cldr.
# Usage: Scripts/get-cldr.sh [path of a CLDR git clone] [tag]
set -e
cd "$(dirname "$0")/.."
CLONE=${1:-../cldr}
TAG=${2:-release-49}
rm -rf work/cldr && mkdir -p work/cldr
git -C "$CLONE" rev-parse "$TAG" > work/cldr/commit.txt
git -C "$CLONE" archive "$TAG" common/main common/supplemental common/bcp47 common/rbnf | tar -x -C work/cldr
echo "CLDR $TAG, commit $(cat work/cldr/commit.txt), in work/cldr"
