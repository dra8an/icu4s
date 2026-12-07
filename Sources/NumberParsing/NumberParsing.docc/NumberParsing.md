# ``NumberParsing``

Numbers read back as the number formatters write them: `DecimalParser` and `PercentParser`.

## Overview

A parser is made with the same settings as its formatter, so that it reads what the formatter writes: the locale's
digits and separators, its groups and signs. It parses strictly, as ICU4C's `DecimalFormat` with `setLenient(false)`
(the bar, compared in every locale by `Scripts/verify-icu4c.sh numberparse`): the separators of the locale (or of
ICU4C's strict sets that hold them, "，" for ","), groups of the pattern's sizes, the signs where the pattern has them,
letters without regard to case. `parse` takes the whole text; it gives nil for a text that is not a number of the
formatter's form, and for "NaN" and "∞", which `DecimalNumber` does not have. A product of its own: an app that only
formats carries none of it. Amounts of money: the product CurrencyParsing.

```swift
import Numbers
import NumberParsing

print(DecimalParser(locale: "de").parse("1.234,5")!)   // 1234.5
print(DecimalParser(locale: "de").parse("1,234.5") == nil)   // true
print(PercentParser(locale: "de").parse("12\u{A0}%")!)   // 0.12
```

### Data

The number data of the locale, as its formatter's.
