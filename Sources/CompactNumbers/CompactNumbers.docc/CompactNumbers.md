# ``CompactNumbers``

Compact notation: "1.2K", "1,2 Mio." (`CompactDecimalFormatter`).

## Overview

Numbers in compact notation, as ICU4X's CompactDecimalFormatter: "1.2M", "2,5 Millionen". Short or long forms,
in each locale's words and plural forms.

```swift
import Numbers
import CompactNumbers

print(CompactDecimalFormatter(locale: .en).format(DecimalNumber(1_234_567)))   // 1.2M
print(CompactDecimalFormatter(locale: .de, long: true).format(DecimalNumber(2_500_000)))   // 2,5 Millionen
```

### Data

The numbers of the locale, its compact patterns and its plural rules (numbers, numbers/compact, plurals).
