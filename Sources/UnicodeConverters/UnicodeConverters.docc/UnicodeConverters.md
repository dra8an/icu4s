# ``UnicodeConverters``

The converters of the forms of Unicode (UTF-8, UTF-16, UTF-32, CESU-8), Latin-1 and ASCII.

## Overview

The converters that need no data and no states, as constants of `Converter` (`Converter.utf8`, `Converter.utf16LE`,
`Converter.latin1`, ...), with ICU4C's byte order marks and its variants for Java's charsets ("UTF-16,version=1").
An app that only reads or writes Unicode text lists this product and Converters. With TableConverters,
`Converter(named:)` opens them by any of their names ("utf8", "UnicodeBig") when the app lists this product too
(AllConverters has it); without it, such a name opens nothing.

```swift
import Converters
import UnicodeConverters

print(try Converter.utf16BE.encode("Grüße"))   // [0, 71, 0, 114, 0, 252, 0, 223, 0, 101]
print(try Converter.utf8.decode([0xE2, 0x82, 0xAC]))   // €
```

### Data

None.
