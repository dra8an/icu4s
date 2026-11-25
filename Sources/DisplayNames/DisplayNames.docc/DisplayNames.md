# ``DisplayNames``

The display names of languages, of scripts and of regions: "German", "Latin", "Japan".

## Overview

The names of languages, scripts and regions in a locale: "Japanisch" for "ja" in German, "Cyrillic" for "Cyrl".
`DisplayNameOptions` chooses the short forms and the capitalization.

```swift
import Core
import DisplayNames

print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: "ja") ?? "-")   // Japanisch
print(CodeNames(scripts: DisplayNameOptions(), locale: .en).name(for: "Cyrl") ?? "-")   // Cyrillic
```

### Data

The names of the kinds that the code uses (names/languages, names/scripts, names/regions) in the locales it names
and the app's localizations.
