# ``Transliteration``

ICU4C's transliterators ("Greek-Latin", "Any-Latin; Latin-ASCII", rules), with ICU4C's rules as data.

## Overview

ICU4C's transliterators, with ICU4C's rules as data: between scripts ("Greek-Latin", "Any-Latin"), to ASCII
("Latin-ASCII"), case and normalization forms, and your own rules.

```swift
import Transliteration

let toASCII = try Transliterator([.anyLatin, .latinASCII])
print(toASCII.transliterate("Ελληνικά"))   // Ellenika
print(toASCII.transliterate("Москва"))   // Moskva
```

### Data

The rules of the transliterators that the code names, and the properties, normalization and case data that their
rules use.
