# ``DatePatterns``

Date formatting with patterns, the pattern generator, time zones, date names, the Gregorian-based calendars.

## Overview

Date formatting with ICU4C's patterns and styles: `DatePatternFormatter` for a style ("long date, short time") or
a pattern ("EEEE d. MMMM"), the pattern generator for skeletons, time zones and their offsets, the names of months and
days, and the Gregorian calendar with those built on it (Buddhist, Japanese, ROC, ISO 8601). The names of time zones
("Mitteleuropäische Normalzeit", "PT", "Berlin") are the product TimeZoneNames: without it, a pattern's zone field is the
zone's offset ("GMT+01:00").

```swift
import Core
import DatePatterns

let formatter = DatePatternFormatter(date: .long, time: .short, calendar: .gregorian, locale: .de)
print(formatter.format(secondsSince1970: 1_763_904_800, in: TimeZoneRules(.europe_berlin)))   // 23. November 2025 um 14:33
print(CalendarNames(for: .gregorian, locale: .de).months().prefix(3))   // ["Januar", "Februar", "März"]
```

### Data

The date names and patterns of the locales and calendars that the code names (dates/names, dates/patterns), the
numbers and region preferences of the locale, and the rules of the time zones (zones/rules; their names, zones/names,
only with the product TimeZoneNames).
A zone known only at run time ships those of the regions of the app's locales, unless `icu-data.json` lists them:
`{"keys": {"zone": ["Europe/Berlin"]}}`.
