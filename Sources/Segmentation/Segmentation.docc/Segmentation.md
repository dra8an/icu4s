# ``Segmentation``

Grapheme clusters, words, sentences, lines (ICU4C's break rules).

## Overview

Grapheme clusters, words, sentences and line breaks, as ICU4C's break iterators with its rules (UAX #29, #14):
`GraphemeClusterSegmenter`, `WordSegmenter`, `SentenceSegmenter`, `LineSegmenter`. Words and lines of Thai, Lao,
Khmer and Burmese use ICU4C's dictionaries with the product SegmentationDictionaries, Chinese and Japanese with
SegmentationDictionariesCJ; without them, by the rules alone. No sentence break after abbreviations ("Mr."): the
product SentenceAbbreviations.

```swift
import Segmentation

let text = "Hello, world. How are you?"
print(WordSegmenter(locale: .en).segments(text).filter { $0.type != .none }.map { String(text[$0.range]) })   // ["Hello", "world", "How", "are", "you"]
print(SentenceSegmenter(locale: .en).segment(text).count)   // 3
```

### Data

The rules of each kind of segmentation that the code uses (segmentation/grapheme, /word, /sentence, /line), with a
locale's own rules where it has them.
