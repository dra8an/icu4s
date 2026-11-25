#!/bin/bash
# The table of cbiditst.c's testBidi (ICU4C's C test of the bidi algorithm; its data is in cbididat.c) as numbers: one row
# per test case with the bidi classes of its text, the paragraph level (254 UBIDI_DEFAULT_LTR, 255 UBIDI_DEFAULT_RTL), the
# line (-1 -1: the whole text), the direction (0 LTR, 1 RTL, 2 MIXED, 3 NEUTRAL), the result level, the levels and the
# visual map. The table is written with ICU4C's constant names; this compiles it against ICU4C's headers.
# Usage: Verification/cbiditst_tests.sh > Tests/Golden/cbiditst-tests.tsv
set -e
cd "$(dirname "$0")/.."
SRC=experiments/02-icu4c-manifest/work/src/icu4c/source
ICU=experiments/02-icu4c-manifest/work/icu-full
W=$(mktemp -d /tmp/icu4s-cbidi.XXXXXX)
cat > $W/main.c <<'C'
#include <stdio.h>
#include "unicode/utypes.h"
#include "unicode/uchar.h"
#include "unicode/ubidi.h"
#include "cbiditst.h"
static void list(const unsigned char *a, int n) { for (int i = 0; i < n; ++i) printf(i ? " %d" : "%d", a[i]); }
int main(void) {
    for (int t = 0; t < bidiTestCount; ++t) {
        const BiDiTestData *d = tests + t;
        int n = (d->lineStart == -1 ? d->length : d->lineLimit - d->lineStart);
        printf("cbiditst.c:testBidi\t%d\t", t); list(d->text, d->length);
        printf("\t%d\t%d\t%d\t%d\t%d\t", d->paraLevel, d->lineStart, d->lineLimit, d->direction, d->resultLevel);
        list(d->levels, n); printf("\t"); list(d->visualMap, n); printf("\n");
    }
    return 0;
}
C
cc -I$ICU/include -I$SRC/test/cintltst -I$SRC/common -o $W/tests $W/main.c $SRC/test/cintltst/cbididat.c
echo "# cbiditst.c testBidi (cbididat.c): number, classes, paragraph level, line start, line limit, direction, result level, levels, visual map (Verification/cbiditst_tests.sh)"
$W/tests
rm -rf $W
