#!/bin/bash
# The table of cucdtst.c's TestAdditionalProperties (ICU4C's C test of the properties) as numbers: code point, UProperty,
# expected value, one row per line. The table is written with ICU4C's constant names (UCHAR_EAST_ASIAN_WIDTH,
# U_EA_WIDE, ...); this compiles it against ICU4C's own headers, so that the names become ICU4C's numbers.
# Usage: Verification/cucdtst_additional_properties.sh > Tests/Golden/cucdtst-additional-properties.tsv
set -e
cd "$(dirname "$0")/.."
SRC=experiments/02-icu4c-manifest/work/src/icu4c/source
ICU=experiments/02-icu4c-manifest/work/icu-full
F=$SRC/test/cintltst/cucdtst.c
W=$(mktemp -d /tmp/icu4s-cucdtst.XXXXXX)
start=$(grep -n "props\[\]\[3\]={" $F | head -1 | cut -d: -f1)
end=$(awk -v s=$start 'NR>s && /^    };/{print NR; exit}' $F)
{
    echo '#define U_SHOW_INTERNAL_API 1'
    echo '#include <stdio.h>'
    echo '#include "unicode/uchar.h"'
    echo '#include "unicode/uscript.h"'
    echo '#include "unicode/unorm.h"'
    echo 'int main(void) {'
    echo '    static const int32_t'
    sed -n "${start},${end}p" $F
    echo '    for (size_t i = 0; i < sizeof(props) / sizeof(props[0]); ++i) {'
    echo '        if (props[i][0] < 0) continue;   /* a Unicode version break */'
    echo '        printf("cucdtst.c:TestAdditionalProperties\t%04X\t%d\t%d\n", (unsigned)props[i][0], (int)props[i][1], (int)props[i][2]);'
    echo '    }'
    echo '    return 0;'
    echo '}'
} > $W/props.c
cc -I$ICU/include -o $W/props $W/props.c
echo "# cucdtst.c TestAdditionalProperties: code point, UProperty, value (Verification/cucdtst_additional_properties.sh)"
$W/props
rm -rf $W
