# ``UnicodeSetsRegex``

A UnicodeSet as a component of Swift's Regex: `Regex { OneOrMore(try UnicodeSet(pattern: "[[:Greek:]&[:L:]]")) }` (ICU's set syntax and every property in a Swift regex; by code points, as ICU4C's regular expressions).

## Overview

A module of icu4s, a modular ICU in Swift: an app links only the modules it imports, and the data tool gives it only the data its code names (see the README of the package). The decisions behind the module are in DECISIONS.md.
