# ``LocaleTransforms``

Likely subtags and canonical forms of a `Locale`: `maximized()`, `minimized(favoringScript:)` and `canonicalized()`.

## Overview

UTS #35's Add Likely Subtags, Remove Likely Subtags and canonicalization, with CLDR's likely subtags and aliases (as
ICU4C's addLikelySubtags, minimizeSubtags and canonicalize, and ICU4X's LocaleExpander and LocaleCanonicalizer). Each
returns a new `Locale`; the extensions stay.

```swift
import Locales
import LocaleTransforms

let taiwan = try Locale("zh-TW")
print(taiwan.maximized())                                  // zh-Hant-TW
print(try Locale("zh-Hant-TW").minimized())                // zh-TW
print(try Locale("zh-Hant-TW").minimized(favoringScript: true))   // zh-Hant
print(try Locale("und-Thai").maximized())                  // th-Thai-TH
print(try Locale("iw-u-ca-hebrew").canonicalized())        // he-u-ca-hebrew
print(try Locale("sh").canonicalized())                    // sr-Latn
```

### Data

The kind locales/transforms, in an app that calls one of these: CLDR's 7,868 likely subtags (22,660 bytes) and its
aliases of languages, scripts, regions, variants, subdivisions and the values of -t- fields (10,131 bytes).
