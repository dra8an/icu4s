// Prints durations as ICU4C's MeasureFormat::formatMeasures writes them in its 4 widths, in the same form as
// "icu4s-verify durations" (DurationFormatter, overnight T10). The durations file: a line for each duration, its 10
// fields (years months weeks days hours minutes seconds milliseconds microseconds nanoseconds) separated by spaces; the
// measures are the fields that are not 0, in this order (0 seconds when all are). Standard input: one locale on each
// line (BCP 47, root is "und"). Each line of the output, with tabs: locale, style (long, short, narrow, digital), the
// number of the duration, the text.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include "unicode/measfmt.h"
#include "unicode/measunit.h"
#include "unicode/measure.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: icu_durations <durations file>\n"); return 2; }
    std::vector<std::vector<double>> durations;
    FILE *file = fopen(argv[1], "r");
    char line[1024];
    while (fgets(line, sizeof line, file) != nullptr) {
        if (line[0] == '#' || line[0] == '\n') { continue; }
        std::vector<double> fields;
        char *at = line;
        for (int k = 0; k < 10; k++) { fields.push_back(strtod(at, &at)); }
        durations.push_back(fields);
    }
    fclose(file);
    const char *units[] = {"year", "month", "week", "day", "hour", "minute", "second", "millisecond", "microsecond", "nanosecond"};
    const UMeasureFormatWidth widths[] = {UMEASFMT_WIDTH_WIDE, UMEASFMT_WIDTH_SHORT, UMEASFMT_WIDTH_NARROW, UMEASFMT_WIDTH_NUMERIC};
    const char *styles[] = {"long", "short", "narrow", "digital"};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        for (int w = 0; w < 4; w++) {
            UErrorCode status = U_ZERO_ERROR;
            MeasureFormat format(Locale(icuLocale.c_str()), widths[w], status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); return 1; }
            for (size_t d = 0; d < durations.size(); d++) {
                std::vector<Measure> measures;
                for (int k = 0; k < 10; k++) {
                    if (durations[d][k] != 0) { measures.emplace_back(durations[d][k], MeasureUnit::forIdentifier(units[k], status).clone(), status); }
                }
                if (measures.empty()) { measures.emplace_back(0.0, MeasureUnit::forIdentifier("second", status).clone(), status); }
                UnicodeString text;
                FieldPosition position(FieldPosition::DONT_CARE);
                format.formatMeasures(measures.data(), (int32_t)measures.size(), text, position, status);
                std::string utf8;
                text.toUTF8String(utf8);
                printf("%s\t%s\t%zu\t%s\n", locale, styles[w], d + 1, U_FAILURE(status) ? "-" : utf8.c_str());
                status = U_ZERO_ERROR;
            }
        }
    }
    return 0;
}
