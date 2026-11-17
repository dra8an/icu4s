// Prints the currency of the region of each locale, as ICU4C gives it (ucurr_forLocale),
// in the same form as "icu4s-verify regioncurrency".
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, "currency", the 3 letters, or "-" for a locale with no currency.

#include <cstdio>
#include <cstring>
#include <string>

#include "unicode/ucurr.h"
#include "unicode/unistr.h"

using namespace icu;

int main() {
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        UChar code[8] = {0};
        UErrorCode status = U_ZERO_ERROR;
        int32_t length = ucurr_forLocale(name.c_str(), code, 8, &status);
        std::string utf8 = "-";
        if (U_SUCCESS(status) && length == 3) { utf8.clear(); UnicodeString(code, 3).toUTF8String(utf8); }
        printf("%s\tcurrency\t%s\n", locale, utf8.c_str());
    }
    return 0;
}
