# ``SpoofBidi``

The bidi skeleton of spoof checking (UTS #39 section 4; ICU4C's uspoof_getBidiSkeleton, uspoof_areBidiConfusable): whether two texts that mix right-to-left and left-to-right look the same.

## Overview

The bidi skeleton of spoof checking (UTS #39 section 4): whether two identifiers that mix right-to-left and
left-to-right text look alike once shown in a paragraph, as ICU4C's uspoof_getBidiSkeleton and
uspoof_areBidiConfusable.

```swift
import Spoof
import SpoofBidi

let spoof = SpoofChecker()
print(spoof.areBidiConfusable("J-2", "J\u{200F}2\u{2013}\u{200F}", direction: .leftToRight) == .singleScriptConfusable)   // true
```

### Data

The bidi properties and the general category (bidi, properties/gc), and the data of Spoof.
