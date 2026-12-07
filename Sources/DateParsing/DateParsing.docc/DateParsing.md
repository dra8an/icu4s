# ``DateParsing``

The date values from their machine forms: ISO 8601 as RFC 9557 extends it.

## Overview

`PlainDate(iso8601:calendar:)`, `PlainTime(iso8601:)` and `PlainDateTime(iso8601:calendar:)` read the forms that
programs exchange ("2025-01-05", "20250105", "+002025-01-05", "10:07:03.5", "2025-01-05T10:07:03+01:00[Europe/Berlin]
[u-ca=hebrew]"), as ICU4X does (its `ixdtf` grammar, Temporal's). Each is nil for a text that is not in the form; no
locale data. The date in the text is ISO's (the proleptic Gregorian calendar), given in the calendar that the caller asks
for; a calendar annotation ("[u-ca=hebrew]") must name that calendar. Text in a locale's own form ("5. Januar 2025") is
the work of a date parser, not of this product. The zoned form is the product ZonedDateParsing.

```swift
import Dates
import DateParsing

print(PlainDate(iso8601: "2025-01-05", calendar: Gregorian())!.weekday)   // Sunday
print(PlainTime(iso8601: "T10:07:03.5")!)   // 10:07:03.5
print(PlainDate(iso8601: "2025-01-05[u-ca=hebrew]", calendar: Hebrew())!.extendedYear)   // 5785
```

### Data

None.
