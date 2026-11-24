# ``MeasureUnits``

A unit of measure as a value, with ICU4C's operations on it (`MeasureUnit`: product, reciprocal, conversion).

## Overview

A unit of measure as a value, with ICU4C's operations on it (`MeasureUnit`): its parts, prefixes and powers,
product, reciprocal, and the conversion between units.

```swift
import Core
import Units
import MeasureUnits

let unit = UnitFormat.tables.unit(identifier: "meter-per-second")!
print(unit.complexity)   // compound
print(unit.reciprocal()?.identifier ?? "-")   // second-per-meter
```

### Data

The units of the data (units) and, for conversion, their factors (units/conversion).
