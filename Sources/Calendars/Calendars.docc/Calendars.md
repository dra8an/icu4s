# ``Calendars``

The functions of the calendars that are not built on the Gregorian calendar.

## Overview

Date formatting in the calendars that are not built on the Gregorian calendar: Hebrew, Chinese, Dangi, Coptic,
Ethiopian, Persian, Indian and the Islamic calendars. The formatters of DateTimeFormats and DatePatterns take a
calendar by its identifier (`.hebrew`); this product holds the code that computes the fields of these calendars, so
an app that names one links it, and an app that names none does not.

```swift
import Dates
import DateTimeFormats
import Calendars

let day = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Asia/Jerusalem", calendar: Hebrew())
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), calendar: .hebrew, locale: .he).format(day))   // 3 בכסלו 5786
```

### Data

The names and patterns of the calendars that the code names (dates/names, dates/patterns, with the key calendar),
in the app's locales.
