// Prints lists as ICU4C's ListFormatter writes them, in the same form as "icu4s-verify lists": the 9 styles (and, or,
// unit, each wide, short, narrow) for each case.
// Argument: a file with one case on each line: items separated by "|", or "(none)" for no items.
// Standard input: one locale on each line. Each line of the output: locale, style, the number of the case, the text.
// With a second argument "parts" (decision 167): then a tab and the element fields of FormattedList, "start-limit" in
// UTF-16 code units, separated by ",".

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/listformatter.h"

using namespace icu;

int main(int argc, char **argv) {
    const bool parts = argc > 2 && strcmp(argv[2], "parts") == 0;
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
                std::string spans;
                if (U_SUCCESS(local) && parts) {
                    FormattedList formatted = formatter->formatStringsToValue(cases[c].data(), (int32_t)cases[c].size(), local);
                    out = formatted.toString(local);
                    ConstrainedFieldPosition position;
                    position.constrainField(UFIELD_CATEGORY_LIST, ULISTFMT_ELEMENT_FIELD);
                    while (U_SUCCESS(local) && formatted.nextPosition(position, local)) {
                        spans += (spans.empty() ? "" : ",") + std::to_string(position.getStart()) + "-" + std::to_string(position.getLimit());
                    }
                } else if (U_SUCCESS(local)) {
                    formatter->format(cases[c].data(), (int32_t)cases[c].size(), out, local);
                }
                std::string utf8;
                out.toUTF8String(utf8);
                if (parts) {
                    printf("%s\t%s\t%zu\t%s\t%s\n", locale, names[s], c + 1, U_SUCCESS(local) ? utf8.c_str() : "ERROR", spans.c_str());
                } else {
                    printf("%s\t%s\t%zu\t%s\n", locale, names[s], c + 1, U_SUCCESS(local) ? utf8.c_str() : "ERROR");
                }
            }
        }
    }
    return 0;
}
