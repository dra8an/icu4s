# ``DateTimeFormats``

Dates and times formatted by field sets, as ICU4X's DateTimeFormatter: the locale chooses the pattern for the fields; `ZonedDateTime`.

## Overview

Dates and times formatted by field sets, as ICU4X's DateTimeFormatter: the code says which fields to show
(`.yearMonthDayWeekday(.long)`, a time, a zone) and the locale chooses the pattern. `ZonedDateTime` is a moment in a time zone.

```swift
import Dates
import DateTimeFormats

let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDayWeekday(.long).withTime(), locale: .de).format(now))   // Sonntag, 23. November 2025 um 14:33
print(DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: .en).format(now))   // 2:33 PM Central European Time
```

### Data

The date names and patterns of the locale and calendar, its numbers and region preferences, and with a zone the
rules and names of the zones (see DatePatterns).
