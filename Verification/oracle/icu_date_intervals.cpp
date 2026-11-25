// Prints date intervals of ICU4C (udtitvfmt_open, udtitvfmt_format), in the same form as "icu4s-verify intervals".
// Arguments: the calendar, the time zone, then the skeletons; a skeleton that starts with "^" is formatted with the
// capital at the start of a sentence. Standard input: one locale on each line. For each skeleton and each pair of
// points in time below (each with another greatest difference): locale, skeleton, the number of the pair, text.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include "unicode/udateintervalformat.h"
#include "unicode/udisplaycontext.h"
#include "unicode/unistr.h"

using namespace icu;

// Milliseconds from 1970. 2007-01-10 10:10:10.123 UTC, and points that differ from it from the millisecond to the era.
static const double BASE = 1168423810123.0, HOUR = 3600000.0, DAY = 86400000.0;
static const double PAIRS[][2] = {
    {BASE, BASE}, {BASE, BASE + 400}, {BASE, BASE + 5000}, {BASE, BASE + 600000}, {BASE, BASE + 3 * HOUR},
    {BASE, BASE + 12 * HOUR}, {BASE, BASE + 3 * DAY}, {BASE, BASE + 40 * DAY}, {BASE, BASE + 400 * DAY},
    {-62198755200000.0, BASE}, {BASE + 40 * DAY, BASE},
};

int main(int argc, char **argv) {
    std::string calendar = argv[1];
    UnicodeString zone = UnicodeString::fromUTF8(argv[2]);
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        icuLocale += "@calendar=" + calendar;
        std::string out;
        for (int a = 3; a < argc; a++) {
            bool cap = argv[a][0] == '^';
            UnicodeString skeleton = UnicodeString::fromUTF8(argv[a] + (cap ? 1 : 0));
            UErrorCode status = U_ZERO_ERROR;
            UDateIntervalFormat *format = udtitvfmt_open(icuLocale.c_str(), skeleton.getBuffer(), skeleton.length(),
                                                         zone.getBuffer(), zone.length(), &status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s %s: %s\n", locale, argv[a], u_errorName(status)); return 1; }
            if (cap) { udtitvfmt_setContext(format, UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE, &status); }
            for (size_t p = 0; p < sizeof(PAIRS) / sizeof(PAIRS[0]); p++) {
                UChar buffer[512];
                status = U_ZERO_ERROR;
                int32_t length = udtitvfmt_format(format, PAIRS[p][0], PAIRS[p][1], buffer, 512, nullptr, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
                std::string utf8;
                if (U_FAILURE(status)) { utf8 = std::string("error ") + u_errorName(status); }
                else { UnicodeString(buffer, length).toUTF8String(utf8); }
                out += std::string(locale) + "\t" + argv[a] + "\t" + std::to_string(p) + "\t" + utf8 + "\n";
            }
            udtitvfmt_close(format);
        }
        fputs(out.c_str(), stdout);
    }
    return 0;
}
