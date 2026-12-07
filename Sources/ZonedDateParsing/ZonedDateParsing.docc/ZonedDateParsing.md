# ``ZonedDateParsing``

`ZonedDateTime` from its machine form, RFC 9557.

## Overview

`ZonedDateTime(rfc9557:calendar:)` reads an instant with its time zone ("2025-01-05T10:07:03+01:00[Europe/Berlin]"), as
Temporal's `ZonedDateTime.from`: the zone is a name in brackets, with the rules of the app's data; an offset must be the
zone's at that time (else nil), "Z" gives the time in UTC, and without either the local time is taken in the zone. A
product apart from DateParsing, so that an app that reads only plain dates does not carry DateTimeFormats.

```swift
import Dates
import DateTimeFormats
import ZonedDateParsing

let zoned = ZonedDateTime(rfc9557: "2025-01-05T10:07:03+01:00[Europe/Berlin]", calendar: Gregorian())!
print(zoned.secondsSince1970)   // 1736068023.0
print(ZonedDateTime(rfc9557: "2025-01-05T10:07:03+02:00[Europe/Berlin]", calendar: Gregorian()) == nil)   // true
```

### Data

The rules of the zones the texts name (the data tool ships them when an app reads zones by name at run time).
