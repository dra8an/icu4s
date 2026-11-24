# ``Normalization``

NFC, NFD, NFKC, NFKD, and ICU4C's FCD and FCC; `quickCheck` and `isNormalized`.

## Overview

Unicode normalization: NFC, NFD, NFKC, NFKD, and ICU4C's FCD and FCC, with the quick check and `isNormalized`
(UAX #15, ICU4C's Normalizer2).

```swift
import Normalization

print(DecomposingNormalizer.nfd().normalize("é").unicodeScalars.count)   // 2
print(ComposingNormalizer.nfc().normalize("e\u{301}").unicodeScalars.count)   // 1
print(ComposingNormalizer.nfc().isNormalized("é"))   // true
```

### Data

The decompositions and compositions (normalization; NFKC and NFKD also normalization/compat), the same in every
locale.
