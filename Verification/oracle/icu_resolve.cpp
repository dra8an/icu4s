// Turns the date of each case of format.txt into a point in time, as ICU4C's test driver does it
// (intltest/dadrfmt.cpp): a calendar of the locale, cleared, with the fields of the case set.
// Standard input: the lines of Verification/format_txt.py. The default zone is that of intltest, America/Los_Angeles.
// Each line of the output: the test, the number of the case, locale, zone, spec, the milliseconds, the expected text.
// A date that depends on the current time ("RELATIVE_...") keeps its text ("RELATIVE_ADD:DATE=-1,HOUR_OF_DAY=17").

#include <cstdio>
#include <cstring>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

#include "unicode/calendar.h"
#include "unicode/timezone.h"
#include "unicode/unistr.h"

using namespace icu;

static std::vector<std::string> split(const std::string &text, char separator) {
    std::vector<std::string> parts;
    std::stringstream stream(text);
    for (std::string part; std::getline(stream, part, separator);) { parts.push_back(part); }
    if (!text.empty() && text.back() == separator) { parts.push_back(""); }
    return parts;
}

int main() {
    TimeZone::adoptDefault(TimeZone::createTimeZone("America/Los_Angeles"));
    const char *fields[] = {"ERA", "YEAR", "MONTH", "WEEK_OF_YEAR", "WEEK_OF_MONTH", "DATE", "DAY_OF_YEAR", "DAY_OF_WEEK", "DAY_OF_WEEK_IN_MONTH",
                            "AM_PM", "HOUR", "HOUR_OF_DAY", "MINUTE", "SECOND", "MILLISECOND"};
    const char *months[] = {"JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"};
    for (std::string line; std::getline(std::cin, line);) {
        std::vector<std::string> parts = split(line, '\t');
        if (parts.size() != 7) { fprintf(stderr, "a line with %zu parts\n", parts.size()); return 1; }
        const std::string &locale = parts[2], &zone = parts[3], &date = parts[5];
        std::string millis;
        if (date.rfind("MILLIS=", 0) == 0) {
            millis = date.substr(7);
        } else if (date.rfind("RELATIVE_", 0) == 0) {
            millis = date;
        } else {
            UErrorCode status = U_ZERO_ERROR;
            Calendar *calendar = Calendar::createInstance(Locale(locale.c_str()), status);
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale.c_str(), u_errorName(status)); return 1; }
            if (!zone.empty()) { calendar->adoptTimeZone(TimeZone::createTimeZone(UnicodeString::fromUTF8(zone))); }
            calendar->clear();
            for (const std::string &pair : split(date, ',')) {
                size_t equals = pair.find('=');
                std::string name = pair.substr(0, equals), value = pair.substr(equals + 1);
                int field = -1, number = 0;
                for (int i = 0; i < 15; i++) { if (name == fields[i]) { field = i; } }
                if (field < 0) { fprintf(stderr, "a field with no code: %s\n", name.c_str()); return 1; }
                bool named = false;
                for (int i = 0; i < 12; i++) { if (value == months[i]) { number = i; named = true; } }
                if (!named) { number = atoi(value.c_str()); }
                calendar->set(static_cast<UCalendarDateFields>(field), number);
            }
            char buffer[64];
            snprintf(buffer, sizeof(buffer), "%.0f", calendar->getTime(status));
            if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", date.c_str(), u_errorName(status)); return 1; }
            millis = buffer;
            delete calendar;
        }
        printf("%s\t%s\t%s\t%s\t%s\t%s\t%s\n", parts[0].c_str(), parts[1].c_str(), locale.c_str(), zone.c_str(), parts[4].c_str(), millis.c_str(), parts[6].c_str());
    }
    return 0;
}
