// Prints what ICU4C's UnicodeSet makes of patterns, in the same form as "icu4s-verify unicodeset": for each pattern (one
// on each line of standard input), "<number>\t<result>": "error", or the pattern that ICU4C generates for the set
// (toPattern of a copy that has no stored pattern), the ranges and the strings (as hexadecimal code points).

#include <cstdio>
#include <cstring>
#include <string>

#include "unicode/uset.h"
#include "unicode/ustring.h"
#include "unicode/utf16.h"

int main() {
    static char line[65536];
    int number = 0;
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        line[strcspn(line, "\n")] = 0;
        static UChar pattern[65536];
        int32_t length = 0;
        UErrorCode status = U_ZERO_ERROR;
        u_strFromUTF8(pattern, 65536, &length, line, (int32_t)strlen(line), &status);
        USet *set = uset_openPattern(pattern, length, &status);
        if (U_FAILURE(status)) { printf("%d\terror\n", number); uset_close(set); continue; }
        USet *copy = uset_openEmpty();
        uset_addAll(copy, set);
        static UChar out[1 << 20];
        int32_t outLength = uset_toPattern(copy, out, 1 << 20, false, &status);
        static char utf8[1 << 22];
        int32_t utf8Length = 0;
        UErrorCode s2 = U_ZERO_ERROR;
        u_strToUTF8(utf8, 1 << 22, &utf8Length, out, outLength, &s2);
        std::string ranges, strings;
        int32_t items = uset_getItemCount(set), rangeCount = uset_getRangeCount(set);
        for (int32_t i = 0; i < items; i++) {
            UChar32 start, end;
            UChar string[1024];
            int32_t n = uset_getItem(set, i, &start, &end, string, 1024, &status);
            char b[64];
            if (i < rangeCount) {
                snprintf(b, sizeof(b), "%s%X-%X", ranges.empty() ? "" : ",", start, end);
                ranges += b;
            } else {
                // A string: its code points in hexadecimal, separated by spaces; "{}" for the empty string.
                std::string one;
                for (int32_t k = 0; k < n;) { UChar32 c; U16_NEXT(string, k, n, c); snprintf(b, sizeof(b), "%s%X", one.empty() ? "" : " ", c); one += b; }
                strings += (i > rangeCount ? "," : "") + (one.empty() ? std::string("{}") : one);
            }
        }
        printf("%d\t%s|%s|%s\n", number, U_SUCCESS(s2) ? utf8 : "?", ranges.c_str(), strings.c_str());
        uset_close(copy);
        uset_close(set);
    }
    return 0;
}
