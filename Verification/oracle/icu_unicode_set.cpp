// The Unicode sets of converters with ICU4C (ucnv_getUnicodeSet), in the same form as "icu4s-verify unicode-set".
// Standard input: one converter on each line, a tab, and 0 (UCNV_ROUNDTRIP_SET) or 1 (UCNV_ROUNDTRIP_AND_FALLBACK_SET).
// Each line of the output: the input, a tab, the ranges of code points in hex ("41-5a,61"), a tab, the strings in hex
// (UTF-16 code units of 4 digits; commas between the strings), or the input and a tab and "-" if the converter
// does not open.
#include <cstdio>
#include <iostream>
#include <string>
#include "unicode/ucnv.h"
#include "unicode/uset.h"

int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        size_t tab = line.find('\t');
        std::string name = line.substr(0, tab);
        int which = std::stoi(line.substr(tab + 1));
        UErrorCode error = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(name.c_str(), &error);
        if (U_FAILURE(error)) {
            std::cout << line << "\t-\n";
            continue;
        }
        USet *set = uset_openEmpty();
        ucnv_getUnicodeSet(converter, set, which == 0 ? UCNV_ROUNDTRIP_SET : UCNV_ROUNDTRIP_AND_FALLBACK_SET, &error);
        std::string ranges, strings;
        char buffer[32];
        for (int32_t i = 0; i < uset_getItemCount(set); i++) {
            UChar32 start, end;
            UChar text[64];
            int32_t length = uset_getItem(set, i, &start, &end, text, 64, &error);
            if (length == 0) {
                snprintf(buffer, sizeof buffer, start == end ? "%x" : "%x-%x", start, end);
                ranges += (ranges.empty() ? "" : ",") + std::string(buffer);
            } else {
                std::string s;
                for (int32_t k = 0; k < length; k++) { snprintf(buffer, sizeof buffer, "%04x", text[k]); s += buffer; }
                strings += (strings.empty() ? "" : ",") + s;
            }
        }
        std::cout << line << "\t" << ranges << "\t" << strings << "\n";
        uset_close(set);
        ucnv_close(converter);
    }
}
