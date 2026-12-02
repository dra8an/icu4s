# ``Converters``

The `Converter` type, its conversions, callbacks and settings, and the forms of Unicode (UTF-8, UTF-16, UTF-32,
CESU-8), Latin-1 and ASCII.

## Overview

A converter between Unicode and a charset, with ICU4C's substitution, fallbacks and errors (`Converter`). This product
has the converters that need no data and no states: an app that only reads or writes Unicode text links it alone. The
converters with a mapping table (windows-1252, Shift_JIS, ...) and opening a converter by its name are the product
TableConverters; ISO-2022, HZ, ISCII, LMBCS, compound text, SCSU, BOCU-1, UTF-7 and IMAP are StatefulConverters;
AllConverters imports all three (overnight T11, decision 211).

```swift
import Converters

print(try Converter.utf8.decode([0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65]))   // Grüße
print(try Converter.latin1.encode("Grüße"))   // [71, 114, 252, 223, 101]
```

### Data

None.
