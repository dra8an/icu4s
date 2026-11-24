# ``Plurals``

The plural rules.

## Overview

The plural rules of a language, as CLDR has them: which form of a word goes with a number ("1 file", "2 files";
Russian "1 файл", "3 файла", "5 файлов"), for counts and for places in an order.

```swift
import Core
import Plurals

let russian = PluralRules.table.rules(in: .ru)
print(russian.category(for: 1), russian.category(for: 3), russian.category(for: 5), russian.category(for: 1.5))   // one few many other
```

### Data

The plural rules of the locale (the kind plurals), a few hundred bytes.
