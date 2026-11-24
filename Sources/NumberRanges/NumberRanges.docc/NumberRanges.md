# ``NumberRanges``

Ranges of numbers with the small formatters: "3–5", "€3–5", "3–5 meters", "~5".

## Overview

Ranges of numbers with the small formatters, as ICU4C's NumberRangeFormatter: "3–5", "€3.00 – €5.00", "~5"; what both
ends share is written once.

```swift
import Numbers
import Currencies
import NumberRanges

print(DecimalFormatter(locale: .en).formatRange(DecimalNumber(3), DecimalNumber(5)))   // 3–5
print(CurrencyFormatter(currency: .eur, locale: .en).formatRange(DecimalNumber(3), DecimalNumber(5)))   // €3.00 – €5.00
```

### Data

The data of the formatter, and the range patterns of the locale (in numbers).
