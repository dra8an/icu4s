// Prints the offsets of time zones that ICU4C gives, in the same form as "icu4s-verify offsets".
// Arguments: the first point in time, the last one, the step (seconds from 1 January 1970 UTC).
// Standard input: one zone identifier on each line.
// Output: for each zone, a line for the first point in time, and then a line for each point in time
// where the offset is not the offset of the point before: zone, seconds, standard offset, daylight saving.

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>

#include "unicode/timezone.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    static char zone[256];
    long long first = atoll(argv[1]), last = atoll(argv[2]), step = atoll(argv[3]);
    while (fgets(zone, sizeof(zone), stdin) != nullptr) {
        zone[strcspn(zone, "\n")] = 0;
        std::unique_ptr<TimeZone> timeZone(TimeZone::createTimeZone(UnicodeString::fromUTF8(zone)));
        int32_t lastRaw = INT32_MIN, lastDst = INT32_MIN;
        for (long long seconds = first; seconds <= last; seconds += step) {
            int32_t raw = 0, dst = 0;
            UErrorCode status = U_ZERO_ERROR;
            timeZone->getOffset(seconds * 1000.0, false, raw, dst, status);
            if (raw != lastRaw || dst != lastDst) {
                printf("%s\t%lld\t%d\t%d\n", zone, seconds, raw / 1000, dst / 1000);
                lastRaw = raw;
                lastDst = dst;
            }
        }
    }
    return 0;
}
