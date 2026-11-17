// Prints numbers with a unit of measure as ICU4C's number formatter writes them, and the names of the units,
// in the same form as "icu4s-verify units".
// Arguments: a file with one unit on each line (as CLDR names it: "meter", "kilometer-per-hour"),
// a file with one number on each line.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, unit and width ("meter|short"), number, the text; and with "name" in the place
// of the number, the name of the unit. An error of ICU4C has "ERROR" as the text.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/measfmt.h"
#include "unicode/measunit.h"
#include "unicode/numberformatter.h"
#include "unicode/unistr.h"

using namespace icu;

static std::vector<std::string> lines(const char *path) {
    std::vector<std::string> result;
    std::ifstream file(path);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { result.push_back(line); } }
    return result;
}

int main(int argc, char **argv) {
    static char locale[256];
    std::vector<std::string> units = lines(argv[1]), numbers = lines(argv[2]);
    const char *widthNames[] = {"long", "short", "narrow"};
    UNumberUnitWidth widths[] = {UNUM_UNIT_WIDTH_FULL_NAME, UNUM_UNIT_WIDTH_SHORT, UNUM_UNIT_WIDTH_NARROW};
    UMeasureFormatWidth nameWidths[] = {UMEASFMT_WIDTH_WIDE, UMEASFMT_WIDTH_SHORT, UMEASFMT_WIDTH_NARROW};
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (const std::string &unit : units) {
            UErrorCode status = U_ZERO_ERROR;
            // The temperature with no scale has no identifier that ICU4C reads.
            MeasureUnit measureUnit = unit == "generic" ? MeasureUnit::getGenericTemperature() : MeasureUnit::forIdentifier(unit.c_str(), status);
            for (int w = 0; w < 3; w++) {
                UErrorCode made = status;
                number::LocalizedNumberFormatter formatter = number::NumberFormatter::with().unit(measureUnit).unitWidth(widths[w]).locale(icuLocale);
                for (const std::string &number : numbers) {
                    std::string utf8 = "ERROR";
                    if (U_SUCCESS(made)) {
                        UErrorCode local = U_ZERO_ERROR;
                        UnicodeString text = formatter.formatDecimal(number.c_str(), local).toString(local);
                        if (U_SUCCESS(local)) { utf8.clear(); text.toUTF8String(utf8); }
                    }
                    printf("%s\t%s|%s\t%s\t%s\n", locale, unit.c_str(), widthNames[w], number.c_str(), utf8.c_str());
                }
                std::string utf8 = "ERROR";
                if (U_SUCCESS(made)) {
                    UErrorCode local = U_ZERO_ERROR;
                    MeasureFormat format(icuLocale, nameWidths[w], local);
                    UnicodeString text = format.getUnitDisplayName(measureUnit, local);
                    if (U_SUCCESS(local)) { utf8.clear(); text.toUTF8String(utf8); }
                }
                printf("%s\t%s|%s\tname\t%s\n", locale, unit.c_str(), widthNames[w], utf8.c_str());
            }
        }
    }
    return 0;
}
