# ``DisplayNames``

The display names of languages, of scripts and of regions: "German", "Latin", "Japan".

## Overview

The names of languages, scripts and regions in a locale: "Japanisch" for "ja" in German, "Cyrillic" for "Cyrl".
One type for each kind of code, as in ICU4X: `LanguageDisplayNames`, `ScriptDisplayNames`, `RegionDisplayNames`.
`DisplayNameOptions` chooses the short forms and the capitalization.

```swift
import Core
import DisplayNames

print(LanguageDisplayNames(locale: .de).name(for: "ja") ?? "-")   // Japanisch
print(ScriptDisplayNames(locale: .en).name(for: "Cyrl") ?? "-")   // Cyrillic
print(RegionDisplayNames(locale: .de)["JP"] ?? "-")   // Japan

var short = DisplayNameOptions()
short.shortNames = true
print(RegionDisplayNames(locale: .en, options: short)["US"] ?? "-")   // US
```

### Data

The names of the kinds that the code uses (names/languages, names/scripts, names/regions) in the locales it names
and the app's localizations.
