# ``Converters``

The `Converter` type, its conversions, callbacks and settings.

## Overview

A converter between Unicode and a charset, with ICU4C's substitution, fallbacks and errors (`Converter`): the type
and its conversions, which every converter shares. The converters themselves are products of their own, so that an app
carries only those it uses: the forms of Unicode (UTF-8, UTF-16, UTF-32, CESU-8), Latin-1 and ASCII are the product
UnicodeConverters; the converters with a mapping table (windows-1252, Shift_JIS, ...) and opening a converter by its
name are TableConverters; ISO-2022, HZ, ISCII, LMBCS, compound text, SCSU, BOCU-1, UTF-7 and IMAP are
StatefulConverters; AllConverters imports them all.

```swift
import Converters
import UnicodeConverters

print(try Converter.utf8.decode([0x47, 0x72, 0xC3, 0xBC, 0xC3, 0x9F, 0x65]))   // Grüße
print(try Converter.latin1.encode("Grüße"))   // [71, 114, 252, 223, 101]

// Settings give a new converter; text in pieces goes through a decoder or an encoder.
let strict = Converter.utf8.with(toUnicode: .stop)
let decoder = strict.decoder()
print(try decoder.decode([0x47, 0x72, 0xC3]))   // Gr
print(try decoder.decode([0xBC, 0xC3, 0x9F, 0x65]) + decoder.finish())   // üße
```

A converter does not change: `with(toUnicode:fromUnicode:substitute:substituteText:useFallback:)` gives one with other
settings, which shares the tables. `decoder()` and `encoder()` convert text that comes in pieces (a file read in
blocks, a network response): a character whose bytes go on in the next piece waits for it, and `finish()` ends the
input.

### Data

None.
