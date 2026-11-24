# ``UnicodeNames``

The character names of ICU4C (u_charName, u_charFromName): `CharacterNames().name(of: "é")`, `scalar(named: "latin small letter a")`; `install()` gives `\N{...}` in patterns and rules made at run time and Any-Name, Name-Any (338 KB of data, only in apps that make one).

## Overview

The names of the characters, as ICU4C's u_charName and u_charFromName: "LATIN SMALL LETTER E WITH ACUTE", the
name aliases, the extended names ("<control-0009>"), and the lookup by a name, loosely as UAX #44 says.

```swift
import UnicodeNames

let names = CharacterNames()
print(names.name(of: "é") ?? "-")   // LATIN SMALL LETTER E WITH ACUTE
print(names.scalar(named: "latin small letter a").map { String($0) } ?? "-")   // a
```

### Data

The names of all characters (properties/na), about 338 KB. Only an app whose code makes a `CharacterNames` gets
them; `install()` lets `\N{...}` in patterns and rules made at run time, and the Any-Name and Name-Any
transliterators, read them.
