# ``Titlecasing``

Title case of a whole text, word by word, as ICU4C's u_strToTitle.

## Overview

`TitlecaseMapper.titlecase(_:locale:)` finds the words of the text with the locale's `WordSegmenter` and puts each in
title case by the rules of the language: its first letter in title case, the rest in lower case. A module of its own,
so that the modules CaseMapping and Segmentation do not depend on each other; it is all inlined into the app.

```swift
import CaseMapping
import Titlecasing

let mapper = TitlecaseMapper()
print(mapper.titlecase("the river ijssel in the netherlands", locale: .nl))   // The River IJssel In The Netherlands
print(mapper.titlecase("ŞEHİR İSTANBUL", locale: .tr))   // Şehir İstanbul
```

### Data

The word rules of the locale (segmentation/word) and the data of title case (casemap, casemap/title).
