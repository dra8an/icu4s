# ``Bidi``

The bidirectional algorithm (UAX #9): levels, paragraphs, the visual order of a line.

## Overview

The Unicode bidirectional algorithm (UAX #9) as ICU4C's ubidi: `BidiResolver` resolves the embedding levels of
a text that mixes right-to-left and left-to-right scripts; the result (`BidiText`) gives its paragraphs, the runs of
a line in visual order and the line reordered for display.

```swift
import Bidi

let text = "Order שלום 123"
let bidi = BidiResolver().resolve(text, direction: .leftToRight)
print(bidi.reordered(text.startIndex..<text.endIndex))   // Order 123 םולש
```

### Data

The bidi properties of the code points (the kind bidi), the same in every locale.
