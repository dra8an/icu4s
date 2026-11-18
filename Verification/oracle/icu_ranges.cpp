// Prints ranges of numbers as ICU4C's NumberRangeFormatter writes them (unumrf), in the same form as
// "icu4s-verify ranges". Arguments: a file with one number skeleton on each line, a file with one pair of numbers on
// each line ("1 5", formatted as doubles: the C function for decimal texts compares the 2 pointers, not the numbers). Standard input: one locale on each line (BCP 47, root is "und").
// For each skeleton, each collapse (auto, none, unit, all), each identity fallback (single, approxOrSingle, approx,
// range) and each pair: locale, skeleton, collapse, fallback, the pair, the text. "ERROR" for a skeleton with an error.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>
#include "unicode/unumberrangeformatter.h"
#include "unicode/unistr.h"
#include "unicode/uloc.h"

using namespace icu;

static std::vector<std::string> lines(const char *path) {
    std::ifstream file(path);
    std::vector<std::string> result;
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { result.push_back(line); } }
    return result;
}

int main(int argc, char **argv) {
    std::vector<std::string> skeletons = lines(argv[1]), pairs = lines(argv[2]);
    const UNumberRangeCollapse collapses[] = {UNUM_RANGE_COLLAPSE_AUTO, UNUM_RANGE_COLLAPSE_NONE, UNUM_RANGE_COLLAPSE_UNIT, UNUM_RANGE_COLLAPSE_ALL};
    const char *collapseNames[] = {"auto", "none", "unit", "all"};
    const UNumberRangeIdentityFallback fallbacks[] = {UNUM_IDENTITY_FALLBACK_SINGLE_VALUE, UNUM_IDENTITY_FALLBACK_APPROXIMATELY_OR_SINGLE_VALUE,
                                                      UNUM_IDENTITY_FALLBACK_APPROXIMATELY, UNUM_IDENTITY_FALLBACK_RANGE};
    const char *fallbackNames[] = {"single", "approxOrSingle", "approx", "range"};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        char converted[256];
        UErrorCode convertStatus = U_ZERO_ERROR;
        if (strstr(locale, "-u-") != nullptr) {
            uloc_forLanguageTag(locale, converted, sizeof converted, nullptr, &convertStatus);
        } else {
            std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
            for (char &c : name) { if (c == '-') { c = '_'; } }
            snprintf(converted, sizeof converted, "%s", name.c_str());
        }
        std::string out;
        for (const std::string &skeleton : skeletons) {
            UnicodeString text = UnicodeString::fromUTF8(skeleton);
            for (int c = 0; c < 4; c++) {
                for (int f = 0; f < 4; f++) {
                    UErrorCode status = U_ZERO_ERROR;
                    UNumberRangeFormatter *formatter = unumrf_openForSkeletonWithCollapseAndIdentityFallback(
                        text.getBuffer(), text.length(), collapses[c], fallbacks[f], converted, nullptr, &status);
                    UFormattedNumberRange *result = unumrf_openResult(&status);
                    for (const std::string &pair : pairs) {
                        std::string first = pair.substr(0, pair.find(' ')), second = pair.substr(pair.find(' ') + 1);
                        std::string utf8 = "ERROR";
                        UErrorCode formatStatus = status;
                        if (U_SUCCESS(formatStatus)) {
                            unumrf_formatDoubleRange(formatter, atof(first.c_str()), atof(second.c_str()), result, &formatStatus);
                            int32_t length = 0;
                            const UChar *chars = ufmtval_getString(unumrf_resultAsValue(result, &formatStatus), &length, &formatStatus);
                            if (U_SUCCESS(formatStatus)) { utf8.clear(); UnicodeString(chars, length).toUTF8String(utf8); }
                        }
                        out += std::string(locale) + "\t" + skeleton + "\t" + collapseNames[c] + "\t" + fallbackNames[f] + "\t" + pair + "\t" + utf8 + "\n";
                    }
                    unumrf_closeResult(result);
                    unumrf_close(formatter);
                }
            }
        }
        fputs(out.c_str(), stdout);
    }
    return 0;
}
