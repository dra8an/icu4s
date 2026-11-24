# ``Numbers``

`DecimalNumber` and its small formatters (decimal, percent, scientific), as ICU4X has them: each one does one thing and loads only its data; the output of ICU4C's NumberFormatter.

## Overview

`DecimalNumber`, a decimal number with the zeros that it shows, and the small number formatters, as ICU4X has
them: decimal, percent and scientific. Each formatter does one thing and loads only its data; the output is that of
ICU4C's NumberFormatter.

```swift
import Numbers

print(DecimalFormatter(locale: .de).format(1234.5))   // 1.234,5
print(PercentFormatter(locale: .en).format(12))   // 12%
print(ScientificFormatter(locale: .en).format(1234))   // 1.234E3

// A DecimalNumber chooses the digits: rounded at the hundredths, 1234.5 shows 2 of them.
var price = DecimalNumber("1234.5")!
price.round(at: -2)
print(DecimalFormatter(locale: .de).format(price))   // 1.234,50
```

### Data

The numbers of the locale: its symbols, digits and patterns (the kind numbers).
