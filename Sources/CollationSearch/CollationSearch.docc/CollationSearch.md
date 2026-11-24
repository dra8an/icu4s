# ``CollationSearch``

Search with a collator, as ICU4C's usearch: `collator.firstRange(of: "muller", in: text)`, `lastRange`, `ranges`, `contains` ("muller" finds "Müller" at primary strength).

## Overview

Search with a collator, as ICU4C's usearch: the matches follow the collator's strength, so at primary strength
"muller" finds "Müller" and "MULLER". A match starts and ends on characters, never inside one ("e" is not found in
"é").

```swift
import Collation
import CollationSearch

let collator = Collator(locale: .de, options: Collator.Options(strength: .primary))
let text = "Herr Müller"
print(collator.firstRange(of: "muller", in: text).map { String(text[$0]) } ?? "-")   // Müller
print(collator.contains("MULLER", in: text))   // true
```

### Data

The collator's data (see Collation); the search adds no data, about 32 KB of code.
