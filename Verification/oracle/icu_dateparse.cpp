// The date parsers' comparison (overnight T22, decision 229): ICU4C's SimpleDateFormat in strict mode
// (setLenient(false) and the 4 UDAT_PARSE_* leniencies off) parses the lines of "icu4s-verify dateparse-texts", in the form of "icu4s-verify dateparse": the
// pattern in the locale with its calendar, in UTC, with the window of 2-digit years from 1950-01-01.
// Standard input: locale, calendar, pattern, the window's first year (not read here), text.

#include <cstdio>
#include <iostream>
#include <map>
#include <memory>
#include <string>

#include "unicode/smpdtfmt.h"
#include "unicode/timezone.h"

using namespace icu;

int main() {
    std::map<std::string, std::unique_ptr<SimpleDateFormat>> made;
    std::string out;
    for (std::string line; std::getline(std::cin, line);) {
        size_t a = line.find('\t'), b = line.find('\t', a + 1), c = line.find('\t', b + 1), d = line.find('\t', c + 1);
        if (d == std::string::npos) { continue; }
        std::string locale = line.substr(0, a), calendar = line.substr(a + 1, b - a - 1), pattern = line.substr(b + 1, c - b - 1);
        std::string text = line.substr(d + 1);
        std::string key = locale + "\t" + calendar + "\t" + pattern;
        auto found = made.find(key);
        if (found == made.end()) {
            std::string name = locale == "und" ? "root" : locale;
            for (char &ch : name) { if (ch == '-') { ch = '_'; } }
            name += (name.find('@') == std::string::npos ? "@calendar=" : ";calendar=") + calendar;
            UErrorCode status = U_ZERO_ERROR;
            auto *format = new SimpleDateFormat(UnicodeString::fromUTF8(pattern), Locale::createFromName(name.c_str()), status);
            if (U_FAILURE(status)) { delete format; format = nullptr; }
            if (format != nullptr) {
                // Strict: setLenient(false) and the 4 leniencies off (decision 219; setLenient turns off only 2).
                format->setLenient(false);
                format->setBooleanAttribute(UDAT_PARSE_PARTIAL_LITERAL_MATCH, false, status);
                format->setBooleanAttribute(UDAT_PARSE_MULTIPLE_PATTERNS_FOR_MATCH, false, status);
                format->setTimeZone(*TimeZone::getGMT());
                // The window of 2-digit years, but not for the Japanese calendar, which has none (its
                // haveDefaultCentury is false; setting a start would give it one).
                if (calendar != "japanese") { format->set2DigitYearStart(-631152000000.0, status); }
            }
            found = made.emplace(key, std::unique_ptr<SimpleDateFormat>(format)).first;
        }
        out += line + "\t";
        SimpleDateFormat *format = found->second.get();
        ParsePosition position(0);
        UDate date = 0;
        if (format != nullptr) { date = format->parse(UnicodeString::fromUTF8(text), position); }
        if (format == nullptr || position.getIndex() == 0) {
            out += "fail " + std::to_string(position.getErrorIndex()) + "\n";
        } else {
            out += "ok " + std::to_string(position.getIndex()) + " " + std::to_string((long long)date) + "\n";
        }
        if (out.size() > 65536) { fputs(out.c_str(), stdout); out.clear(); }
    }
    fputs(out.c_str(), stdout);
}
