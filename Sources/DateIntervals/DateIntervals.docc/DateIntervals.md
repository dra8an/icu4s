# ``DateIntervals``

Date intervals: "Jan 10 – 20, 2007", "10:00 – 11:30 AM" (ICU4C's DateIntervalFormat).

## Overview

Ranges of dates and times, as ICU4C's DateIntervalFormat: "Jan 10 – 20, 2025", "10:00 – 11:30 AM". The parts
that both ends share are written once. `DateRangeFormatter` takes a field set of DateTimeFormats; a pattern skeleton
("yMMMd") works too.

```swift
import Dates
import DateTimeFormats
import DateIntervals

let first = try PlainDate(year: 2025, month: 1, day: 10, calendar: Gregorian())
let second = try PlainDate(year: 2025, month: 1, day: 20, calendar: Gregorian())
print(DateRangeFormatter(DateFieldSet.yearMonthDay(), locale: .en).format(first, second))   // Jan 10 – 20, 2025
```

### Data

The date names and patterns and the interval patterns of the locale and calendar (dates/names, dates/patterns,
dates/intervals, numbers, regions/preferences).
