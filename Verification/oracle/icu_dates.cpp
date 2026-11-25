// Prints the date names that ICU4C gives, in the same form as the DumpDates app.
// Arguments: the calendars. Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, calendar, set, then "item=name" for each name, with the
// separator U+001F. A name that is empty is left out.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

#include "unicode/dtfmtsym.h"
#include "unicode/smpdtfmt.h"
#include "unicode/udat.h"
#include "unicode/unistr.h"

using namespace icu;

struct Set { const char *name; UDateFormatSymbolType type; int first; };
static const Set sets[] = {
    {"months/format/wide", UDAT_MONTHS, 0}, {"months/format/abbreviated", UDAT_SHORT_MONTHS, 0}, {"months/format/narrow", UDAT_NARROW_MONTHS, 0},
    {"months/stand-alone/wide", UDAT_STANDALONE_MONTHS, 0}, {"months/stand-alone/abbreviated", UDAT_STANDALONE_SHORT_MONTHS, 0},
    {"months/stand-alone/narrow", UDAT_STANDALONE_NARROW_MONTHS, 0},
    // The arrays of days start at 1 in ICU: 1 is Sunday.
    {"days/format/wide", UDAT_WEEKDAYS, 1}, {"days/format/abbreviated", UDAT_SHORT_WEEKDAYS, 1}, {"days/format/narrow", UDAT_NARROW_WEEKDAYS, 1},
    {"days/format/short", UDAT_SHORTER_WEEKDAYS, 1},
    {"days/stand-alone/wide", UDAT_STANDALONE_WEEKDAYS, 1}, {"days/stand-alone/abbreviated", UDAT_STANDALONE_SHORT_WEEKDAYS, 1},
    {"days/stand-alone/narrow", UDAT_STANDALONE_NARROW_WEEKDAYS, 1}, {"days/stand-alone/short", UDAT_STANDALONE_SHORTER_WEEKDAYS, 1},
    {"quarters/format/wide", UDAT_QUARTERS, 0}, {"quarters/format/abbreviated", UDAT_SHORT_QUARTERS, 0}, {"quarters/format/narrow", UDAT_NARROW_QUARTERS, 0},
    {"quarters/stand-alone/wide", UDAT_STANDALONE_QUARTERS, 0}, {"quarters/stand-alone/abbreviated", UDAT_STANDALONE_SHORT_QUARTERS, 0},
    {"quarters/stand-alone/narrow", UDAT_STANDALONE_NARROW_QUARTERS, 0},
    {"eras/format/wide", UDAT_ERA_NAMES, 0}, {"eras/format/abbreviated", UDAT_ERAS, 0},
    {"dayPeriods/format/wide", UDAT_AM_PMS_WIDE, 0}, {"dayPeriods/format/abbreviated", UDAT_AM_PMS, 0}, {"dayPeriods/format/narrow", UDAT_AM_PMS_NARROW, 0},
};

static void item(std::string &line, int index, const UnicodeString &name) {
    if (name.isEmpty()) { return; }
    std::string utf8;
    name.toUTF8String(utf8);
    line += '\x1f';
    line += std::to_string(index) + "=" + utf8;
}

int main(int argc, char **argv) {
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string base = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : base) { if (c == '-') { c = '_'; } }
        for (int a = 1; a < argc; a++) {
            std::string icuLocale = base + "@calendar=" + argv[a];
            UErrorCode status = U_ZERO_ERROR;
            UDateFormat *format = udat_open(UDAT_DEFAULT, UDAT_DEFAULT, icuLocale.c_str(), nullptr, 0, nullptr, 0, &status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", icuLocale.c_str(), u_errorName(status)); return 1; }
            for (const Set &set : sets) {
                std::string line = std::string(locale) + "\t" + argv[a] + "\t" + set.name + "\t";
                int32_t count = udat_countSymbols(format, set.type);
                for (int32_t i = set.first; i < count; i++) {
                    UChar buffer[256];
                    status = U_ZERO_ERROR;
                    int32_t length = udat_getSymbols(format, set.type, i, buffer, 256, &status); if (status == U_BUFFER_OVERFLOW_ERROR) { fprintf(stderr, "a text longer than the buffer\n"); exit(1); }
                    item(line, i - set.first, UnicodeString(buffer, length));
                }
                puts(line.c_str());
            }
            // The C API has no narrow eras.
            const SimpleDateFormat *simple = dynamic_cast<const SimpleDateFormat *>(reinterpret_cast<const DateFormat *>(format));
            if (simple != nullptr) {
                int32_t count = 0;
                const UnicodeString *eras = simple->getDateFormatSymbols()->getNarrowEras(count);
                std::string line = std::string(locale) + "\t" + argv[a] + "\teras/format/narrow\t";
                for (int32_t i = 0; i < count; i++) { item(line, i, eras[i]); }
                puts(line.c_str());
            }
            udat_close(format);
        }
    }
    return 0;
}
