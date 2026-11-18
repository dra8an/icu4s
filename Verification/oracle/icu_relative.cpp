// Prints relative dates as ICU4C's RelativeDateTimeFormatter writes them, in the same form as "icu4s-verify relative".
// Standard input: one locale on each line (BCP 47, root is "und"). For each style (long, short, narrow) and the
// capitalization for the start of a sentence ("cap"), lines with tabs: locale, style, what, the text ("!" for an error).
//   what: "q <quantity> <direction> <unit>"    format(quantity, UDateDirection, UDateRelativeUnit)
//         "a <direction> <unit>"               format(UDateDirection, UDateAbsoluteUnit)
//         "n <offset> <unit>"                  formatNumeric(offset, URelativeDateTimeUnit)
//         "o <offset> <unit>"                  format(offset, URelativeDateTimeUnit)
//         "c"                                  combineDateAndTime("yesterday" of the locale, "3:50")
#include <cstdio>
#include <cstring>
#include <string>
#include "unicode/reldatefmt.h"
#include "unicode/udisplaycontext.h"

using namespace icu;

int main() {
    static char locale[256];
    const double quantities[] = {0, 1, 2, 3.5, 5, 21, 1234.5};
    const double offsets[] = {-2, -1, 0, 1, 2, 5, -3.5, 1234.5};
    const char *styles[] = {"long", "short", "narrow", "cap"};
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        std::string out;
        for (int s = 0; s < 4; s++) {
            UErrorCode status = U_ZERO_ERROR;
            RelativeDateTimeFormatter formatter(Locale(icuLocale.c_str()), nullptr,
                                                s == 3 ? UDAT_STYLE_LONG : static_cast<UDateRelativeDateTimeFormatterStyle>(s),
                                                s == 3 ? UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE : UDISPCTX_CAPITALIZATION_NONE, status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); return 1; }
            auto line = [&](const std::string &what, const UnicodeString &text, UErrorCode error) {
                std::string utf8;
                text.toUTF8String(utf8);
                out += std::string(locale) + "\t" + styles[s] + "\t" + what + "\t" + (U_FAILURE(error) ? "!" : utf8) + "\n";
            };
            char what[64];
            for (double q : quantities) {
                for (int d : {UDAT_DIRECTION_LAST, UDAT_DIRECTION_NEXT}) {
                    for (int u = 0; u < UDAT_RELATIVE_UNIT_COUNT; u++) {
                        UnicodeString text;
                        status = U_ZERO_ERROR;
                        formatter.format(q, static_cast<UDateDirection>(d), static_cast<UDateRelativeUnit>(u), text, status);
                        snprintf(what, sizeof what, "q %g %d %d", q, d, u);
                        line(what, text, status);
                    }
                }
            }
            for (int d = 0; d < UDAT_DIRECTION_COUNT; d++) {
                for (int u = 0; u < UDAT_ABSOLUTE_UNIT_COUNT; u++) {
                    UnicodeString text;
                    status = U_ZERO_ERROR;
                    formatter.format(static_cast<UDateDirection>(d), static_cast<UDateAbsoluteUnit>(u), text, status);
                    snprintf(what, sizeof what, "a %d %d", d, u);
                    line(what, text, status);
                }
            }
            {
                UnicodeString yesterday, text;
                status = U_ZERO_ERROR;
                formatter.format(UDAT_DIRECTION_LAST, UDAT_ABSOLUTE_DAY, yesterday, status);
                formatter.combineDateAndTime(yesterday, UnicodeString(u"3:50"), text, status);
                line("c", text, status);
            }
            for (double o : offsets) {
                for (int u = 0; u < UDAT_REL_UNIT_COUNT; u++) {
                    UnicodeString text;
                    status = U_ZERO_ERROR;
                    formatter.formatNumeric(o, static_cast<URelativeDateTimeUnit>(u), text, status);
                    snprintf(what, sizeof what, "n %g %d", o, u);
                    line(what, text, status);
                    text.remove();
                    status = U_ZERO_ERROR;
                    formatter.format(o, static_cast<URelativeDateTimeUnit>(u), text, status);
                    snprintf(what, sizeof what, "o %g %d", o, u);
                    line(what, text, status);
                }
            }
        }
        fputs(out.c_str(), stdout);
    }
    return 0;
}
