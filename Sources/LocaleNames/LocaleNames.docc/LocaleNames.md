# ``LocaleNames``

The display name of a locale and of its parts: "English (United States)", "Chinese (Traditional, Taiwan)".

## Overview

The display name of a whole locale, as ICU4C's LocaleDisplayNames: "Chinese (Traditional, Taiwan)", with the
dialect names where the locale has them ("British English").

```swift
import Core
import LocaleNames

print(LocaleDisplayNames.tables.names(in: .en).localeDisplayName("zh-Hant-TW") ?? "-")   // Chinese (Traditional, Taiwan)
```

### Data

The names of languages, scripts and regions and the locale patterns of the locale (names/languages, names/scripts,
names/regions, names/locales).
