# ``SpelledOutDecimalNumbers``

A `DecimalNumber` in words: `SpelledOutNumberFormatter.format(_:)` for the number type of Numbers.

## Overview

The glue of two products: a spell-out app that takes only `Int` and `Double` does not carry Numbers, and a number app
does not carry the spell-out. As ICU4C's `RuleBasedNumberFormat` writes a decimal quantity: a whole number within 64
bits by the rules of whole numbers; one that rounds into 64 bits as a `Double`; a larger one with the locale's decimal
format.

```swift
import Numbers
import SpelledOutNumbers
import SpelledOutDecimalNumbers

let english = SpelledOutNumberFormatter(locale: .en)!
print(english.format(DecimalNumber("1234")!))   // one thousand two hundred thirty-four
print(english.format(DecimalNumber("123456789012345678901234567890")!))   // 123,456,789,012,345,678,901,234,567,890
```

### Data

The data of SpelledOutNumbers; the number symbols of the locale for the decimal format.
