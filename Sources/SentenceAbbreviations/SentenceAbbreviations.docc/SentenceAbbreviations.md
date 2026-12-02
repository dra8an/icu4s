# ``SentenceAbbreviations``

No sentence break after an abbreviation such as "Mr." or "Ph.D.": CLDR's segmentation suppressions, as ICU4C's keyword
ss=standard.

## Overview

The sentence rules end a sentence at "Mr. Smith", since a full stop and a space come before a capital letter. With this
product, `SentenceSegmenter(locale:breaksAfterAbbreviations:)` with `false` leaves out each such boundary that comes
after one of the locale's abbreviations, as ICU4C's FilteredBreakIteratorBuilder does. CLDR has lists for German,
English, Spanish, French, Italian, Portuguese and Russian; any other locale breaks as `SentenceSegmenter(locale:)`.

```swift
import Segmentation
import SentenceAbbreviations

let text = "He met Mr. Smith yesterday. They talked."
print(SentenceSegmenter(locale: .en).segment(text).count)                                   // 4
print(SentenceSegmenter(locale: .en, breaksAfterAbbreviations: false).segment(text).count)   // 3
```

The second segmenter finds 2 sentences instead of 3: none ends after "Mr.".

### Data

The list of each locale of the app that has one (the kind segmentation/sentence/abbreviations, 6 KB for all 7), with
nothing to configure. An app that does not use this product gets none of it.
