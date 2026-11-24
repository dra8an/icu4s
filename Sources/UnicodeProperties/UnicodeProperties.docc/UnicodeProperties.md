# ``UnicodeProperties``

The Unicode properties, a data kind for each (ICU4C's values and names).

## Overview

The Unicode properties of the code points, with ICU4C's values and names: binary properties (Alphabetic,
White_Space, ...), enumerated ones (Script, General_Category, Line_Break, ...) and their ranges.

```swift
import UnicodeProperties

print(EnumeratedProperty.script.value("α") == .greek)   // true
print(BinaryProperty.alphabetic.contains("7"))   // false
```

### Data

Each property is a data kind of its own (properties/...): an app gets only the properties that its code uses.
