# ``DateTimeParsing``

The values of the field sets read back as `DateTimeFormatter` writes them: `DateTimeParser`.

## Overview

`DateTimeParser` takes the field set, calendar and locale of a `DateTimeFormatter` and reads its texts strictly (as
`DatePatternParser`), with each pattern that the formatter writes. `parse` gives the field set's value: a `PlainDate`
for a date with its year (`.yearMonthDay`, `.yearMonthDayWeekday`), a `PlainTime` for a time, a `PlainDateTime` for
both, in the calendar asked for (the same day). The field sets with no such value (`.monthDay`, `.yearMonth`, a
weekday alone) and the zoned ones have no `parse` yet.

```swift
import Dates
import DateTimeFormats
import DateTimeParsing

let parser = DateTimeParser(.yearMonthDay(.long), locale: "de")
print(parser.parse("5. Januar 2025", calendar: Gregorian())!)   // gregorian: 2025-M01-5
```

### Data

The date data of the locale, as its formatter's.
