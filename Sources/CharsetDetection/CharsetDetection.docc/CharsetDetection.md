# ``CharsetDetection``

Which charset bytes are in.

## Overview

Which charset a text of bytes is in, as ICU4C's CharsetDetector: UTF-8 and UTF-16 and UTF-32, the ISO-8859 and
windows code pages, the East Asian charsets and ISO-2022, each with a confidence, and for many the language of the
text. Open the converter of the result with Converters.

```swift
import CharsetDetection

let bytes = Array("Grüße aus Köln, schöne Äpfel und Bären.".unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
let match = CharsetDetector().detect(bytes)!
print(match.name, match.language?.code ?? "-", match.confidence)   // ISO-8859-1 de 69
```

### Data

The tables of the recognizers (the kind charsetdetection), the same in every locale.
