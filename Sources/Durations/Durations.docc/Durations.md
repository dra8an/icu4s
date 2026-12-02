# ``Durations``

Durations in a locale's words or as a clock shows them: ICU4C's MeasureFormat with the fields of a duration.

## Overview

A ``Duration`` holds its fields as plain numbers (years to nanoseconds). A ``DurationFormatter`` writes the fields
that are not 0, each with its unit, in the locale's long, short or narrow width, joined by the locale's list of units;
in the digital style, hours, minutes and seconds as a clock shows them, with CLDR's patterns ("1:05:47", or "1.05.47"
in Finnish). Built on the mixed measures of the module Units; checked against ICU4C's
MeasureFormat::formatMeasures in every locale.

```swift
import Durations

let duration = Duration(hours: 1, minutes: 5, seconds: 47)
print(DurationFormatter(locale: .en, style: .long).format(duration))      // 1 hour, 5 minutes, 47 seconds
print(DurationFormatter(locale: .en, style: .short).format(duration))     // 1 hr, 5 min, 47 sec
print(DurationFormatter(locale: .en, style: .narrow).format(duration))    // 1h 5m 47s
print(DurationFormatter(locale: .en, style: .digital).format(duration))   // 1:05:47
print(DurationFormatter(locale: .de, style: .long).format(Duration(days: 2, hours: 6)))   // 2 Tage, 6 Stunden
```

### Data

The 10 units of a duration in the app's locales (the kind units), the list patterns of units and the patterns of
durations in numbers, with nothing to configure.
