# ``SegmentationDictionariesCJ``

The words of Chinese and Japanese: ICU4C's dictionary (cjdict) and its CjkBreakEngine.

## Overview

ICU4C divides a run of Han, hiragana and katakana into words with one dictionary of word costs, the segmentation with
the lowest total cost, and a cost for each run of katakana; a run that is not in NFKC (half-width katakana, compatibility
ideographs) is matched in NFKC. The word and line segmenters of the module Segmentation do the same when the app's data
has the dictionary: the data tool ships it (2.0 MB) and the tables of NFKC when the app's locales have Chinese,
Japanese or Cantonese (zh, ja, yue), and the app lists this product and SegmentationDictionaries, whose engine calls
this one. Without them, each Han or kana character is a word of its own, as the rules alone give it.

```swift
import Segmentation
import SegmentationDictionaries
import SegmentationDictionariesCJ

let words = WordSegmenter(locale: .ja)
print(words.segment("日本語の文章を単語に分けます").count)   // 9
```

The start and the ends of 8 words, as ICU4C: 日本語, の, 文章, を, 単語, に, 分け, ます.

Not ported: Japanese phrase breaking (the line keyword lw=phrase), which ICU4C does with a model of its own
(MlBreakEngine).

### Data

The dictionary of Chinese and Japanese (an entry of ja, zh, zh-Hant, yue, yue-Hans in the kind
segmentation/dictionaries) and the kinds normalization and normalization/compat, with nothing to configure.
