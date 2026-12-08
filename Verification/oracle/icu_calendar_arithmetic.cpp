// ICU4C's calendar arithmetic for the comparison with PlainDate's (overnight T27; PROGRESS D3). Standard input, one case
// on each line (tab-separated):
//     A <calendar> <julian day> <years> <months> <weeks> <days>   Calendar::add of each field in turn, from the years
//                                                                 to the days (the fields that are 0 are not added)
//     U <calendar> <julian day> <other julian day>                Calendar::fieldDifference to the other day: years,
//                                                                 then months, then days (as `until` with the years
//                                                                 as its largest unit)
// Each line of output: the input line, a tab, and the Julian day of the result (A) or "years months days" (U); "error"
// when ICU4C fails. The calendar is a CLDR calendar name; the time zone is UTC and the time noon.
#include <unicode/calendar.h>
#include <unicode/locid.h>
#include <unicode/timezone.h>
#include <iostream>
#include <map>
#include <memory>
#include <sstream>
#include <string>

using namespace icu;

static const double msPerDay = 86400000.0;
static const int32_t epochJulianDay = 2440588;   // 1970-01-01

static UDate noonOf(int64_t julianDay) { return (double)(julianDay - epochJulianDay) * msPerDay + msPerDay / 2; }

int main() {
    std::ios::sync_with_stdio(false);
    TimeZone::adoptDefault(TimeZone::createTimeZone("UTC"));
    std::map<std::string, std::unique_ptr<Calendar>> calendars;
    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.empty()) continue;
        std::istringstream in(line);
        std::string kind, name;
        int64_t julianDay;
        in >> kind >> name >> julianDay;
        UErrorCode status = U_ZERO_ERROR;
        auto &slot = calendars[name];
        if (!slot) slot.reset(Calendar::createInstance(Locale(("en@calendar=" + name).c_str()), status));
        Calendar *calendar = slot.get();
        if (U_FAILURE(status) || calendar == nullptr) { std::cout << line << "\terror\n"; continue; }
        calendar->clear();
        calendar->setTime(noonOf(julianDay), status);
        if (kind == "A") {
            int32_t years, months, weeks, days;
            in >> years >> months >> weeks >> days;
            if (years) calendar->add(UCAL_YEAR, years, status);
            if (months) calendar->add(UCAL_MONTH, months, status);
            if (weeks) calendar->add(UCAL_WEEK_OF_YEAR, weeks, status);
            if (days) calendar->add(UCAL_DATE, days, status);
            int32_t result = calendar->get(UCAL_JULIAN_DAY, status);
            if (U_FAILURE(status)) { std::cout << line << "\terror\n"; continue; }
            std::cout << line << "\t" << result << "\n";
        } else {
            int64_t other;
            in >> other;
            UDate target = noonOf(other);
            int32_t years = calendar->fieldDifference(target, UCAL_YEAR, status);
            int32_t months = calendar->fieldDifference(target, UCAL_MONTH, status);
            int32_t days = calendar->fieldDifference(target, UCAL_DATE, status);
            if (U_FAILURE(status)) { std::cout << line << "\terror\n"; continue; }
            std::cout << line << "\t" << years << " " << months << " " << days << "\n";
        }
    }
    return 0;
}
