// ICU4C's character names on every code point, in the same form as "icu4s-verify names" (decision 177): the code point,
// u_charName with U_UNICODE_CHAR_NAME, U_CHAR_NAME_ALIAS and U_EXTENDED_CHAR_NAME, then u_charFromName with
// U_EXTENDED_CHAR_NAME of the name, of the alias, of the extended name, and of a loose form of the name (lowercase, "_"
// for spaces): the code point found, "-" when there is none, "" when there was nothing to look up.

#include <cctype>
#include <cstdio>
#include <string>

#include "unicode/uchar.h"

static std::string lookup(const std::string &name) {
    if (name.empty()) { return ""; }
    UErrorCode status = U_ZERO_ERROR;
    UChar32 c = u_charFromName(U_EXTENDED_CHAR_NAME, name.c_str(), &status);
    if (U_FAILURE(status)) { return "-"; }
    char buffer[16];
    snprintf(buffer, sizeof(buffer), "%X", c);
    return buffer;
}

int main() {
    char name[256], alias[256], extended[256];
    for (UChar32 c = 0; c <= 0x10FFFF; c++) {
        UErrorCode a = U_ZERO_ERROR, b = U_ZERO_ERROR, e = U_ZERO_ERROR;
        int32_t n = u_charName(c, U_UNICODE_CHAR_NAME, name, sizeof(name), &a);
        int32_t m = u_charName(c, U_CHAR_NAME_ALIAS, alias, sizeof(alias), &b);
        int32_t x = u_charName(c, U_EXTENDED_CHAR_NAME, extended, sizeof(extended), &e);
        std::string sn(name, U_SUCCESS(a) ? n : 0), sa(alias, U_SUCCESS(b) ? m : 0), sx(extended, U_SUCCESS(e) ? x : 0);
        std::string loose = sn;
        for (char &ch : loose) { ch = ch == ' ' ? '_' : (char)tolower((unsigned char)ch); }
        printf("%X\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", c, sn.c_str(), sa.c_str(), sx.c_str(), lookup(sn).c_str(), lookup(sa).c_str(),
               lookup(sx).c_str(), lookup(loose).c_str());
    }
    return 0;
}
