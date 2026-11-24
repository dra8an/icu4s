// Exports ICU4C's character names for the data build (DataBuild/kind_names.py; decision 177): for each code point that has
// a name or an alias, "cp<TAB>name<TAB>alias" (u_charName with U_UNICODE_CHAR_NAME and U_CHAR_NAME_ALIAS; hexadecimal
// code point; an empty field when there is none). The extended names ("<control-0009>") are made by the reader; for a
// code point with no name whose label is not one the reader makes (an assigned code point with no name in ICU4C's data:
// "<other letter-18E00>"), "cp<TAB><TAB><TAB>label" with the label's category.
#include <stdio.h>
#include <string.h>
#include "unicode/uchar.h"

int main(void) {
    char name[256], alias[256];
    for (UChar32 c = 0; c <= 0x10FFFF; c++) {
        UErrorCode a = U_ZERO_ERROR, b = U_ZERO_ERROR;
        int32_t n = u_charName(c, U_UNICODE_CHAR_NAME, name, sizeof(name), &a);
        int32_t m = u_charName(c, U_CHAR_NAME_ALIAS, alias, sizeof(alias), &b);
        if (U_FAILURE(a)) { n = 0; }
        if (U_FAILURE(b)) { m = 0; }
        if (n > 0 || m > 0) {
            printf("%X\t%.*s\t%.*s\n", c, n, name, m, alias);
        } else {
            int8_t type = u_charType(c);
            if (type != U_UNASSIGNED && type != U_CONTROL_CHAR && type != U_PRIVATE_USE_CHAR && type != U_SURROGATE) {
                UErrorCode e = U_ZERO_ERROR;
                int32_t x = u_charName(c, U_EXTENDED_CHAR_NAME, name, sizeof(name), &e);
                const char *dash = x > 0 ? strrchr(name, '-') : NULL;
                if (dash != NULL) { printf("%X\t\t\t%.*s\n", c, (int)(dash - name - 1), name + 1); }
            }
        }
    }
    return 0;
}
