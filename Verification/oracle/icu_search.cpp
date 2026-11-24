// Prints what ICU4C's string search (usearch with a collator, its default attributes: no overlap, no canonical
// match, standard element comparison) finds, in the same form as "icu4s-verify search" (decision 169): for each locale
// (standard input, one on each line), each set of options (primary, secondary, tertiary, shifted: primary with
// alternate shifted) and each case of the file of the argument ("pattern<tab>text" on each line), the first match, the
// last match and every match in order (usearch_next), each "start-limit" in UTF-16 code units, "none" when there is none.
// Each line of the output: locale, options, the number of the case, first, last, all (separated by ",").

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/ucol.h"
#include "unicode/uloc.h"
#include "unicode/usearch.h"
#include "unicode/ustring.h"

static std::u16string utf16(const std::string &s) {
    std::u16string out(s.size() * 2 + 2, u'\0');
    int32_t length = 0;
    UErrorCode status = U_ZERO_ERROR;
    u_strFromUTF8(reinterpret_cast<UChar *>(&out[0]), (int32_t)out.size(), &length, s.c_str(), (int32_t)s.size(), &status);
    out.resize(length);
    return out;
}

static std::string span(UStringSearch *search, int32_t start) {
    if (start == USEARCH_DONE) { return "none"; }
    return std::to_string(start) + "-" + std::to_string(start + usearch_getMatchedLength(search));
}

int main(int argc, char **argv) {
    std::vector<std::pair<std::u16string, std::u16string>> cases;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty() || line[0] == '#') { continue; }
        size_t tab = line.find('\t');
        cases.push_back({utf16(line.substr(0, tab)), utf16(line.substr(tab + 1))});
    }
    const char *names[] = {"primary", "secondary", "tertiary", "shifted", "identical"};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        char icu[256];
        UErrorCode tagStatus = U_ZERO_ERROR;
        uloc_forLanguageTag(locale, icu, sizeof(icu), nullptr, &tagStatus);
        std::string name = strcmp(locale, "und") == 0 ? "root" : icu;
        for (int o = 0; o < 5; o++) {
            for (size_t c = 0; c < cases.size(); c++) {
                UErrorCode status = U_ZERO_ERROR;
                UCollator *collator = ucol_open(name.c_str(), &status);
                ucol_setStrength(collator, o == 1 ? UCOL_SECONDARY : o == 2 ? UCOL_TERTIARY : o == 4 ? UCOL_IDENTICAL : UCOL_PRIMARY);
                if (o == 3) { ucol_setAttribute(collator, UCOL_ALTERNATE_HANDLING, UCOL_SHIFTED, &status); }
                const std::u16string &pattern = cases[c].first, &text = cases[c].second;
                UStringSearch *search = usearch_openFromCollator(reinterpret_cast<const UChar *>(pattern.data()), (int32_t)pattern.size(),
                    reinterpret_cast<const UChar *>(text.data()), (int32_t)text.size(), collator, nullptr, &status);
                if (U_FAILURE(status)) {
                    printf("%s\t%s\t%zu\tERROR %s\n", locale, names[o], c + 1, u_errorName(status));
                    ucol_close(collator);
                    continue;
                }
                std::string first = span(search, usearch_first(search, &status));
                std::string last = span(search, usearch_last(search, &status));
                std::string all;
                for (int32_t at = usearch_first(search, &status); at != USEARCH_DONE && U_SUCCESS(status); at = usearch_next(search, &status)) {
                    all += (all.empty() ? "" : ",") + span(search, at);
                }
                printf("%s\t%s\t%zu\t%s\t%s\t%s\n", locale, names[o], c + 1, first.c_str(), last.c_str(), all.empty() ? "none" : all.c_str());
                usearch_close(search);
                ucol_close(collator);
            }
        }
    }
    return 0;
}
