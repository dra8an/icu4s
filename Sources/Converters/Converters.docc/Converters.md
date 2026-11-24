# ``Converters``

Converters between Unicode and ICU4C's other charsets (`Converter(named:)`: windows-1252, Shift_JIS, GB18030, ISO-2022, SCSU, BOCU-1, ...), with ICU4C's mapping tables as data.

## Overview

Converters between Unicode and the other charsets of ICU4C (`Converter`): the single-byte code pages, Shift_JIS,
GB18030, Big5, EUC, ISO-2022, UTF-7, SCSU, BOCU-1 and the others, with ICU4C's mapping tables and its substitution,
fallbacks and errors; and `ConverterSelector`, which finds the converters that can encode a text.

```swift
import Core
import Converters

let converter = Converter(named: "windows-1252", names: ConverterNames.table, tables: ConverterTables.table)!
print(try converter.decode([0x47, 0x72, 0xFC, 0xDF, 0x65]))   // Grüße
print(try converter.encode("€5"))   // [128, 53]
```

### Data

The tables of the converters (converters) and their names (converters/names). A converter that the code names by
a literal name ships its table; a name known only at run time ships every table (about 5 MB), unless `icu-data.json`
lists them: `{"keys": {"converter": ["windows-1252", "Shift_JIS"]}}`.
