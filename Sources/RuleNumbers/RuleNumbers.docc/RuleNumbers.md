# ``RuleNumbers``

Numbers written by rules: the numbering systems of ICU4C that have no digits ("hant": 一千二百三十四, "armn", "roman").

## Overview

The numbering systems of ICU4C that have no digits of their own and are written by rules: Chinese ("hant":
一千二百三十四), Armenian, Hebrew, Roman and others. A number formatter uses them for a locale with such a system
("zh-u-nu-hant").

```swift
import Numbers
import RuleNumbers

let formatter = DecimalFormatter(locale: "zh-u-nu-hant")
print(formatter.isComplete)   // false
```

### Data

The rules of the system (in numbers). The data tool does not yet ship them to an app: such a formatter writes
the locale's digits, and `isComplete` is false.
