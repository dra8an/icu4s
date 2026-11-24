# ``Collation``

The order of strings in a language: compare, sort keys (ICU4C's order and data). An app that does not sort Han text can take ICU4C's smaller root, 400 KB less: `{"keys": {"collation-root": ["implicithan"]}}` in `icu-data.json` (Han in code point order, as ICU4X's default).

## Overview

Compares and sorts strings in the order of a language, as ICU4C's Collator and ICU4X's: "ä" after "a" in German,
after "z" in Swedish. `Collator` has ICU4C's options (strength, ignoring punctuation, case first, numeric order) and
collation types (phone book, pinyin, stroke, ...), and gives sort keys for sorting many strings.

```swift
import Collation

let swedish = Collator(locale: .sv)
print(["ä", "a", "z"].sorted(by: swedish.areInIncreasingOrder))   // ["a", "z", "ä"]
print(Collator(locale: .de).compare("ä", "z"))   // ascending
```

### Data

The root collation and the tailorings of the locales that the code names or the app's localizations (collation,
normalization). The root is about 600 KB; an app that does not sort Han text can take ICU4C's smaller root, about
400 KB less: `{"keys": {"collation-root": ["implicithan"]}}` in `icu-data.json`.
