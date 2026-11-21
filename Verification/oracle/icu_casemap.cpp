// Prints texts in lower case, upper case, title case and folded, as ICU4C's u_strToLower, u_strToUpper, u_strToTitle (with
// the word break iterator of the locale) and u_strFoldCase (default and Turkic) give them, in the same form as
// "icu4s-verify casemap". Argument: a file of texts, one on each line, or "all": every code point alone (in root).
// Standard input: one locale on each line. Each line of the output: locale, form, the number of the text (or the code point),
// the result as code points in hexadecimal.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/uchar.h"
#include "unicode/ustring.h"
#include "unicode/utf16.h"

static std::string hex(const UChar *s, int32_t length) {
    std::string out;
    char buffer[16];
    for (int32_t i = 0; i < length;) {
        UChar32 c;
        U16_NEXT(s, i, length, c);
        snprintf(buffer, sizeof(buffer), out.empty() ? "%X" : " %X", c);
        out += buffer;
    }
    return out;
}

static void line(const char *locale, const std::string &key, const UChar *src, int32_t length) {
    static UChar dest[4096];
    const char *forms[] = {"lower", "upper", "title", "fold", "foldTurkic"};
    for (int f = 0; f < 5; f++) {
        UErrorCode status = U_ZERO_ERROR;
        int32_t n = 0;
        switch (f) {
        case 0: n = u_strToLower(dest, 4096, src, length, locale, &status); break;
        case 1: n = u_strToUpper(dest, 4096, src, length, locale, &status); break;
        case 2: n = u_strToTitle(dest, 4096, src, length, nullptr, locale, &status); break;
        case 3: n = u_strFoldCase(dest, 4096, src, length, U_FOLD_CASE_DEFAULT, &status); break;
        default: n = u_strFoldCase(dest, 4096, src, length, U_FOLD_CASE_EXCLUDE_SPECIAL_I, &status); break;
        }
        printf("%s\t%s\t%s\t%s\n", locale, forms[f], key.c_str(), U_SUCCESS(status) ? hex(dest, n).c_str() : "ERROR");
    }
}

int main(int argc, char **argv) {
    bool all = strcmp(argv[1], "all") == 0;
    std::vector<std::u16string> texts;
    if (!all) {
        std::ifstream file(argv[1]);
        for (std::string text; std::getline(file, text);) {
            if (text.empty()) { continue; }
            std::u16string units;
            UChar buffer[4096];
            int32_t length = 0;
            UErrorCode status = U_ZERO_ERROR;
            u_strFromUTF8(buffer, 4096, &length, text.c_str(), (int32_t)text.size(), &status);
            texts.push_back(std::u16string(reinterpret_cast<char16_t *>(buffer), length));
        }
    }
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        if (all) {
            for (UChar32 c = 0; c <= 0x10FFFF; c++) {
                if (c >= 0xD800 && c <= 0xDFFF) { continue; }
                UChar s[2];
                int32_t length = 0;
                U16_APPEND_UNSAFE(s, length, c);
                char key[16];
                snprintf(key, sizeof(key), "%X", c);
                line(locale, key, s, length);
            }
        } else {
            for (size_t t = 0; t < texts.size(); t++) {
                line(locale, std::to_string(t + 1), reinterpret_cast<const UChar *>(texts[t].data()), (int32_t)texts[t].size());
            }
        }
    }
    return 0;
}
