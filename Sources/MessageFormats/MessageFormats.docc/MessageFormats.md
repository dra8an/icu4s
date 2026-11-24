# ``MessageFormats``

ICU4C's MessageFormat: messages with numbers, plurals, select, choice, dates.

## Overview

ICU4C's MessageFormat: messages with arguments, numbers, plural and select forms, choices and dates, with
ICU4C's pattern syntax and apostrophe rules.

```swift
import MessageFormats

let message = try MessageFormat("{count, plural, one {# file} other {# files}} in {folder}", locale: .en)
print(try message.format(named: ["count": .int(3), "folder": .string("Pictures")]))   // 3 files in Pictures
```

### Data

The plural rules and numbers of the locale, and the date and currency data that the messages use.
