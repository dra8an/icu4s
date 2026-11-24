# ``UnicodeSetsRegex``

A UnicodeSet as a component of Swift's Regex: `Regex { OneOrMore(try UnicodeSet(pattern: "[[:Greek:]&[:L:]]")) }` (ICU's set syntax and every property in a Swift regex; by code points, as ICU4C's regular expressions).

## Overview

A `UnicodeSet` as a component of a Swift `Regex`: ICU's set syntax and every Unicode property in a Swift regex.
The set matches code points, as ICU4C's regular expressions do, not grapheme clusters.

```swift
import UnicodeSets
import UnicodeSetsRegex
import RegexBuilder

let greek = try UnicodeSet(pattern: "[:Greek:]")
let text = "abc αβγ def"
print(text.matches(of: Regex { OneOrMore(greek) }).map { String(text[$0.range]) })   // ["αβγ"]
```

### Data

The data of the set (see UnicodeSets).
