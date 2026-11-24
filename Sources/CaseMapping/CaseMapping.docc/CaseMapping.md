# ``CaseMapping``

Lower, upper and title case, folding.

## Overview

Lowercase, uppercase, title case and case folding with the rules of the language, as ICU4C's ucasemap:
Turkish dotless ı, the German ß, Dutch ĳ, Greek accents. `CaseMapper` maps a whole text; `TitlecaseMapper` puts the
start of each segment in title case, with word boundaries from Segmentation or your own.

```swift
import CaseMapping

print(CaseMapper().uppercase("Straße", locale: "de"))   // STRASSE
print(CaseMapper().lowercase("TITLE", locale: "tr"))   // tıtle
print(TitlecaseMapper().titlecaseSegment("ĳsselmeer", locale: "nl"))   // Ĳsselmeer
```

### Data

The case properties (the kind casemap; title case also casemap/title), the same in every locale: the methods take
the locale.
