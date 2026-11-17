// Prints numbers as ICU4C's DecimalFormat writes them, in the same form as "icu4s-verify patterns".
// Arguments: a file with one item on each line, a file with one number on each line.
// An item is one of:
//   a number pattern                       "#,##0.00"
//   style:decimal | percent | scientific   the style of the locale
//   style:currency:EUR | accounting:EUR    a currency style of the locale, with a currency
//   currency:EUR:<pattern>                 a pattern with a currency sign, with a currency
// A number is in decimal notation; with "d:" before it, it is formatted as a double, else with every digit of the text.
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, item, number, the text. A pattern with an error has "ERROR" as the text.
// The currency is given to ICU4C as the keyword "currency" of the locale: the symbols of DecimalFormat are those
// of the currency of the locale, and they do not all change when the currency of the format is set later.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/decimfmt.h"
#include "unicode/dcfmtsym.h"
#include "unicode/numfmt.h"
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
    std::vector<std::string> items = lines(argv[1]), numbers = lines(argv[2]);
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        for (const std::string &item : items) {
            UErrorCode status = U_ZERO_ERROR;
            std::unique_ptr<NumberFormat> format;
            if (item.rfind("style:", 0) == 0) {
                std::string style = item.substr(6), currency;
                size_t colon = style.find(':');
                if (colon != std::string::npos) { currency = style.substr(colon + 1); style = style.substr(0, colon); }
                Locale icuLocale = Locale::createFromName((currency.empty() ? name : name + "@currency=" + currency).c_str());
                UNumberFormatStyle icuStyle = style == "decimal" ? UNUM_DECIMAL : style == "percent" ? UNUM_PERCENT
                    : style == "scientific" ? UNUM_SCIENTIFIC : style == "currency" ? UNUM_CURRENCY : UNUM_CURRENCY_ACCOUNTING;
                format.reset(NumberFormat::createInstance(icuLocale, icuStyle, status));
            } else {
                std::string pattern = item, currency;
                if (item.rfind("currency:", 0) == 0) { currency = item.substr(9, 3); pattern = item.substr(13); }
                Locale icuLocale = Locale::createFromName((currency.empty() ? name : name + "@currency=" + currency).c_str());
                DecimalFormatSymbols *symbols = new DecimalFormatSymbols(icuLocale, status);
                DecimalFormat *decimal = new DecimalFormat(UnicodeString::fromUTF8(pattern), symbols, status);
                format.reset(decimal);
                if (!currency.empty() && U_SUCCESS(status)) { decimal->setCurrency(UnicodeString::fromUTF8(currency).getTerminatedBuffer(), status); }
            }
            for (const std::string &number : numbers) {
                std::string utf8 = "ERROR";
                if (U_SUCCESS(status) && format) {
                    UErrorCode local = U_ZERO_ERROR;
                    UnicodeString text;
                    if (number.rfind("d:", 0) == 0) {
                        format->format(strtod(number.c_str() + 2, nullptr), text);
                    } else {
                        format->format(StringPiece(number.c_str()), text, nullptr, local);
                    }
                    utf8.clear();
                    if (U_SUCCESS(local)) { text.toUTF8String(utf8); } else { utf8 = "ERROR"; }
                }
                printf("%s\t%s\t%s\t%s\n", locale, item.c_str(), number.c_str(), utf8.c_str());
            }
        }
    }
    return 0;
}
