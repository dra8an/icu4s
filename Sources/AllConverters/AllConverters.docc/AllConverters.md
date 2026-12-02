# ``AllConverters``

All the converters in one import: the products Converters, TableConverters and StatefulConverters.

## Overview

For an app that opens converters by names from outside (the charset of a file or of a message), which may be any of
ICU4C's converters.

```swift
import AllConverters
import Core

let converter = Converter(named: "ISO-2022-JP", names: ConverterNames.table, tables: ConverterTables.table)!
print(try converter.encode("日本"))   // [27, 36, 66, 70, 124, 75, 92, 27, 40, 66]
```

### Data

As TableConverters.
