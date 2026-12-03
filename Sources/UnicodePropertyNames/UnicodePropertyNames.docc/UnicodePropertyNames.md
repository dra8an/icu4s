# ``UnicodePropertyNames``

The names of the Unicode properties and of their values, ICU4C's aliases: `PropertyNames().property(named: "gc")`.

## Overview

The names of properties and values as ICU4C's u_getPropertyName, u_getPropertyValueName, u_getPropertyEnum and
u_getPropertyValueEnum: short and long names and the other aliases, matched loosely as UAX #44 says (case, spaces,
"_" and "-" do not count).

```swift
import UnicodePropertyNames

let names = PropertyNames()
print(names.property(named: "gc") == .generalCategory)   // true
print(names.value(named: "Uppercase_Letter", of: .generalCategory) ?? -1)   // 1
print(names.names(of: .script))   // ["sc", "Script"]
```

### Data

The names of all properties and values (properties/names), only in an app whose code makes a `PropertyNames`. A
module of its own, so that an app that only reads properties (the module UnicodeProperties) does not carry the code
that looks them up by name.
