# ``UnicodePropertySource``

Where property patterns made at run time find the properties: `PropertySource.shipped`, `PropertySource.all`.

## Overview

A pattern or a transliteration rule made at run time ("[:Script=Greek:]", "\p{Lu}") names properties by their names;
a `PropertySource` gives their data: `shipped` has the properties that the data tool gave the app, `all` has every
property (about 509 KB of data in an app that calls it). UnicodeSets and Transliteration use `shipped`: an app that
makes UnicodeSet patterns with property queries at run time lists this product, and `UnicodeSet(pattern:)` then
reaches it through the app's data (an app whose patterns are all literals does not need it).

```swift
import UnicodeSets
import UnicodePropertySource

let greek = try UnicodeSet(pattern: "[:Script=Greek:]", properties: .all)
print(greek.contains("α"), greek.contains("a"))   // true false
```

### Data

The properties of `shipped` are those of the app's data; `all` ships every property but the character names. A
module of its own, so that an app that only reads properties (the module UnicodeProperties) does not carry it.
