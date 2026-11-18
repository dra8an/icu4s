// What ICU4C's converter selector gives, in the same form as "icu4s-verify converter-selector".
// Argument: a text file of UTF-8 strings between "#" (ICU4C's test/testdata/ConverterSelectorTestUTF8.txt; a byte
// order mark at the start is skipped). For each set (0: round trip, 1: with fallbacks), each set of excluded code
// points (0: none, 1: U+001E..U+0212, 2: U+003C..U+0230), each string, and each form (utf8, utf16), a line with tabs:
// the set, the excluded set, the number of the string, the form, and the names of the selected converters, of all
// available converters, with spaces.
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>
#include "unicode/ucnv.h"
#include "unicode/ucnvsel.h"
#include "unicode/uset.h"
#include "unicode/ustring.h"

static std::string names(UEnumeration *e) {
    std::string out;
    UErrorCode error = U_ZERO_ERROR;
    const char *name;
    while ((name = uenum_next(e, nullptr, &error)) != nullptr) { out += (out.empty() ? "" : " ") + std::string(name); }
    uenum_close(e);
    return out;
}

int main(int argc, char **argv) {
    std::ifstream file(argv[1], std::ios::binary);
    std::stringstream buffer;
    buffer << file.rdbuf();
    std::string text = buffer.str();
    if (text.size() >= 3 && text.compare(0, 3, "\xef\xbb\xbf") == 0) { text = text.substr(3); }
    std::vector<std::string> strings;
    size_t start = 0;
    for (;;) {
        size_t hash = text.find('#', start);
        strings.push_back(text.substr(start, hash == std::string::npos ? std::string::npos : hash - start));
        if (hash == std::string::npos) { break; }
        start = hash + 1;
    }
    for (int kind = 0; kind < 2; kind++) {
        for (int excludedID = 0; excludedID < 3; excludedID++) {
            USet *excluded = excludedID == 0 ? uset_openEmpty() : uset_open(excludedID * 30, excludedID * 30 + 500);
            UErrorCode error = U_ZERO_ERROR;
            UConverterSelector *selector = ucnvsel_open(nullptr, 0, excluded, kind == 0 ? UCNV_ROUNDTRIP_SET : UCNV_ROUNDTRIP_AND_FALLBACK_SET, &error);
            if (U_FAILURE(error)) { std::cerr << "ucnvsel_open: " << u_errorName(error) << "\n"; return 1; }
            for (size_t i = 0; i < strings.size(); i++) {
                const std::string &s = strings[i];
                std::cout << kind << "\t" << excludedID << "\t" << i << "\tutf8\t"
                          << names(ucnvsel_selectForUTF8(selector, s.data(), (int32_t)s.size(), &error)) << "\n";
                std::vector<UChar> utf16(s.size() + 1);
                int32_t length16 = 0;
                u_strFromUTF8(utf16.data(), (int32_t)utf16.size(), &length16, s.data(), (int32_t)s.size(), &error);
                std::cout << kind << "\t" << excludedID << "\t" << i << "\tutf16\t"
                          << names(ucnvsel_selectForString(selector, utf16.data(), length16, &error)) << "\n";
            }
            ucnvsel_close(selector);
            uset_close(excluded);
        }
    }
    return 0;
}
