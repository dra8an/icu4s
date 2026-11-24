# ``Core``

The core module `Core`: locales, tables, region names, digits.

## Overview

The base of every module: locale identifiers (`LocaleIdentifier`, `.de`), the reading of the app's data, the
fallback of locales, region names, digits and numbering systems, and the plural categories. An app always links it.

```swift
import Core

let regions = RegionNames.regions.names(in: .de)
print(regions.name(for: "JP")?.name ?? "-")   // Japan
print(regions["FR"] ?? "-")   // Frankreich
```

### Data

The list of the app's locales, and the names of regions for the locales that the code names (names/regions).
