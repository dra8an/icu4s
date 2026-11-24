# ``RuleNumbers``

Numbers written by rules: the numbering systems of ICU4C that have no digits ("hant": 一千二百三十四, "armn", "roman").

## Overview

The numbering systems of ICU4C that have no digits of their own and are written by rules: Chinese ("hant":
一千二百三十四), Armenian, Hebrew and others. The formatter of a locale's style uses them for a locale with such a
system ("zh-u-nu-hant"), as ICU4C's NumberFormat does; the small formatters, as ICU4C's NumberFormatter, write the
digits of Latin. List the product RuleNumbers in the app's dependencies: the app's data calls its engine.

```swift
import Core
import NumberSkeletons
import RuleNumbers

let chinese = NumberFormat.tables.formatter(style: .decimal, inLocaleIdentifier: "zh-u-nu-hant")
print(chinese.format(1234))   // 一千二百三十四
```

### Data

The rules of the systems that `icu-data.json` lists (in the kind numbers), for the locales that have them: a locale's
keyword cannot be seen in the code, so the data tool ships a system only when it is listed, and says so when the app
lists RuleNumbers and no system.

```json
{"locales": ["zh"], "keys": {"numbering-system": ["hant"]}}
```
