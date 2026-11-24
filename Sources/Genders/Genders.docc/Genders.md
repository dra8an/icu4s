# ``Genders``

The gender of a list of persons in a language (`ListGender`).

## Overview

The gender of a list of persons in a language, as ICU4C's GenderInfo: for the agreement of a message such as
"they are invited" (French "ils" or "elles").

```swift
import Genders

print(ListGender(locale: .fr).gender(of: [.female, .male]))   // male
print(ListGender(locale: .en).gender(of: [.female, .female]))   // other
```

### Data

The rule of each locale (the kind gender), a few bytes.
