# ``TableConverters``

The converters with a mapping table (windows-1252, Shift_JIS, GB18030, Big5, EUC, the EBCDIC code pages, ...), the
names and aliases of all converters, and `ConverterSelector`.

## Overview

It imports the product Converters with it.

ICU4C's mapping tables as data, with its substitution, fallbacks and errors; a converter by any of its names
(`Converter(named:names:tables:)`, as ucnv_open), its static data (type, sizes, CCSID), and the converters that can
encode a text (`ConverterSelector`). A name of a converter with states (ISO-2022, UTF-7, SCSU, ...) opens one only when
the app links the product StatefulConverters too: the app's data hands its converters over (the data tool writes it).

```swift
import Core
import TableConverters

let converter = Converter(named: "windows-1252", names: ConverterNames.table, tables: ConverterTables.table)!
print(try converter.decode([0x47, 0x72, 0xFC, 0xDF, 0x65]))   // Grüße
print(try converter.encode("€5"))   // [128, 53]
```

### Data

The tables of the converters (converters) and their names (converters/names). When every `Converter(named:)` of
the app's code has a string literal ("windows-1252"), only those converters ship (a converter with states brings the
tables it reads); a name known only at run time, `Converter(ccsid:)`, `ConverterSelector` or the list of the
available converters ships every table (about 5 MB), unless `icu-data.json` lists them:
`{"keys": {"converter": ["windows-1252", "Shift_JIS"]}}` (`"*"`: all). A name that the data does not have stops the
data tool.
