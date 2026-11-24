# ``Lists``

Lists: "a, b, and c".

## Overview

Lists in the words of a language, as ICU4X's ListFormatter: "Anna, Ben und Clara", "tea or coffee"; and-lists,
or-lists and unit lists in 3 widths, with the range of each item in the text.

```swift
import Lists

print(ListPatternFormatter(locale: .de).format(["Anna", "Ben", "Clara"]))   // Anna, Ben und Clara
print(ListPatternFormatter(.or, locale: .en).format(["tea", "coffee"]))   // tea or coffee
```

### Data

The list patterns of the locale (the kind lists).
