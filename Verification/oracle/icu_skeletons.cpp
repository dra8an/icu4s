// Prints the best pattern of ICU4C for skeletons, in the same form as "icu4s-verify skeletons".
// Arguments: the calendar, a file with one skeleton on each line.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, calendar, skeleton, the pattern.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/udatpg.h"
#include "unicode/uloc.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    const char *calendar = argv[1];
    std::vector<std::string> skeletons;
    std::ifstream file(argv[2]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { skeletons.push_back(line); } }
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        // An identifier with keywords ("en-u-hc-h23") is read as BCP 47; the calendar of the argument replaces a keyword ca.
        char converted[256];
        UErrorCode convertStatus = U_ZERO_ERROR;
        if (strstr(locale, "-u-") != nullptr) {
            uloc_forLanguageTag(locale, converted, sizeof converted, nullptr, &convertStatus);
        } else {
            std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
            for (char &c : name) { if (c == '-') { c = '_'; } }
            snprintf(converted, sizeof converted, "%s", name.c_str());
        }
        uloc_setKeywordValue("calendar", calendar, converted, sizeof converted, &convertStatus);
        std::string icuLocale = converted;
        UErrorCode status = U_ZERO_ERROR;
        UDateTimePatternGenerator *generator = udatpg_open(icuLocale.c_str(), &status);
        if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
        for (const std::string &skeleton : skeletons) {
            UnicodeString text = UnicodeString::fromUTF8(skeleton);
            UChar buffer[512];
            status = U_ZERO_ERROR;
            int32_t length = udatpg_getBestPattern(generator, text.getBuffer(), text.length(), buffer, 512, &status);
            std::string utf8;
            UnicodeString(buffer, length).toUTF8String(utf8);
            printf("%s\t%s\t%s\t%s\n", locale, calendar, skeleton.c_str(), utf8.c_str());
        }
        udatpg_close(generator);
    }
    return 0;
}
