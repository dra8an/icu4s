// Prints relative times as ICU4C's RelativeDateTimeFormatter writes them, in the same form as "icu4s-verify
// relative-time": the RelativeTimeFormatter of decision 109, whose number is a DecimalNumber written as it is. ICU4C gets
// a DecimalFormat with the digits that the number shows (its integer digits as the minimum, its fraction digits exactly).
// As ICU4X's RelativeTimeFormatter: with numeric "auto", a number of a single digit (no fraction, not "-0") is formatted
// with format(), which takes the word of the locale where it has one ("tomorrow"); else with formatNumeric().
// Argument: a file with one number on each line (as DecimalNumber reads it: "-3", "1.50", "0042").
// Standard input: one locale on each line. Each line of the output: locale, width, unit, numeric, number, the text.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/decimfmt.h"
#include "unicode/numfmt.h"
#include "unicode/reldatefmt.h"

using namespace icu;

int main(int argc, char **argv) {
    std::vector<std::string> numbers;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { numbers.push_back(line); } }
    const char *widths[] = {"long", "short", "narrow"};
    const UDateRelativeDateTimeFormatterStyle styles[] = {UDAT_STYLE_LONG, UDAT_STYLE_SHORT, UDAT_STYLE_NARROW};
    const char *units[] = {"second", "minute", "hour", "day", "week", "month", "quarter", "year"};
    const URelativeDateTimeUnit icuUnits[] = {UDAT_REL_UNIT_SECOND, UDAT_REL_UNIT_MINUTE, UDAT_REL_UNIT_HOUR, UDAT_REL_UNIT_DAY,
                                              UDAT_REL_UNIT_WEEK, UDAT_REL_UNIT_MONTH, UDAT_REL_UNIT_QUARTER, UDAT_REL_UNIT_YEAR};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (int w = 0; w < 3; w++) {
            for (const std::string &number : numbers) {
                std::string text = number[0] == '-' || number[0] == '+' ? number.substr(1) : number;
                // The digits as written, with an exponent applied ("1.5e2" is 150, no fraction digits; found 2026-11-25 when
                // the monkey's other seed wrote one): the mantissa's digits moved by the exponent.
                size_t e = text.find_first_of("eE");
                int exponent = e == std::string::npos ? 0 : atoi(text.c_str() + e + 1);
                std::string mantissa = e == std::string::npos ? text : text.substr(0, e);
                size_t point = mantissa.find('.');
                int integerDigits = (int)(point == std::string::npos ? mantissa.size() : point) + exponent;
                int fractionDigits = (point == std::string::npos ? 0 : (int)(mantissa.size() - point - 1)) - exponent;
                if (integerDigits < 1) integerDigits = 1;
                if (fractionDigits < 0) fractionDigits = 0;
                UErrorCode status = U_ZERO_ERROR;
                NumberFormat *format = NumberFormat::createInstance(icuLocale, status);
                format->setMinimumIntegerDigits(integerDigits);
                format->setMinimumFractionDigits(fractionDigits);
                format->setMaximumFractionDigits(fractionDigits);
                RelativeDateTimeFormatter formatter(icuLocale, format, styles[w], UDISPCTX_CAPITALIZATION_NONE, status);
                double value = strtod(number.c_str(), nullptr);
                bool single = text.size() == 1 && !(number[0] == '-' && text == "0");
                for (int u = 0; u < 8; u++) {
                    for (int auto_ = 0; auto_ < 2; auto_++) {
                        UErrorCode local = status;
                        UnicodeString out;
                        if (auto_ && single) { formatter.format(value, icuUnits[u], out, local); } else { formatter.formatNumeric(value, icuUnits[u], out, local); }
                        std::string utf8;
                        out.toUTF8String(utf8);
                        printf("%s\t%s\t%s\t%s\t%s\t%s\n", locale, widths[w], units[u], auto_ ? "auto" : "always", number.c_str(), U_SUCCESS(local) ? utf8.c_str() : "ERROR");
                    }
                }
            }
        }
    }
    return 0;
}
