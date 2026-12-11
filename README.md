# ICU 4 Swift (icu4s)

A modular ICU in Swift. An app ships only the data that it uses: the kinds of data (region names, date names, ...), the keys inside a kind (the calendars), and the locales.

**State (2026-11-16):** region names, date names, and date formatting: 14 calendars, date and time styles, patterns, week fields, time zones (offsets and names). Each part is compared with ICU4C for 907 locales; `Verification/results.txt` has the numbers and `Verification/known-differences.md` the differences. See `PROGRESS.md` for what is done and what is next, and `DECISIONS.md` for decisions that wait for a review.

## For an app

`Examples/DemoApp` is a complete app. Its code:

```swift
import Core           // locales
import DatePatterns   // date names, date formatting with patterns, time zones
import DisplayNames   // names of regions, languages, scripts

let regions = RegionDisplayNames(locale: .de)
regions["JP"]                     // "Japan"

let names = CalendarNames(for: .gregorian, locale: .de)
names.months()                    // Januar, Februar, März, ...

let formatter = DatePatternFormatter(date: .full, time: .full, calendar: .gregorian, locale: .de)
let berlin = TimeZoneRules(.europe_berlin)
formatter.format(secondsSince1970: 1_704_445_623, in: berlin)
// Freitag, 5. Januar 2024 um 10:07:03 Mitteleuropäische Normalzeit
```

The name of the zone comes from the product `TimeZoneNames`, which the app lists in its `Package.swift` (nothing to
import: the formatters use it when it is there). Without it, a zone is written as its offset ("GMT+01:00") and the app
ships no names of zones: about 20 KB less code in a date app (overnight T17).

If your app already has another module named `Core` (from another package, or one of its own), Swift reports
`multiple similar targets 'Core'`. Give one of them another name in your `Package.swift`, for example:
`.product(name: "Core", package: "icu4s", moduleAliases: ["Core": "ICUCore"])`, and `import ICUCore` in your code.

The app has one more target for its data, with files that a tool writes:

```
swift run --package-path <icu4s> icu4s-data update --package . --data-target DemoAppICUData
swift build
```

`update` compiles the app, reads which kinds, calendars and locales the code names, adds the localizations of the app and the file `icu-data.json`, writes `icu-data.manifest.json`, and writes the data. `check` does the same with no change of a file, for CI. Both are also a SwiftPM command: `swift package --allow-writing-to-package-directory icu-data update`. They also name each icu4s product that a target lists and the app does not use: an app keeps all public code of each module it links, called or not, so an unused product costs its whole module (decision 181; not in the SwiftPM command).

