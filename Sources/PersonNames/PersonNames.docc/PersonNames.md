# ``PersonNames``

Person names in the order, length and formality of a locale: CLDR's personNames, as ICU4J's PersonNameFormatter.

## Overview

A ``PersonName`` holds the parts of a name as plain strings (title, given names, surnames, generation, credentials)
and the locale of the name. A ``PersonNameFormatter`` puts them together by the patterns of its locale: the length
(long, medium, short), the usage (referring to the person, addressing them, a monogram), the formality and the order.
A name in another script than the formatter's locale is formatted by the patterns of the name's own locale ("田中太郎"
keeps the Japanese order and no space); a name of a locale with the other order gets it ("Ma Yo-Yo" in English). ICU4C
has no person names; the formatter passes CLDR's test files (common/testData/personNameTest).

```swift
import PersonNames

let name = PersonName(title: "Dr.", given: "Mary Sue", given2: "Hamish", surname: "Watson", locale: "en")
print(PersonNameFormatter(locale: "en", length: .long, formality: .formal).format(name))     // Dr. Mary Sue Hamish Watson
print(PersonNameFormatter(locale: "en", length: .short, formality: .formal).format(name))    // M.S.H. Watson
print(PersonNameFormatter(locale: "en", usage: .monogram, formality: .informal).format(name))   // M
print(PersonNameFormatter(locale: "en", displayOrder: .sorting).format(name))    // Watson, Mary Sue
```

### Data

The personNames of each locale of the app (the kind names/person; 28 KB of text for all), the Script property, case
mapping, and the grapheme and word rules (with the dictionaries of the app's locales).
