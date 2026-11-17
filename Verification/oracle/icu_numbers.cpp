// Prints numbers as ICU4C's number formatter writes them, in the same form as "icu4s-verify numbers".
// Arguments: a file with one number skeleton on each line, a file with one number on each line.
// A number is in decimal notation ("-12.50", "1e21", "NaN", "Infinity"); with "d:" before it, it is
// formatted as a double, else with every digit of the text.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, skeleton, number, the text. A skeleton with an error has "ERROR" as the text.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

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
    std::vector<std::string> skeletons = lines(argv[1]), numbers = lines(argv[2]);
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (const std::string &skeleton : skeletons) {
            UErrorCode status = U_ZERO_ERROR;
            number::LocalizedNumberFormatter formatter =
                number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(skeleton), status).locale(icuLocale);
            for (const std::string &number : numbers) {
                std::string utf8 = "ERROR";
                if (U_SUCCESS(status)) {
                    UErrorCode local = U_ZERO_ERROR;
                    UnicodeString text = number.rfind("d:", 0) == 0
                        ? formatter.formatDouble(strtod(number.c_str() + 2, nullptr), local).toString(local)
                        : formatter.formatDecimal(number.c_str(), local).toString(local);
                    utf8.clear();
                    if (U_SUCCESS(local)) { text.toUTF8String(utf8); } else { utf8 = "ERROR"; }
                }
                printf("%s\t%s\t%s\t%s\n", locale, skeleton.c_str(), number.c_str(), utf8.c_str());
            }
        }
    }
    return 0;
}
