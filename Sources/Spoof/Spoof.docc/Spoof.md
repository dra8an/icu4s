# ``Spoof``

Spoof checking, UTS #39: skeletons, confusable identifiers.

## Overview

Spoof checking (UTS #39), as ICU4C's SpoofChecker: the skeleton of an identifier, whether two identifiers look
alike ("paypal" in Latin and in Cyrillic), and the checks of one identifier (mixed scripts, invisible marks, mixed
digits).

```swift
import Spoof

let spoof = SpoofChecker()
print(spoof.skeleton("ℌello"))   // Hello
print(spoof.areConfusable("paypal", "\u{440}\u{430}\u{443}\u{440}\u{430}l") == .mixedScriptConfusable)   // true
```

### Data

The confusables and identifier data (spoof) and normalization, the same in every locale.
