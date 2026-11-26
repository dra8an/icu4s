// Prints what ICU4C's DecimalFormat gives for number patterns, in the same form as "icu4s-verify number-patterns":
//   icu_number_patterns <patterns> <numbers>     standard input: one locale on each line
// Each line: locale, the number of the pattern (its line), the number, the text; "ERROR" for a pattern that does not
// parse or a number that does not format. The numbers are decimal texts (formatted exactly, Formattable(StringPiece)).
// Verification/number_pattern_monkey.py writes the patterns.

#include <cstdio>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>
#include "unicode/decimfmt.h"
#include "unicode/dcfmtsym.h"
#include "unicode/fmtable.h"
using namespace icu;

int main(int argc, char **argv) {
    std::vector<std::string> patterns, numbers;
    std::ifstream a(argv[1]), b(argv[2]);
    for (std::string l; std::getline(a, l);) patterns.push_back(l);
    if (!patterns.empty() && patterns.back().empty()) patterns.pop_back();
    for (std::string l; std::getline(b, l);) if (!l.empty()) numbers.push_back(l);
    for (std::string locale; std::getline(std::cin, locale);) {
        for (size_t p = 0; p < patterns.size(); p++) {
            UErrorCode status = U_ZERO_ERROR;
            DecimalFormatSymbols *symbols = new DecimalFormatSymbols(Locale(locale.c_str()), status);
            DecimalFormat format(UnicodeString::fromUTF8(patterns[p]), symbols, status);
            for (auto &number : numbers) {
                std::string text = "ERROR";
                if (U_SUCCESS(status)) {
                    UErrorCode local = U_ZERO_ERROR;
                    Formattable value(StringPiece(number.c_str()), local);
                    UnicodeString out;
                    FieldPosition position;
                    format.format(value, out, position, local);
                    if (U_SUCCESS(local)) { text.clear(); out.toUTF8String(text); }
                }
                printf("%s\t%zu\t%s\t%s\n", locale.c_str(), p + 1, number.c_str(), text.c_str());
            }
        }
    }
    return 0;
}
