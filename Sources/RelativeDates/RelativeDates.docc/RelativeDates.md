# ``RelativeDates``

Relative dates and times: "yesterday", "in 3 days", "last Monday", "2 hours ago" (a port of ICU4C's RelativeDateTimeFormatter).

## Overview

Relative dates and times, as ICU4C's RelativeDateTimeFormatter and ICU4X's RelativeTimeFormatter: "yesterday",
"in 3 days", "last Monday", "2 hours ago", in 3 widths.

```swift
import Numbers
import RelativeDates

print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .en).format(DecimalNumber(-1)))   // yesterday
print(RelativeTimeFormatter(unit: .hour, locale: .de).format(DecimalNumber(3)))   // in 3 Stunden
```

### Data

The relative texts of the locale (dates/relative), its numbers and plural rules.
