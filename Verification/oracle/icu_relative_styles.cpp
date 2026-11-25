// Prints dates in the relative date styles of ICU4C (udat_open with UDAT_FULL_RELATIVE ... UDAT_SHORT_RELATIVE), in
// the same form as "icu4s-verify relative-styles". Argument: "now" in seconds from 1970 (UTC); ICU4C takes its clock,
// so the oracle stops if the day of its clock is not the day of "now". Standard input: one locale on each line.
// For each date style, time style (none, medium, short), each capitalization (none, "cap" at the start of a sentence,
// "list" in a list or menu, "alone"),
// and each day from 3 days before today to 3 days after it (at 10:30 UTC): locale, styles, day, text. The zone is UTC,
// the calendar Gregorian.
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include "unicode/ucal.h"
#include "unicode/udat.h"
#include "unicode/udisplaycontext.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    double now = atof(argv[1]);
    if (std::floor(ucal_getNow() / 86400000.0) != std::floor(now / 86400.0)) { fprintf(stderr, "the day of the clock is not the day of now\n"); return 1; }
    double today = std::floor(now / 86400.0) * 86400.0;
    static char locale[256];
    const int timeStyles[] = {-1, 2, 3};
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        icuLocale += "@calendar=gregorian";
        std::string out;
        for (int date = 0; date < 4; date++) {
            for (int time : timeStyles) {
                for (int cap = 0; cap < 4; cap++) {
                    UErrorCode status = U_ZERO_ERROR;
                    UDateFormat *format = udat_open(static_cast<UDateFormatStyle>(time), static_cast<UDateFormatStyle>(date | UDAT_RELATIVE),
                                                    icuLocale.c_str(), u"UTC", -1, nullptr, 0, &status);
                    if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); return 1; }
                    const UDisplayContext contexts[] = {UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE,
                                                        UDISPCTX_CAPITALIZATION_FOR_UI_LIST_OR_MENU, UDISPCTX_CAPITALIZATION_FOR_STANDALONE};
                    udat_setContext(format, contexts[cap], &status);
                    for (int day = -3; day <= 3; day++) {
                        UChar buffer[256];
                        status = U_ZERO_ERROR;
                        int32_t length = udat_format(format, (today + day * 86400.0 + 37800.0) * 1000.0, buffer, 256, nullptr, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
                        std::string utf8;
                        UnicodeString(buffer, length).toUTF8String(utf8);
                        char styles[32];
                        const char *names[] = {"", " cap", " list", " alone"};
                        snprintf(styles, sizeof styles, "d%d%s%s", date, time < 0 ? "" : ("t" + std::to_string(time)).c_str(), names[cap]);
                        out += std::string(locale) + "\t" + styles + "\t" + std::to_string(day) + "\t" + utf8 + "\n";
                    }
                    udat_close(format);
                }
            }
        }
        fputs(out.c_str(), stdout);
    }
    return 0;
}
