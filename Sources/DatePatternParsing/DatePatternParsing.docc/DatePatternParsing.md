# ``DatePatternParsing``

Dates read back as `DatePatternFormatter` writes them: `DatePatternParser`.

## Overview

A parser takes the same pattern, styles or skeleton, calendar and locale as its formatter, and reads strictly, as
ICU4C's `SimpleDateFormat` with `setLenient(false)` and its 4 leniencies off (compared in every locale and calendar by
`Scripts/verify-icu4c.sh dateparse`): the pattern's literals as they are (a space of the pattern needs one in the
text), the locale's names without regard to case, a number for each numeric field. An impossible date is no date. A
year of 2 digits needs the window that the parser is given (`twoDigitYearStart`); nothing depends on the clock. The
result is the point in time, at the text's offset from UTC or the one given. A product of its own: an app that only
formats carries none of it.

```swift
import DatePatterns
import DatePatternParsing

let parser = DatePatternParser(date: .medium, calendar: .gregorian, locale: "en")
print(parser.parse("Jan 5, 2025")!)   // 1736035200.0
print(parser.parse("Feb 30, 2025") == nil)   // true
```

Not read yet (`parse` gives nil): zone names (a zone is read as an offset: "GMT+1", "+01:00"), the week fields (Y, w,
W, F, g), and numbers written by rules or by code (Hebrew and Roman numerals, Chinese day numerals).

### Data

The date data of the locale, as its formatter's.
