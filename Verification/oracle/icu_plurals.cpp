// Prints the plural category of numbers as ICU4C gives it, in the same form as "icu4s-verify plurals".
// Argument: a file with one number on each line, in decimal notation. The digits after the decimal point
// count as they are written ("1.0" is not "1").
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, "cardinal" or "ordinal", number, the category.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/numberformatter.h"
#include "unicode/plurrule.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char locale[256];
    std::vector<std::string> numbers;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { numbers.push_back(line); } }
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (int type = 0; type < 2; type++) {
            UErrorCode status = U_ZERO_ERROR;
            std::unique_ptr<PluralRules> rules(PluralRules::forLocale(icuLocale, type == 0 ? UPLURAL_TYPE_CARDINAL : UPLURAL_TYPE_ORDINAL, status));
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); return 1; }
            for (const std::string &number : numbers) {
                // A formatted number with as many digits after the decimal point as the text has.
                size_t point = number.find('.');
                int fraction = point == std::string::npos ? 0 : static_cast<int>(number.size() - point - 1);
                status = U_ZERO_ERROR;
                number::FormattedNumber formatted = number::NumberFormatter::withLocale(Locale::getRoot())
                    .precision(number::Precision::fixedFraction(fraction)).formatDecimal(number.c_str(), status);
                UnicodeString category = rules->select(formatted, status);
                std::string utf8;
                category.toUTF8String(utf8);
                printf("%s\t%s\t%s\t%s\n", locale, type == 0 ? "cardinal" : "ordinal", number.c_str(), U_SUCCESS(status) ? utf8.c_str() : "ERROR");
            }
        }
    }
    return 0;
}
