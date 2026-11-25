// Prints the dates that ICU4C formats, in the same form as "icu4s-verify format".
// Arguments: --context=begin, list or alone (optional: the capitalization), the calendar, then the points in time, as
// seconds from 1 January 1970 UTC.
// Standard input: one locale on each line (BCP 47, root is "und"). An identifier with keywords ("th-u-nu-thai") is
// read as BCP 47; the calendar of the argument replaces a keyword ca, as in icu4s (decision 71).
// Each line of the output: locale, calendar, styles, seconds, the text. The time zone is UTC.
// Styles: "d0" is the full date, "d3" the short date, "t2" the medium time, "d1t3" the long date with the short time.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "unicode/udat.h"
#include "unicode/udisplaycontext.h"
#include "unicode/uloc.h"
#include "unicode/unistr.h"
#include "unicode/ustring.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    int first = 1;
    UDisplayContext context = UDISPCTX_CAPITALIZATION_NONE;
    if (strncmp(argv[1], "--context=", 10) == 0) {
        const char *name = argv[1] + 10;
        context = strcmp(name, "begin") == 0 ? UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE
                : strcmp(name, "list") == 0 ? UDISPCTX_CAPITALIZATION_FOR_UI_LIST_OR_MENU : UDISPCTX_CAPITALIZATION_FOR_STANDALONE;
        first = 2;
    }
    const char *calendar = argv[first];
    std::vector<double> instants;
    for (int a = first + 1; a < argc; a++) { instants.push_back(atof(argv[a])); }
    // The time styles with a time zone (0 full, 1 long) come with the time zones.
    const int timeStyles[] = {2, 3};
    static const UChar utc[] = u"Etc/UTC";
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
        uloc_setKeywordValue("calendar", calendar, converted, sizeof converted, &convertStatus);
        std::string icuLocale = converted;
        for (int date = -1; date <= 3; date++) {
            for (int t = -1; t < 2; t++) {
                int time = t < 0 ? -1 : timeStyles[t];
                if (date < 0 && time < 0) { continue; }
                UErrorCode status = U_ZERO_ERROR;
                UDateFormat *format = udat_open(static_cast<UDateFormatStyle>(time), static_cast<UDateFormatStyle>(date), icuLocale.c_str(), utc, -1, nullptr, 0, &status);
                if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
                udat_setContext(format, context, &status);
                std::string styles = (date >= 0 ? "d" + std::to_string(date) : "") + (time >= 0 ? "t" + std::to_string(time) : "");
                for (double seconds : instants) {
                    UChar buffer[512];
                    status = U_ZERO_ERROR;
                    int32_t length = udat_format(format, seconds * 1000.0, buffer, 512, nullptr, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
                    std::string utf8;
                    UnicodeString(buffer, length).toUTF8String(utf8);
                    printf("%s\t%s\t%s\t%.0f\t%s\n", locale, calendar, styles.c_str(), seconds, utf8.c_str());
                }
                udat_close(format);
            }
        }
    }
    return 0;
}
