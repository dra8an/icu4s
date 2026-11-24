# ``AlphabeticIndexes``

The alphabetic index: the labels of an index of names, and the bucket of a name.

## Overview

The labels of an index of names in a locale, as a contact list shows them ("A", "B", ... "Z", and "…" for what is
before, between or after the letters), and the bucket of each name, as ICU4C's AlphabeticIndex. `AlphabeticIndex`
sorts the names of each bucket with the locale's collation; `init(addingEnglishLabelsTo:)` adds the labels A to Z
to a locale of another script.

```swift
import AlphabeticIndexes

let index = AlphabeticIndex(locale: .de)
for section in index.sections(of: ["Abel", "Ärger", "Bach", "Zoe"], name: { $0 }) where !section.items.isEmpty {
    print(section.label, section.items)
}
// A ["Abel", "Ärger"]
// B ["Bach"]
// Z ["Zoe"]
```

### Data

The labels of the locale (the kind alphaindex) and its collation (collation, normalization), for the locales that
the code names and the app's localizations. `init(addingEnglishLabelsTo:)` also ships alphaindex/english.
