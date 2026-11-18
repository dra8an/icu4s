// Prints the calendar that ICU4C gives a locale (Calendar::createInstance(locale)->getType()), in the same form as
// "icu4s-verify calendar-of". Standard input: one identifier on each line (BCP 47 with keywords, root is "und").
// Each line of the output: the identifier, the calendar.
#include <cstdio>
#include <cstring>
#include <string>
#include "unicode/calendar.h"
#include "unicode/uloc.h"

using namespace icu;

int main() {
    static char line[256];
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        line[strcspn(line, "\n")] = 0;
        char converted[256];
        UErrorCode status = U_ZERO_ERROR;
        if (strstr(line, "-u-") != nullptr) {
            uloc_forLanguageTag(line, converted, sizeof converted, nullptr, &status);
        } else {
            std::string name = strcmp(line, "und") == 0 ? "root" : line;
            for (char &c : name) { if (c == '-') { c = '_'; } }
            snprintf(converted, sizeof converted, "%s", name.c_str());
        }
        LocalPointer<Calendar> calendar(Calendar::createInstance(Locale(converted), status));
        if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", line, u_errorName(status)); return 1; }
        printf("%s\t%s\n", line, calendar->getType());
    }
    return 0;
}
