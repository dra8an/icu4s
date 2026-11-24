# ``NumberSkeletons``

ICU4C's number skeletons ("percent .00", "compact-short currency/EUR") and the full settings of its NumberFormatter.

## Overview

The full settings of ICU4C's NumberFormatter (`NumberOptions`), from code, from a number skeleton
("percent .00", "compact-short currency/EUR") or from a DecimalFormat pattern.

```swift
import Core
import NumberSkeletons

let formatter = NumberFormat.tables.formatter(NumberOptions(skeleton: "percent .00")!, in: .de)
print(formatter.format(12.5))   // 12,50 %
```

### Data

The numbers of the locale, and the data of the units, currencies and compact notation that the settings use.
