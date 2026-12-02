# ``SegmentationDictionaries``

The words of Thai, Lao, Burmese and Khmer, which are written without spaces: ICU4C's dictionaries and its engines.

## Overview

ICU4C divides a run of these scripts into words with a dictionary of each language. The word and line segmenters of
the module Segmentation do the same when the app's data has the dictionary of the language: the data tool ships it when
the app's locales have that language (th, lo, my, km; Thai 126 KB, Lao 163 KB, Burmese 254 KB, Khmer 446 KB), and the
app lists this product, whose engine the app's data then calls. Without them, a run of these scripts is one word, as the
rules alone give it. Transliteration's break transliterator (Thai-Latin) uses them too. Chinese and Japanese are the
product SegmentationDictionariesCJ, which this engine calls when the app lists it and its data has their dictionary.

```swift
import Segmentation
import SegmentationDictionaries

let words = WordSegmenter(locale: .th)
print(words.segment("ปฏิญญาสากลว่าด้วยสิทธิมนุษยชน").count)   // 8
```

The start and the ends of 7 words: ปฏิญญา, สากล, ว่า, ด้วย, สิทธิ, มนุษย, ชน.

### Data

The dictionary of each language that the app's locales have (the kind segmentation/dictionaries), with nothing to
configure.
