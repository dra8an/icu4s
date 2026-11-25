// Prints the full and long time styles (the ones with a time zone) as ICU4C formats them, alone and with each date
// style, in the same form as "icu4s-verify format-zones".
// Arguments: the calendar, a file with one zone identifier on each line, then the points in time (seconds from
// 1 January 1970 UTC). Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, zone, styles, seconds, the text. Styles: "t0" the full time, "t1" the long
// time, "d2t0" the medium date with the full time.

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
    const char *calendar = argv[1];
    std::vector<std::string> zones;
    std::ifstream file(argv[2]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { zones.push_back(line); } }
    std::vector<double> instants;
    for (int a = 3; a < argc; a++) { instants.push_back(atof(argv[a])); }
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        icuLocale += std::string("@calendar=") + calendar;
        std::string out;
        for (const std::string &zone : zones) {
            UnicodeString zoneName = UnicodeString::fromUTF8(zone);
            for (int date = -1; date <= 3; date++) {
                for (int time = 0; time <= 1; time++) {
                    UErrorCode status = U_ZERO_ERROR;
                    UDateFormat *format = udat_open(static_cast<UDateFormatStyle>(time), static_cast<UDateFormatStyle>(date), icuLocale.c_str(),
                                                    zoneName.getBuffer(), zoneName.length(), nullptr, 0, &status);
                    if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
                    std::string styles = (date >= 0 ? "d" + std::to_string(date) : "") + "t" + std::to_string(time);
                    for (double seconds : instants) {
                        UChar buffer[512];
                        status = U_ZERO_ERROR;
                        int32_t length = udat_format(format, seconds * 1000.0, buffer, 512, nullptr, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
                        std::string utf8;
                        UnicodeString(buffer, length).toUTF8String(utf8);
                        char seconds_text[32];
                        snprintf(seconds_text, sizeof seconds_text, "%.0f", seconds);
                        out += std::string(locale) + "\t" + zone + "\t" + styles + "\t" + seconds_text + "\t" + utf8 + "\n";
                    }
                    udat_close(format);
                }
            }
        }
        fputs(out.c_str(), stdout);
    }
    return 0;
}
