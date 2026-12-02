#!/bin/bash
# Puts CLDR's production files, the ones that the data build reads, into work/cldr-production (not in git).
# ICU builds its data from this form of CLDR, not from the files that people vote on (work/cldr, Scripts/get-cldr.sh):
# CLDR's GenerateProductionData writes it, and on the way it resolves the "↑↑↑" marks, writes out the inherited values
# of a logical group that has a value of its own in the locale, and drops locales with no data (decision 197).
# Usage: Scripts/get-cldr-production.sh [tag]   (the default: release-49, the CLDR of ICU4C 80)
set -e
cd "$(dirname "$0")/.."
TAG=${1:-release-49}
CLONE=$(mktemp -d /tmp/cldr-staging.XXXXXX)
git clone -q --depth 1 --filter=blob:none --sparse --branch "$TAG" https://github.com/unicode-org/cldr-staging.git "$CLONE"
git -C "$CLONE" sparse-checkout set production/common/main production/common/supplemental production/common/bcp47 production/common/rbnf
rm -rf work/cldr-production && mkdir -p work/cldr-production/common
for folder in main supplemental bcp47 rbnf; do cp -R "$CLONE/production/common/$folder" work/cldr-production/common/; done
git -C "$CLONE" rev-parse HEAD > work/cldr-production/commit.txt
rm -rf "$CLONE"
echo "CLDR production $TAG, cldr-staging commit $(cat work/cldr-production/commit.txt), in work/cldr-production"
