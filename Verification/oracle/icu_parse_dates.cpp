// Turns the dates of ICU4C's test tables into points in time, as the tests do: a SimpleDateFormat of root with the
// pattern of the table, in the calendar of the locale (Calendar::createInstance), in the zone of ICU4C's tests
// (America/Los_Angeles). Standard input: lines "locale <tab> pattern <tab> date <tab> date". Output for each line:
// "calendar <tab> milliseconds <tab> milliseconds". The expected texts are not made here; they are the test's own.
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include "unicode/calendar.h"
#include "unicode/smpdtfmt.h"
#include "unicode/timezone.h"

using namespace icu;

int main() {
    TimeZone::adoptDefault(TimeZone::createTimeZone("America/Los_Angeles"));
    static char line[1024];
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        line[strcspn(line, "\n")] = 0;
        std::vector<std::string> f;
        for (char *part = strtok(line, "\t"); part != nullptr; part = strtok(nullptr, "\t")) { f.push_back(part); }
        UErrorCode status = U_ZERO_ERROR;
        Locale locale(f[0].c_str());
        LocalPointer<Calendar> calendar(Calendar::createInstance(locale, status));
        Locale reference("root");
        reference.setKeywordValue("calendar", calendar->getType(), status);
        SimpleDateFormat format(UnicodeString::fromUTF8(f[1]), reference, status);
        UDate a = format.parse(UnicodeString::fromUTF8(f[2]), status);
        UDate b = format.parse(UnicodeString::fromUTF8(f[3]), status);
        if (U_FAILURE(status)) { fprintf(stderr, "%s %s: %s\n", f[0].c_str(), f[2].c_str(), u_errorName(status)); return 1; }
        printf("%s\t%.0f\t%.0f\n", calendar->getType(), a, b);
    }
    return 0;
}
