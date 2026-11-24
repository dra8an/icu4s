# ``DatePatterns``

Date formatting with patterns, the pattern generator, time zones, date names, the Gregorian-based calendars.

## Overview

Date formatting with ICU4C's patterns and styles: `DatePatternFormatter` for a style ("long date, short time") or
a pattern ("EEEE d. MMMM"), the pattern generator for skeletons, time zones and their names, the names of months and
days, and the Gregorian calendar with those built on it (Buddhist, Japanese, ROC, ISO 8601).

```swift
import Core
import DatePatterns

let formatter = DateFormat.tables.formatter(date: .long, time: .short, calendar: .gregorian, in: .de)
print(formatter.format(secondsSince1970: 1_763_904_800, in: TimeZones.table.zone(.europe_berlin)))   // 23. November 2025 um 14:33
print(DateNames.table.names(for: .gregorian, in: .de).months().prefix(3))   // ["Januar", "Februar", "März"]
```

### Data

The date names and patterns of the locales and calendars that the code names (dates/names, dates/patterns), the
numbers and region preferences of the locale, and the rules and names of the time zones (zones/rules, zones/names).
A zone known only at run time ships those of the regions of the app's locales, unless `icu-data.json` lists them:
`{"keys": {"zone": ["Europe/Berlin"]}}`.
