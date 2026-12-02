# ``StatefulConverters``

The converters with states: ISO-2022 (JP, KR, CN), HZ, ISCII, LMBCS, X11 compound text, SCSU, BOCU-1, UTF-7 and the
modified UTF-7 of IMAP.

## Overview

The constants of the algorithmic ones (`Converter.utf7`, `.scsu`, `.bocu1`, `.imapMailboxName`, ...) are here; the
ones that read the tables of other converters (ISO-2022, HZ, LMBCS, compound text) open by their names through the
product TableConverters, whose names reach this product when the app links it.

```swift
import StatefulConverters

print(try Converter.utf7.encode("Hi Mom -☺-!"))   // [72, 105, 32, 77, 111, 109, 32, 45, 43, 74, 106, 111, 45, 45, 33]
print(try Converter.scsu.decode([0x12, 0x9C, 0xBE, 0xC1]))   // Мос
```

### Data

None for the algorithmic ones; ISO-2022, HZ, LMBCS and compound text read the tables of the product TableConverters.
