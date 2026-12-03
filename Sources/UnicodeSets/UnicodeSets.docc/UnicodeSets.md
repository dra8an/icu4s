# ``UnicodeSets``

UnicodeSet: sets of code points and strings, ICU4C's patterns.

## Overview

Sets of code points and strings with ICU4C's pattern syntax: `UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]")`,
properties, ranges, set operations, strings.

```swift
import UnicodeSets

let greekCapitals = try UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]")
print(greekCapitals.count, greekCapitals.contains("Ω"), greekCapitals.contains("ω"))   // 123 true false
```

### Data

For a pattern written in the code, the data tool ships the set itself, and the app carries no code of properties.
A pattern made at run time with property queries ("[:Lu:]", "\p{Script=Greek}") needs the product
UnicodePropertySource in the app's target: the data tool then ships the properties and the query code; without it,
such a query is an error that says so (the data tool notes it too).
