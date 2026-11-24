// A date and a time in a locale and a time zone: the app of ../Sources/Demo01DateTime, against the shared library (Demos/build.py).
import Demo01DateTimeKit

// 2025-11-23 13:33:20 UTC
let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.ymde(.long).withTime(), locale: .de).format(now))
print(DateTimeFormatter(DateFieldSet.ymd(.short).withTime(), locale: .en).format(now))
print(DateTimeFormatter(TimeFieldSet.t().withZone(.genericLong), locale: .de).format(now))
