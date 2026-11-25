// Prints dates in time zones as ICU4C formats them, in the same form as "icu4s-verify zones".
// Arguments: the pattern, a file with one zone identifier on each line, then the points in time
// (seconds from 1 January 1970 UTC). Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, zone, the pattern, seconds, the text. The calendar is Gregorian.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/udat.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    UnicodeString pattern = UnicodeString::fromUTF8(argv[1]);
    std::vector<std::string> zones;
    std::ifstream file(argv[2]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { zones.push_back(line); } }
    std::vector<double> instants;
    for (int a = 3; a < argc; a++) { instants.push_back(atof(argv[a])); }
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        icuLocale += "@calendar=gregorian";
        for (const std::string &zone : zones) {
            UnicodeString zoneName = UnicodeString::fromUTF8(zone);
            UErrorCode status = U_ZERO_ERROR;
            UDateFormat *format = udat_open(UDAT_PATTERN, UDAT_PATTERN, icuLocale.c_str(), zoneName.getBuffer(), zoneName.length(),
                                            pattern.getBuffer(), pattern.length(), &status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
            for (double seconds : instants) {
                // A text longer than the buffer (the 20 forms in a script outside the first plane, such as Adlam, has 2
                // UTF-16 units a letter) is formatted again into a buffer of its length: reading past the buffer gave
                // broken texts (found 2026-11-25 by the zone monkey).
                std::vector<UChar> buffer(512);
                status = U_ZERO_ERROR;
                int32_t length = udat_format(format, seconds * 1000.0, buffer.data(), static_cast<int32_t>(buffer.size()), nullptr, &status);
                if (status == U_BUFFER_OVERFLOW_ERROR) {
                    buffer.resize(length + 1);
                    status = U_ZERO_ERROR;
                    length = udat_format(format, seconds * 1000.0, buffer.data(), static_cast<int32_t>(buffer.size()), nullptr, &status);
                }
                std::string utf8;
                UnicodeString(buffer.data(), length).toUTF8String(utf8);
                printf("%s\t%s\t%s\t%.0f\t%s\n", locale, zone.c_str(), argv[1], seconds, utf8.c_str());
            }
            udat_close(format);
        }
    }
    return 0;
}
