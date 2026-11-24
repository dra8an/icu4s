# ``IDNA``

IDNA, UTS #46: domain names to ASCII and Unicode.

## Overview

Internationalized domain names (UTS #46), as ICU4C's IDNA: "bücher.example" to "xn--bcher-kva.example" and
back, with the WHATWG URL Standard's processing by default, and ICU4C's errors and options.

```swift
import IDNA

let idna = DomainNameConverter()
print(idna.toASCII("bücher.example").text)   // xn--bcher-kva.example
print(idna.toUnicode("xn--mnchen-3ya.de").text)   // münchen.de
```

### Data

The UTS #46 mappings (idna) and normalization, the same in every locale.
