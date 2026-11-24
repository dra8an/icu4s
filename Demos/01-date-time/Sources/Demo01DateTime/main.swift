// A date and a time in a locale and a time zone (Demos/build.py; decision 180).
import Core
import Dates
import DateTimeFormats

// 2025-11-23 13:33:20 UTC
let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDayWeekday(.long).withTime(), locale: .de).format(now))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.short).withTime(), locale: .en).format(now))
print(DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: .de).format(now))