Several executables of a package can share one data target, if they link the same products of engines: RuleNumbers, LikelySubtags, SegmentationDictionaries, SegmentationDictionariesCJ, StatefulConverters (or AllConverters), UnicodePropertySource (or Transliteration). The data names the engine of such a product when a target of the package links it, so an executable on the same data target without that product would not link (the linker's "Undefined symbols"). The data tool checks it and says which executable lacks which product: add the product to its dependencies, or give it a data target of its own (the review of 2026-12-02, item 13).

The core module `Core` has the calendars that are built on the Gregorian calendar (Gregorian, ISO 8601, Buddhist, ROC, Japanese). An app that names another calendar (`.hebrew`, `.persian`, `.islamic_umalqura`, ...) adds the product `Calendars` to its dependencies.

The names of languages, scripts and regions are the product `DisplayNames`: `LanguageDisplayNames(locale: .de)["fr"]` for a list of languages (the app then has only the names of languages in its data). The name of a whole locale ("Chinese (Traditional, Taiwan)") is the product `LocaleNames`: `LocaleNamesFormatter(locale: .de).localeDisplayName("zh-Hant-TW")`.

Numbers with a unit of measure are the product `Units` (`NumberOptionsFormatter(unit: .meter, locale: .de)`); units as values with ICU4C's operations on them (`MeasureUnit`: product, reciprocal, prefixes) are the product `MeasureUnits`. Number formatting is the product `Numbers`: an app that formats numbers adds it to its dependencies and writes `import Numbers`. Compact numbers ("1.2K") are the product `CompactNumbers`, amounts of money `Currencies`, and the lower layer's skeletons, patterns and styles `NumberSkeletons`: each is a module of its own, so that an app carries only the code that it uses (decision 117). A formatter is made from settings (`NumberOptions`, or a number skeleton of ICU), from a style of the locale (`formatter(style: .percent, in: .de)`), or from a number pattern (`formatter(pattern: "#,##0.00", in: .de)`). Ranges of numbers ("3–5 kg", "~5") are the product `NumberRanges`: `import NumberRanges` adds `formatRange` to a formatter. The numbering systems that are written by rules (`hant` 一千二百三十四, `armn`, `ethi`, ...) need the product `RuleNumbers` when the app's data has one of them; the data tool says so, and the link fails without it.

The simple building blocks of decisions 108 and 109 sit on top of these formatters, which stay as the lower layer. Each has one form of call, the same for a value written in the code and one known only at run time; the data tool finds what the app needs (decision 112):

```swift
import Dates            // PlainDate and its arithmetic (added, until)
import DateTimeFormats  // field sets, DateTimeFormatter, ZonedDateTime
import Numbers          // DecimalNumber and its small formatters

let day = try PlainDate(year: 2025, month: 1, day: 5)                                  // Gregorian unless named
DateTimeFormatter(.yearMonthDayWeekday(.long), locale: "de").format(day)                         // Sonntag, 5. Januar 2025
DateTimeFormatter(.yearMonthDay(.short), locale: userLocale).format(day)                   // a string known only at run time
let now = ZonedDateTime(secondsSince1970: seconds, zone: "Europe/Berlin", calendar: Gregorian())
DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: "de").format(now)
DecimalFormatter(locale: "de").format(1234.5)                                     // 1.234,5
CurrencyFormatter(currency: "EUR", locale: "de").format(1234.5)                   // 1.234,50 € (the euro's 2 digits)
var price = DecimalNumber("1234.5")!
price.round(at: -2)                                                               // 1234.50
DecimalFormatter(locale: "de").format(price)                                      // 1.234,50
```

A field set says which fields to show (`.yearMonthDay`, `.monthDayWeekday`, `.time`, a zone) and how long they are; the locale picks the pattern. The formatter takes only values that have the fields of its set (`PlainDate`, `PlainTime`, `PlainDateTime`, `ZonedDateTime`). Ranges of dates are `DateRangeFormatter` (product `DateIntervals`), relative times of one unit are `RelativeTimeFormatter` (product `RelativeDates`, "in 1.50 days"). The number formatters (`DecimalFormatter`, `PercentFormatter`, `ScientificFormatter`, `CompactDecimalFormatter`, `CurrencyFormatter`, `UnitsFormatter` in product `Units`) take an `Int`, a `Double` (with the fewest digits that give it back) or a `DecimalNumber`, which the caller rounds and pads to choose the digits; `CompactDecimalFormatter` rounds as its notation does, and `CurrencyFormatter` to the currency's digits (2 for the euro, 0 for the yen), as ICU4C and ICU4X do. `PluralRuleSet.category(for:)` sees the zeros that a `DecimalNumber` shows.

The data tool reads the locales of the app's localizations, of its code and of `icu-data.json`. For a currency, a unit or a zone that the code takes at run time, it ships those of the regions of these locales and says so; listing them in `icu-data.json` is an optimization, never a requirement. A value that the data does not have still gives a text (a currency's code, a unit's identifier; a zone whose rules the data does not have is UTC); the data tool's notes at build time say which values the data does not have.

A numbering system written by rules ("hant": 一千二百三十四, "armn", ...) is asked for by a locale's keyword ("zh-u-nu-hant"), which the code cannot name as a value, so its rules ship only when `icu-data.json` lists it: `{"keys": {"numbering-system": ["hant"]}}`, with the product RuleNumbers among the app's dependencies (the tool says so when the app lists RuleNumbers and no system). The formatter of a locale's style uses it (`NumberOptionsFormatter(style: .decimal, locale: "zh-u-nu-hant")`), as ICU4C's NumberFormat; the small formatters write Latin digits, as ICU4C's NumberFormatter.

The region preferences of a locale's keyword rg ("en-US-u-rg-gbzzzz": 24 hours, Monday first) need the preferences of that region: an app that takes locales at run time gets those of all regions (4 KB) unless `icu-data.json` lists some (`{"keys": {"region": ["GB", "US"]}}`), and the tool says so in a note; an app whose locales are all fixed gets none.

An identifier with no region that the data does not have ("dv", "und-Hira", "en-Shaw") takes the week and the hour cycle of the locale it falls back to. ICU4C takes those of its likely region (the Maldives, Japan, the United Kingdom) from the likely subtags of CLDR. An app that wants that asks for them in `icu-data.json`: `{"keys": {"likely-subtags": ["on"]}}` (12.9 KB more).

Locale identifiers are BCP 47 ("de-AT", "sr-Latn-RS", "th-TH-u-ca-buddhist"), as in ICU4X (decision 214). ICU's form ("de_AT", "th_TH@calendar=buddhist") is not read: a formatter made with one has the data of the root, with no error, so the data tool notes each one it finds in the app's code or `icu-data.json` and writes its BCP 47 form. An app that has an identifier from Foundation passes `Locale.identifier(.bcp47)`. Old `.lproj` folders such as `pt_BR.lproj` are still read. The product `Locales` reads an identifier into its parts and checks it (`Locale`); `LocaleTransforms` adds its likely subtags and canonical form (`maximized()`, `minimized()`, `canonicalized()`; decisions 215–217).

The library depends on nothing but the Swift standard library and the C library (decision 114): no Foundation.

The machine forms of the values, ISO 8601 and RFC 9557, are the products `DateParsing` (`PlainDate(iso8601: "2025-01-05", calendar: Gregorian())`, `PlainTime(iso8601:)`, `PlainDateTime(iso8601:calendar:)`) and `ZonedDateParsing` (`ZonedDateTime(rfc9557: "2025-01-05T10:07:03+01:00[Europe/Berlin]", calendar: Gregorian())`). Dates are read back the same way by `DatePatternParsing` (`DatePatternParser(date: .medium, calendar: .gregorian, locale: "en").parse("Jan 5, 2025")`) and `DateTimeParsing` (`DateTimeParser`, the field sets' values). Numbers are read back, strictly as ICU4C reads them, by the products `NumberParsing` (`DecimalParser(locale: "de").parse("1.234,5")`, `PercentParser`) and `CurrencyParsing` (`CurrencyParser(currency: "EUR", locale: "de")`). Relative dates ("in 3 days", "yesterday") are the product `RelativeDates`; the relative styles of the date format ("today, 10:30") are the product `RelativeDateStyles`; date intervals ("Jan 10 – 20, 2007") are the product `DateIntervals` (`DateIntervalSkeletonFormatter(skeleton: "yMMMd", among: [.gregorian], locale: "de")`). Each is a product of its own because the linker keeps all public code of a module that an app links.

Code that names a locale or a calendar that the data does not have does not link. `Verification/example.txt` shows each case.

## The parts

| Path | Content |
|---|---|
| `Sources/Core` | the core module `Core`: locales, tables, region names, digits |
| `Sources/DatePatterns` | date formatting with patterns, the pattern generator, time zones, date names, the Gregorian-based calendars |
| `Sources/Plurals` | the plural rules |
| `Sources/Lists` | lists: "a, b, and c" |
| `Sources/Normalization` | NFC, NFD, NFKC, NFKD, and ICU4C's FCD and FCC; `quickCheck` and `isNormalized` |
| `Sources/Segmentation` | grapheme clusters, words, sentences, lines (ICU4C's break rules) |
| `Sources/CaseMapping` | lower, upper and title case, folding |
| `Sources/Collation` | the order of strings in a language: compare, sort keys (the engine of the user's collation branch, ICU4C's data). An app that does not sort Han text can take ICU4C's smaller root, 400 KB less: `{"keys": {"collation-root": ["implicithan"]}}` in `icu-data.json` (Han in code point order, as ICU4X's default) |
| `Sources/CollationSearch` | search with a collator, as ICU4C's usearch: `collator.firstRange(of: "muller", in: text)`, `lastRange`, `ranges`, `contains` ("muller" finds "Müller" at primary strength) |
| `Sources/Bidi` | the bidirectional algorithm (UAX #9): levels, paragraphs, the visual order of a line |
| `Sources/UnicodeProperties` | the Unicode properties, a data kind for each (ICU4C's values and names) |
| `Sources/UnicodeSets` | UnicodeSet: sets of code points and strings, ICU4C's patterns |
| `Sources/UnicodeNames` | the character names of ICU4C (u_charName, u_charFromName): `CharacterNames().name(of: "é")`, `scalar(named: "latin small letter a")`; `install()` gives `\N{...}` in patterns and rules made at run time and Any-Name, Name-Any (338 KB of data, only in apps that make one) |
| `Sources/UnicodeSetsRegex` | a UnicodeSet as a component of Swift's Regex: `Regex { OneOrMore(try UnicodeSet(pattern: "[[:Greek:]&[:L:]]")) }` (ICU's set syntax and every property in a Swift regex; by code points, as ICU4C's regular expressions) |
| `Sources/IDNA` | IDNA, UTS #46: domain names to ASCII and Unicode |
| `Sources/Spoof` | spoof checking, UTS #39: skeletons, confusable identifiers |
| `Sources/AlphabeticIndexes` | the alphabetic index: the labels of an index of names, and the bucket of a name |
| `Sources/CharsetDetection` | which charset bytes are in |
| `Sources/Genders` | the gender of a list of persons in a language (`ListGender`) |
| `Sources/Transliteration` | ICU4C's transliterators ("Greek-Latin", "Any-Latin; Latin-ASCII", rules), with ICU4C's rules as data |
| `Sources/StringPrep` | StringPrep (RFC 3454): ICU4C's profiles (nameprep, SASLprep, XMPP, LDAP, NFS4, iSCSI, ...) |
| `Sources/MessageFormats` | ICU4C's MessageFormat: messages with numbers, plurals, select, choice, dates |
| `Sources/Calendars` | the functions of the calendars that are not built on the Gregorian calendar |
| `Sources/CalendarEngines` | the calendar code, a copy from `icu-swift` |
| `Sources/CData` | the declarations of the data symbols (generated) |
| `Sources/DataKit` | the data set format, the cut, the manifest |
| `Sources/icu4s-data` | the tool of an app developer: `update`, `check`, `emit` |
| `Plugins/DataCommand` | the tool as a SwiftPM command |
| `Data/full.pack` | the full data: 907 locales (the locales that ICU ships) and ICU's 53 alias locales (`zh-TW` is `zh-Hant-TW`), CLDR 49 |
| `DataBuild` | the data build, in Python: CLDR XML to `Data/full.pack` and to the C header |
| `Tests` | the tests (`swift test`), and samples of ICU4C output in `Tests/Golden` |
| `Verification` | the comparison with ICU4C for every locale, and its last results |
| `Examples/DemoApp` | an app |
| `experiments` | the 8 experiments that led here, each with a README of its results |
| `manifest` | the first implementation of the manifest format, in Python |

The API documentation: `bash Scripts/build-docs.sh` (DocC, from the toolchain) writes an archive for each module into `work/docs` (`python3 -m http.server -d work/docs`, then `index.html`).

## The checks

| Command | What it checks | Needs |
|---|---|---|
| `swift test` | the format, the cut, the manifest, the library against a second reader of the same bytes, and against samples of ICU4C | nothing |
| `Scripts/check-example.sh` | the tool on the example app: a new app, code that is ahead of its data, identifiers at run time, the plugin | nothing |
| `Scripts/verify-icu4c.sh [component...]` | every name of every locale against ICU4C; one component at a time, or all (`--list` shows them) | a build of ICU4C with its full data |

## The data build

```
Scripts/get-cldr-production.sh release-49      # CLDR's production files (the form ICU builds from), into work/cldr-production
Scripts/get-cldr.sh ../cldr release-49          # the files people vote on, into work/cldr (tests and monkeys read them)
Scripts/get-icu-mappings.sh                     # ICU4C's mapping files of converters, into work/icu-mappings
python3 DataBuild/build.py pack --cldr work/cldr-production/common --out Data/full.pack
python3 DataBuild/build.py header --pack Data/full.pack --out Sources/CData/include/CData.h
```

The layout of the data is in the first comment of `DataBuild/tables.py`.

## The design

The design documents are outside this repository: "Data management design" and "Data manifest format" (PDF copies in `../Docs/Icu4Swift`).
