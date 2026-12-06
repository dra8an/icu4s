# ``Locales``

A locale identifier of BCP 47 read into its parts (`Locale`).

## Overview

`Locale` reads an identifier such as "sr-Latn-RS-u-ca-gregory" once and gives its parts: the language, script, region
and variants, the keywords and attributes of the Unicode extension (-u-), the transformed-content extension (-t-), other
extensions and private use (-x-). Reading checks the syntax of UTS #35 and gives every part in its canonical case; the
identifier is written back in the canonical syntax. It reads BCP 47 only, as ICU4X's `Locale`: ICU's form
("sr_Latn_RS@calendar=gregorian") is not a locale identifier.

A locale can also be made from its parts, each checked: an ill-formed part throws, as ICU4C's LocaleBuilder reports it.

The formatters take a locale as a `String` or a `LocaleIdentifier`; an app that has read a `Locale` passes its
`identifier`.

```swift
import Locales

let locale = try Locale("SR-latn-rs-u-ca-gregory")
print(locale.language, locale.script ?? "", locale.region ?? "")   // sr Latn RS
print(locale.keywords["ca"] ?? "")                                 // gregory
print(locale.identifier)                                           // sr-Latn-RS-u-ca-gregory

let built = try Locale(language: "es", region: "419", keywords: ["nu": "latn"])
print(built.identifier)                                            // es-419-u-nu-latn
print((try? Locale("en_US")) == nil)                               // true
```

### Data

None. Likely subtags and canonical forms are the product LikelySubtags.
