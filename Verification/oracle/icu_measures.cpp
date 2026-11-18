// Prints several measures in one text as ICU4C's MeasureFormat::formatMeasures writes them, in the same form as
// "icu4s-verify measures". Standard input: one locale on each line (BCP 47, root is "und"). For each width (wide,
// short, narrow, numeric) and each list of measures below, a line with tabs: locale, width, the list, the text.
#include <cstdio>
#include <cstring>
#include <string>
#include "unicode/measfmt.h"
#include "unicode/measunit.h"
#include "unicode/measure.h"
#include "unicode/unistr.h"

using namespace icu;

struct Item { double value; const char *unit; };
static const Item lists[][4] = {
    {{2, "mile"}, {1, "foot"}, {2.3, "inch"}, {0, nullptr}},
    {{4.7, "hour"}, {23, "minute"}, {16, "second"}, {0, nullptr}},
    {{-4.7, "hour"}, {23, "minute"}, {16.25, "second"}, {0, nullptr}},
    {{5, "hour"}, {10, "minute"}, {0, nullptr}},
    {{1, "foot"}, {1, "inch"}, {0, nullptr}},
    {{3, "kilogram"}, {250.5, "gram"}, {0, nullptr}},
    {{1, "year"}, {2, "month"}, {3, "week"}, {4, "day"}},
    {{1234.5, "meter"}, {0, nullptr}},
    {{3, "hour"}, {5, "minute"}, {47.5, "second"}, {0, nullptr}},
    {{2, "minute"}, {5.25, "second"}, {0, nullptr}},
    {{12345, "hour"}, {2, "minute"}, {0, nullptr}},
    {{1, "hour"}, {30, "second"}, {0, nullptr}},
    {{4.7, "hour"}, {23.4, "minute"}, {0, nullptr}},
    {{0, "hour"}, {0, "minute"}, {7, "second"}, {0, nullptr}},
};

int main() {
    static char locale[256];
    const UMeasureFormatWidth widths[] = {UMEASFMT_WIDTH_WIDE, UMEASFMT_WIDTH_SHORT, UMEASFMT_WIDTH_NARROW, UMEASFMT_WIDTH_NUMERIC};
    const char *widthNames[] = {"wide", "short", "narrow", "numeric"};
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuLocale = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuLocale) { if (c == '-') { c = '_'; } }
        for (int w = 0; w < 4; w++) {
            UErrorCode status = U_ZERO_ERROR;
            MeasureFormat format(Locale(icuLocale.c_str()), widths[w], status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); return 1; }
            for (const auto &list : lists) {
                Measure measures[4] = {Measure(0.0, new MeasureUnit(), status), Measure(0.0, new MeasureUnit(), status),
                                       Measure(0.0, new MeasureUnit(), status), Measure(0.0, new MeasureUnit(), status)};
                int count = 0;
                std::string key;
                for (; count < 4 && list[count].unit != nullptr; count++) {
                    measures[count] = Measure(list[count].value, MeasureUnit::forIdentifier(list[count].unit, status).clone(), status);
                    char item[64];
                    snprintf(item, sizeof item, "%s%g %s", count ? ", " : "", list[count].value, list[count].unit);
                    key += item;
                }
                UnicodeString text;
                FieldPosition position(FieldPosition::DONT_CARE);
                format.formatMeasures(measures, count, text, position, status);
                std::string utf8;
                text.toUTF8String(utf8);
                printf("%s\t%s\t%s\t%s\n", locale, widthNames[w], key.c_str(), U_FAILURE(status) ? "-" : utf8.c_str());
            }
        }
    }
    return 0;
}
