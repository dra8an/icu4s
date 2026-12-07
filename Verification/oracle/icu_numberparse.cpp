// The number parsers' comparison (overnight T21, decision 228): ICU4C's DecimalFormat in strict mode
// (setLenient(false)) parses the lines of "icu4s-verify numberparse-texts", in the form of "icu4s-verify numberparse".
// Standard input: locale (BCP 47), kind (decimal, percent), text. Each line of the output: the line, then
// "ok <index> <value>" or "fail <error index>".

#include <cmath>
#include <cstdio>
#include <iostream>
#include <map>
#include <memory>
#include <string>

#include "unicode/curramt.h"
#include "unicode/decimfmt.h"
#include "unicode/numfmt.h"
#include "unicode/parsepos.h"
#include "unicode/unistr.h"

using namespace icu;

int main() {
    std::map<std::string, std::unique_ptr<NumberFormat>> made;
    std::string out;
    for (std::string line; std::getline(std::cin, line);) {
        size_t a = line.find('\t'), b = line.find('\t', a + 1);
        if (a == std::string::npos || b == std::string::npos) { continue; }
        std::string locale = line.substr(0, a), kind = line.substr(a + 1, b - a - 1), text = line.substr(b + 1);
        std::string key = locale + "\t" + kind;
        auto found = made.find(key);
        if (found == made.end()) {
            UErrorCode status = U_ZERO_ERROR;
            // As the other oracles: ICU's form of the identifiers of the locale list ("no-NO-NY" is no BCP 47 tag).
            std::string name = locale == "und" ? "root" : locale;
            for (char &c : name) { if (c == '-') { c = '_'; } }
            Locale icuLocale = Locale::createFromName(name.c_str());
            NumberFormat *format = kind == "percent" ? NumberFormat::createPercentInstance(icuLocale, status)
                                 : kind.rfind("currency ", 0) == 0 ? NumberFormat::createCurrencyInstance(icuLocale, status)
                                                                  : NumberFormat::createInstance(icuLocale, status);
            if (format != nullptr && kind.rfind("currency ", 0) == 0) {
                format->setCurrency(UnicodeString::fromUTF8(kind.substr(9)).getTerminatedBuffer(), status);
            }
            if (format != nullptr) { format->setLenient(false); }
            found = made.emplace(key, std::unique_ptr<NumberFormat>(format)).first;
        }
        out += line + "\t";
        NumberFormat *format = found->second.get();
        UnicodeString input = UnicodeString::fromUTF8(text);
        Formattable result;
        ParsePosition position(0);
        std::string currency;
        if (format != nullptr && kind.rfind("currency ", 0) == 0) {
            // parseCurrency: the amount and the currency.
            std::unique_ptr<CurrencyAmount> amount(format->parseCurrency(input, position));
            if (amount) {
                result = amount->getNumber();
                std::string code;
                UnicodeString(amount->getISOCurrency()).toUTF8String(code);
                currency = " " + code;
            }
        } else if (format != nullptr) {
            format->parse(input, result, position);
        }
        if (format == nullptr || position.getIndex() == 0) {
            out += "fail " + std::to_string(position.getErrorIndex()) + "\n";
            continue;
        }
        // The exact decimal that ICU4C keeps (a Formattable of a huge number has the type double, and its double is an
        // infinity); NaN and the infinities that the parse found are doubles with no decimal of their own.
        std::string value;
        UErrorCode status = U_ZERO_ERROR;
        if (result.getType() == Formattable::kDouble && std::isnan(result.getDouble())) {
            value = "NaN";
        } else if (result.getType() == Formattable::kDouble && result.getDouble() == 0 && std::signbit(result.getDouble())) {
            value = "-0";
        } else {
            StringPiece digits = result.getDecimalNumber(status);
            value = U_SUCCESS(status) ? std::string(digits.data(), digits.length()) : "?";
            // Its decimal of an infinity has no sign ("Infinity" for -∞): the double's.
            if (value == "Infinity" && result.getType() == Formattable::kDouble && result.getDouble() < 0) { value = "-Infinity"; }
        }
        out += "ok " + std::to_string(position.getIndex()) + " " + value + currency + "\n";
        if (out.size() > 65536) { fputs(out.c_str(), stdout); out.clear(); }
    }
    fputs(out.c_str(), stdout);
}
