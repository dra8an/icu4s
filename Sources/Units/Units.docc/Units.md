# ``Units``

Numbers with a unit of measure: "5 km", "3 Std.", compound units ("5 square kilometers per hour").

## Overview

Numbers with a unit of measure, as ICU4X's UnitsFormatter: "120 km/h", "2 liters", in 3 widths, and the
conversion between units.

```swift
import Core
import Numbers
import Units

print(UnitsFormatter(unit: .kilometerPerHour, locale: .de).format(DecimalNumber(120)))   // 120 km/h
print(UnitsFormatter(unit: .liter, width: .long, locale: .en).format(DecimalNumber(2)))   // 2 liters
print(UnitConversion.tables.convert(100, from: "mile", to: "kilometer") ?? 0)   // 160.9344
```

### Data

The units that the code names (units, with the key unit) in the locale, with its numbers and plural rules. A unit
known only at run time ships those of the regions of the app's locales, unless `icu-data.json` lists them:
`{"keys": {"unit": ["liter"]}}`.
