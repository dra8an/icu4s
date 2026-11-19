# ICU 4 Swift (icu4s)

A modular ICU in Swift. An app ships only the data that it uses: the kinds of data (region names, date names, ...), the keys inside a kind (the calendars), and the locales.

**State (2026-11-16):** region names, date names, and date formatting: 14 calendars, date and time styles, patterns, week fields, time zones (offsets and names). Each part is compared with ICU4C for 907 locales; `Verification/results.txt` has the numbers and `Verification/known-differences.md` the differences. See `PROGRESS.md` for what is done and what is next, and `DECISIONS.md` for decisions that wait for a review.

## For an app

`Examples/DemoApp` is a complete app. Its code:

```swift
import ICU4S

let regions = ICUDisplayNames.regions.names(in: .de)
regions["JP"]                     // "Japan"

let names = ICUDateNames.table.names(for: .gregorian, in: .de)
names.months()                    // Januar, Februar, März, ...

let formatter = ICUDateFormat.tables.formatter(date: .full, time: .full, calendar: .gregorian, in: .de)
let berlin = ICUTimeZones.table.zone(.europe_berlin)
formatter.format(secondsSince1970: 1_704_445_623, in: berlin)
// Freitag, 5. Januar 2024 um 10:07:03 Mitteleuropäische Normalzeit
```

The app has one more target for its data, with files that a tool writes:

```
swift run --package-path <icu4s> icu4s-data update --package . --data-target DemoAppICUData
swift build
```

`update` compiles the app, reads which kinds, calendars and locales the code names, adds the localizations of the app and the file `icu-data.json`, writes `icu-data.manifest.json`, and writes the data. `check` does the same with no change of a file, for CI. Both are also a SwiftPM command: `swift package --allow-writing-to-package-directory icu-data update`.

The library `ICU4S` has the calendars that are built on the Gregorian calendar (Gregorian, ISO 8601, Buddhist, ROC, Japanese). An app that names another calendar (`.hebrew`, `.persian`, `.islamic_umalqura`, ...) adds the product `ICU4SCalendars` to its dependencies.

The names of languages, scripts and regions are the product `ICU4SDisplayNames`: `ICULanguageNames.table.names(in: .de)["fr"]` for a list of languages (the app then has only the names of languages in its data). The name of a whole locale ("Chinese (Traditional, Taiwan)") is the product `ICU4SLocaleNames`: `ICULocaleDisplayNames.tables.names(in: .de).localeDisplayName("zh-Hant-TW")`.

Numbers with a unit of measure are the product `ICU4SUnits` (`ICUUnitFormat.tables.formatter(unit: .meter, in: .de)`); units as values with ICU4C's operations on them (`ICUMeasureUnit`: product, reciprocal, prefixes) are the product `ICU4SMeasureUnits`. Number formatting is the product `ICU4SNumbers`: an app that formats numbers adds it to its dependencies and writes `import ICU4SNumbers`. A formatter is made from settings (`ICUNumberOptions`, or a number skeleton of ICU), from a style of the locale (`formatter(style: .percent, in: .de)`), or from a number pattern (`formatter(pattern: "#,##0.00", in: .de)`). Ranges of numbers ("3–5 kg", "~5") are the product `ICU4SNumberRanges`: `import ICU4SNumberRanges` adds `formatRange` to a formatter. The numbering systems that are written by rules (`hant` 一千二百三十四, `armn`, `ethi`, ...) need the product `ICU4SRuleNumbers` when the app's data has one of them; the data tool says so, and the link fails without it.

Relative dates ("in 3 days", "yesterday") are the product `ICU4SRelativeDates`; the relative styles of the date format ("today, 10:30") are the product `ICU4SRelativeDateStyles`; date intervals ("Jan 10 – 20, 2007") are the product `ICU4SDateIntervals` (`ICUDateIntervalFormat.tables.formatter(skeleton: "yMMMd", among: [.gregorian], inLocaleIdentifier: "de")`). Each is a product of its own because the linker keeps all public code of a module that an app links.

Code that names a locale or a calendar that the data does not have does not link. `Verification/example.txt` shows each case.

## The parts

| Path | Content |
|---|---|
| `Sources/ICU4S` | the library |
| `Sources/ICU4SCalendars` | the functions of the calendars that are not built on the Gregorian calendar |
| `Sources/Calendars` | the calendar code, a copy from `icu-swift` |
| `Sources/CICU4SData` | the declarations of the data symbols (generated) |
| `Sources/ICU4SDataKit` | the data set format, the cut, the manifest |
| `Sources/icu4s-data` | the tool of an app developer: `update`, `check`, `emit` |
| `Plugins/ICUDataCommand` | the tool as a SwiftPM command |
| `Data/full.pack` | the full data: 907 locales (the locales that ICU ships) and ICU's 53 alias locales (`zh-TW` is `zh-Hant-TW`), CLDR 49 |
| `DataBuild` | the data build, in Python: CLDR XML to `Data/full.pack` and to the C header |
| `Tests` | the tests (`swift test`), and samples of ICU4C output in `Tests/Golden` |
| `Verification` | the comparison with ICU4C for every locale, and its last results |
| `Examples/DemoApp` | an app |
| `experiments` | the 8 experiments that led here, each with a README of its results |
| `manifest` | the first implementation of the manifest format, in Python |

## The checks

| Command | What it checks | Needs |
|---|---|---|
| `swift test` | the format, the cut, the manifest, the library against a second reader of the same bytes, and against samples of ICU4C | nothing |
| `Scripts/check-example.sh` | the tool on the example app: a new app, code that is ahead of its data, identifiers at run time, the plugin | nothing |
| `Scripts/verify-icu4c.sh [component...]` | every name of every locale against ICU4C; one component at a time, or all (`--list` shows them) | a build of ICU4C with its full data |

## The data build

```
Scripts/get-cldr.sh ../cldr release-49          # the CLDR files, into work/cldr
Scripts/get-icu-mappings.sh                     # ICU4C's mapping files of converters, into work/icu-mappings
python3 DataBuild/build.py pack --cldr work/cldr/common --out Data/full.pack
python3 DataBuild/build.py header --pack Data/full.pack --out Sources/CICU4SData/include/CICU4SData.h
```

The layout of the data is in the first comment of `DataBuild/tables.py`.

## The design

The design documents are outside this repository: "Data management design" and "Data manifest format" (PDF copies in `../Docs/Icu4Swift`).
