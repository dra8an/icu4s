# ``RelativeDateStyles``

The relative styles of the date format: "today", "yesterday, 10:30" (ICU4C's UDAT_FULL_RELATIVE ...).

## Overview

Date formatting with relative days, as ICU4C's relative date styles: "yesterday, 2:33 PM", "today", "tomorrow"
where the date is near, the style's date otherwise.

```swift
import Core
import RelativeDateStyles

let formatter = RelativeDateStyleFormat.tables.formatter(date: .long, time: .short, among: [.gregorian], inLocaleIdentifier: "en")!
let now = 1_763_904_800.0
print(formatter.format(secondsSince1970: now - 86_400, in: TimeZones.table.zone(.europe_berlin), now: now))   // yesterday, 2:33 PM
```

### Data

The date names and patterns and the relative texts of the locale (dates/names, dates/patterns, dates/relative),
and the rules of the zone.
