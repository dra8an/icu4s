// Prints lists as ICU4C's ListFormatter writes them, in the same form as "icu4s-verify lists": the 9 styles (and, or,
// unit, each wide, short, narrow) for each case.
// Argument: a file with one case on each line: items separated by "|", or "(none)" for no items.
// Standard input: one locale on each line. Each line of the output: locale, style, the number of the case, the text.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/listformatter.h"

using namespace icu;

int main(int argc, char **argv) {
    std::vector<std::vector<UnicodeString>> cases;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty()) { continue; }
        std::vector<UnicodeString> items;
        if (line != "(none)") {
            size_t at = 0;
            for (;;) {
                size_t bar = line.find('|', at);
                items.push_back(UnicodeString::fromUTF8(line.substr(at, bar == std::string::npos ? std::string::npos : bar - at)));
                if (bar == std::string::npos) { break; }
                at = bar + 1;
            }
        }
        cases.push_back(items);
    }
    const char *names[] = {"standard", "standard-short", "standard-narrow", "or", "or-short", "or-narrow", "unit", "unit-short", "unit-narrow"};
    const UListFormatterType types[] = {ULISTFMT_TYPE_AND, ULISTFMT_TYPE_OR, ULISTFMT_TYPE_UNITS};
    const UListFormatterWidth widths[] = {ULISTFMT_WIDTH_WIDE, ULISTFMT_WIDTH_SHORT, ULISTFMT_WIDTH_NARROW};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (int s = 0; s < 9; s++) {
            UErrorCode status = U_ZERO_ERROR;
            std::unique_ptr<ListFormatter> formatter(ListFormatter::createInstance(icuLocale, types[s / 3], widths[s % 3], status));
            for (size_t c = 0; c < cases.size(); c++) {
                UErrorCode local = status;
                UnicodeString out;
                if (U_SUCCESS(local)) { formatter->format(cases[c].data(), (int32_t)cases[c].size(), out, local); }
                std::string utf8;
                out.toUTF8String(utf8);
                printf("%s\t%s\t%zu\t%s\n", locale, names[s], c + 1, U_SUCCESS(local) ? utf8.c_str() : "ERROR");
            }
        }
    }
    return 0;
}
