// Spelled-out numbers (overnight T23, decision 220): every public rule set of ICU4C's RuleBasedNumberFormat for the
// spell-out and the ordinal rules of each locale, on the numbers of a file (an integer as int64, else as a double), in
// the form of "icu4s-verify spellout". Standard input: one locale on each line (BCP 47).

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/rbnf.h"

using namespace icu;

int main(int argc, char **argv) {
    std::vector<std::string> numbers;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { numbers.push_back(line); } }
    // A locale without rules falls back to ICU4C's default locale (ures_open), the locale of the process; with root as
    // the default, it falls back to root, as CLDR's inheritance does (and icu4s).
    UErrorCode rootStatus = U_ZERO_ERROR;
    Locale::setDefault(Locale::getRoot(), rootStatus);
    static char locale[256];
    std::string out;
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        for (URBNFRuleSetTag tag : {URBNF_SPELLOUT, URBNF_ORDINAL}) {
            UErrorCode status = U_ZERO_ERROR;
            RuleBasedNumberFormat format(tag, Locale::createFromName(name.c_str()), status);
            if (U_FAILURE(status)) { continue; }
            for (int32_t i = 0; i < format.getNumberOfRuleSetNames(); i++) {
                UnicodeString set = format.getRuleSetName(i);
                std::string setName; set.toUTF8String(setName);
                for (const std::string &number : numbers) {
                    UnicodeString text;
                    UErrorCode e = U_ZERO_ERROR;
                    char *end = nullptr;
                    long long whole = strtoll(number.c_str(), &end, 10);
                    FieldPosition position;
                    if (*end == 0) { format.format(static_cast<int64_t>(whole), set, text, position, e); }
                    else { format.format(strtod(number.c_str(), nullptr), set, text, position, e); }
                    std::string utf8; text.toUTF8String(utf8);
                    out += std::string(locale) + "\t" + setName + "\t" + number + "\t" + utf8 + "\n";
                }
            }
        }
        fputs(out.c_str(), stdout);
        out.clear();
    }
}
