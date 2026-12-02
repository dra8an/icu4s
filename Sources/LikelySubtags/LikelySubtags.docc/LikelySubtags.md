# ``LikelySubtags``

The likely region of a language, for a locale identifier with no region that the app's data does not have.

## Overview

ICU4C finds the week and the hour cycle of an identifier with no region by its likely subtags: "dv" is Divehi of the
Maldives, "und-Hira" Japanese of Japan, "en-Shaw" English of the United Kingdom. The app's data has these values for its
own locales already; an identifier that the data does not have otherwise takes those of the locale it falls back to.
List the product LikelySubtags in the app's dependencies and ask for its data in `icu-data.json`: the date modules then
take the week and the hour cycle of the likely region, as ICU4C does. Nothing else calls this product.

```swift
import DatePatterns
import LikelySubtags

let formatter = DatePatternFormatter(pattern: "c", calendar: .gregorian, locale: "und-Hira")
print(formatter.format(secondsSince1970: 1_704_445_623))   // 6
```

A Friday is day 6 of a week that starts on Sunday, as in Japan; without the likely regions it is day 5, as in the world.

### Data

The likely regions of CLDR's likely subtags (12.9 KB, a key of the kind regions/preferences), only when
`icu-data.json` asks for them:

```json
{"keys": {"likely-subtags": ["on"]}}
```
