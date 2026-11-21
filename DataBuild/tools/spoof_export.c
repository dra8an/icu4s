/*
 * The properties that ICU4C's spoof checker reads, for the data build (DataBuild/kind_spoof.py), from ICU4C's own API.
 * Decision 135. For each code point: "<code point>\t<flags>\t<scripts>" in hexadecimal and decimal:
 *   flags    bit 0 Default_Ignorable_Code_Point, 1 general category Mn, 2 Nd, 3-6 the digit value of an Nd,
 *            7 Soft_Dotted, 8-9 the combining class: 0 for 0, 1 for 230, 2 for another
 *   scripts  uscript_getScriptExtensions (UScriptCode values separated by spaces)
 */
#include <stdio.h>
#include "unicode/uchar.h"
#include "unicode/uscript.h"

int main(void) {
    for (UChar32 c = 0; c <= 0x10FFFF; c++) {
        int flags = 0;
        if (u_hasBinaryProperty(c, UCHAR_DEFAULT_IGNORABLE_CODE_POINT)) { flags |= 1; }
        int8_t type = u_charType(c);
        if (type == U_NON_SPACING_MARK) { flags |= 2; }
        if (type == U_DECIMAL_DIGIT_NUMBER) { flags |= 4 | ((int)u_getNumericValue(c) << 3); }
        if (u_hasBinaryProperty(c, UCHAR_SOFT_DOTTED)) { flags |= 0x80; }
        uint8_t ccc = u_getCombiningClass(c);
        flags |= (ccc == 0 ? 0 : ccc == 230 ? 1 : 2) << 8;
        UScriptCode scripts[64];
        UErrorCode status = U_ZERO_ERROR;
        int32_t n = uscript_getScriptExtensions(c, scripts, 64, &status);
        printf("%X\t%X\t", c, flags);
        for (int32_t i = 0; i < n; i++) { printf("%s%d", i ? " " : "", scripts[i]); }
        printf("\n");
    }
    return 0;
}
