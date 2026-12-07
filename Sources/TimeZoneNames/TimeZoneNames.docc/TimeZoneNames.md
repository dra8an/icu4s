# ``TimeZoneNames``

The names of time zones in date patterns: "Mitteleuropäische Normalzeit", "PT", "Berlin".

## Overview

A date pattern's zone fields with names, as ICU4C's TimeZoneFormat writes them: z (the name at that time: "MEZ",
"Mitteleuropäische Normalzeit"), v (the name for the whole year: "PT", "Pacific Time"), O (the offset in the locale's
words: "GMT+1"), the long form of Z, and V (the city: "Berlin"; the place: "Deutschland (Berlin)"). An app that lists
this product gets them; without it, the date formatters write a zone as its offset ("GMT+01:00"), and the app ships no
names of zones. Nothing to call: the formatters of DatePatterns and DateTimeFormats use it when it is there.

```swift
import Core
import DatePatterns
import TimeZoneNames

let formatter = DatePatternFormatter(pattern: "HH:mm zzzz", calendar: .gregorian, locale: "de")
print(formatter.format(secondsSince1970: 1_704_445_623, in: TimeZoneRules(.europe_berlin)))   // 10:07 Mitteleuropäische Normalzeit
```

### Data

The names of the zones of the app's data in its locales (the kind zones/names).
