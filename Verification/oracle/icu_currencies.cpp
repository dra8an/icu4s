// Prints the symbols and the names of currencies as ICU4C has them, in the same form as "icu4s-verify currencies".
// Argument: a file with one currency code on each line.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, currency, what ("symbol", "narrow", "formal", "variant", "name", or a plural
// form "zero" to "other"), the text.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/ucurr.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    std::vector<std::string> codes;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { codes.push_back(line); } }
    const char *names[] = {"symbol", "narrow", "formal", "variant", "name"};
    const UCurrNameStyle styles[] = {UCURR_SYMBOL_NAME, UCURR_NARROW_SYMBOL_NAME, UCURR_FORMAL_SYMBOL_NAME, UCURR_VARIANT_SYMBOL_NAME, UCURR_LONG_NAME};
    const char *plurals[] = {"zero", "one", "two", "few", "many", "other"};
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        for (const std::string &code : codes) {
            UnicodeString iso = UnicodeString::fromUTF8(code);
            for (int i = 0; i < 11; i++) {
                UErrorCode status = U_ZERO_ERROR;
                int32_t length = 0;
                const UChar *text = i < 5 ? ucurr_getName(iso.getTerminatedBuffer(), name.c_str(), styles[i], nullptr, &length, &status)
                                          : ucurr_getPluralName(iso.getTerminatedBuffer(), name.c_str(), nullptr, plurals[i - 5], &length, &status);
                std::string utf8;
                UnicodeString(text, length).toUTF8String(utf8);
                printf("%s\t%s\t%s\t%s\n", locale, code.c_str(), i < 5 ? names[i] : plurals[i - 5], utf8.c_str());
            }
        }
    }
    return 0;
}
