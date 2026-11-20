// Prints the cases of the small number formatters (decision 109) as ICU4C's NumberFormatter writes them, in the same
// form as "icu4s-verify formatters". Argument: Verification/formatter-cases.txt (formatter, skeleton, number). A skeleton
// that starts with "~ " is formatted as a range of the number to itself with the approximately sign ("~5%"). A number
// "a..b" is a range, with a skeleton for each end ("first | second").
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, formatter, number, the text. A skeleton with an error has "ERROR" as the text.

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/numberformatter.h"
#include "unicode/numberrangeformatter.h"
#include "unicode/unistr.h"

using namespace icu;

struct Case { std::string name, skeleton, number; };

int main(int argc, char **argv) {
    std::vector<Case> cases;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty()) { continue; }
        size_t a = line.find('\t'), b = line.find('\t', a + 1);
        cases.push_back({line.substr(0, a), line.substr(a + 1, b - a - 1), line.substr(b + 1)});
    }
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        for (const Case &item : cases) {
            UErrorCode status = U_ZERO_ERROR;
            std::string utf8;
            UnicodeString text;
            size_t dots = item.number.find("..");
            if (dots != std::string::npos) {
                // The same skeleton for both ends: one formatter, so that 2 equal numbers give "~5" (with 2 formatters,
                // ICU4C always writes a range).
                size_t bar = item.skeleton.find(" | ");
                std::string one = item.skeleton.substr(0, bar), other = item.skeleton.substr(bar + 3);
                number::UnlocalizedNumberRangeFormatter settings = one == other
                    ? number::NumberRangeFormatter::with().numberFormatterBoth(number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(one), status))
                    : number::NumberRangeFormatter::with()
                          .numberFormatterFirst(number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(one), status))
                          .numberFormatterSecond(number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(other), status));
                number::LocalizedNumberRangeFormatter range = settings.locale(icuLocale);
                Formattable first(StringPiece(item.number.substr(0, dots).c_str()), status);
                Formattable second(StringPiece(item.number.substr(dots + 2).c_str()), status);
                if (U_SUCCESS(status)) { text = range.formatFormattableRange(first, second, status).toString(status); }
            } else if (item.skeleton.rfind("~ ", 0) == 0) {
                number::UnlocalizedNumberFormatter inner = number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(item.skeleton.substr(2)), status);
                number::LocalizedNumberRangeFormatter range = number::NumberRangeFormatter::with()
                    .numberFormatterBoth(inner).identityFallback(UNUM_IDENTITY_FALLBACK_APPROXIMATELY).locale(icuLocale);
                Formattable value(StringPiece(item.number.c_str()), status);
                if (U_SUCCESS(status)) { text = range.formatFormattableRange(value, value, status).toString(status); }
            } else {
                number::LocalizedNumberFormatter formatter =
                    number::NumberFormatter::forSkeleton(UnicodeString::fromUTF8(item.skeleton), status).locale(icuLocale);
                if (U_SUCCESS(status)) { text = formatter.formatDecimal(item.number.c_str(), status).toString(status); }
            }
            if (U_SUCCESS(status)) { text.toUTF8String(utf8); } else { utf8 = "ERROR"; }
            printf("%s\t%s\t%s\t%s\n", locale, item.name.c_str(), item.number.c_str(), utf8.c_str());
        }
    }
    return 0;
}
