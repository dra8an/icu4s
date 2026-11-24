# ``Numbers``

`DecimalNumber` and its small formatters (decimal, percent, scientific), as ICU4X has them: each one does one thing and loads only its data; the output of ICU4C's NumberFormatter.

## Overview

`DecimalNumber`, a decimal number with the zeros that it shows, and the small number formatters, as ICU4X has
them: decimal, percent and scientific. Each formatter does one thing and loads only its data; the output is that of
ICU4C's NumberFormatter.

```swift
import Numbers

print(DecimalFormatter(locale: .de).format(DecimalNumber("1234.5")!))   // 1.234,5
print(PercentFormatter(locale: .en).format(DecimalNumber(12)))   // 12%
print(ScientificFormatter(locale: .en).format(DecimalNumber(1234)))   // 1.234E3
```

### Data

The numbers of the locale: its symbols, digits and patterns (the kind numbers).
