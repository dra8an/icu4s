# ``Dates``

Dates as values (`PlainDate`) and date arithmetic as ICU4X does it: a duration added under the rules of ECMAScript Temporal.

## Overview

Dates as values, in any calendar (`PlainDate<Gregorian>`, `PlainDate<Hebrew>`), and their arithmetic as ECMAScript
Temporal and ICU4X have it: adding years, months, weeks and days, and the duration between two dates. A date can
be converted to another calendar: the same day.

```swift
import Dates

let date = try PlainDate(year: 2024, month: 1, day: 31, calendar: Gregorian())
let later = try date.added(.forMonths(1))
print(later)   // gregorian: 2024-M02-29
print(date.until(later).days)   // 29
print(date.converting(to: Hebrew()))   // hebrew: 5784-M05-21
```

### Data

None: the calendars compute their dates.
