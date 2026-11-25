// Prints the dates that ICU4C formats with a pattern, in the same form as "icu4s-verify pattern".
// Arguments: --context=begin, list or alone (optional: the capitalization), the calendar, the pattern, then the points
// in time, as seconds from 1 January 1970 UTC.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, calendar, the pattern, seconds, the text. The time zone is UTC.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "unicode/udat.h"
#include "unicode/udisplaycontext.h"
#include "unicode/uloc.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    UDisplayContext context = UDISPCTX_CAPITALIZATION_NONE;
    if (strncmp(argv[1], "--context=", 10) == 0) {
        const char *name = argv[1] + 10;
        context = strcmp(name, "begin") == 0 ? UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE
                : strcmp(name, "list") == 0 ? UDISPCTX_CAPITALIZATION_FOR_UI_LIST_OR_MENU : UDISPCTX_CAPITALIZATION_FOR_STANDALONE;
        argv++;
        argc--;
    }
    const char *calendar = argv[1];
    UnicodeString pattern = UnicodeString::fromUTF8(argv[2]);
    std::vector<double> instants;
    for (int a = 3; a < argc; a++) { instants.push_back(atof(argv[a])); }
    static const UChar utc[] = u"Etc/UTC";
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        // An identifier with keywords ("en-u-fw-mon") is read as BCP 47; the calendar of the argument replaces a keyword ca.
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
        UDateFormat *format = udat_open(UDAT_PATTERN, UDAT_PATTERN, icuLocale.c_str(), utc, -1, pattern.getBuffer(), pattern.length(), &status);
        if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
        udat_setContext(format, context, &status);
        for (double seconds : instants) {
            UChar buffer[512];
            status = U_ZERO_ERROR;
            int32_t length = udat_format(format, seconds * 1000.0, buffer, 512, nullptr, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
            std::string utf8;
            UnicodeString(buffer, length).toUTF8String(utf8);
            printf("%s\t%s\t%s\t%.0f\t%s\n", locale, calendar, argv[2], seconds, utf8.c_str());
        }
        udat_close(format);
    }
    return 0;
}
