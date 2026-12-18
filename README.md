# ICU 4 Swift (icu4s)

icu4s is a Swift implementation of ICU's internationalization features (formatting dates, numbers and currencies,
sorting, text breaking and more), built so that an app includes only the features and the locale data it actually uses.

[ICU](https://icu.unicode.org) is the library behind dates, numbers, sorting, text breaking and the rest of
internationalization on most platforms. ICU4C comes as one large library with one large data file (33.8 MB for the full
data of ICU4C 80), and an app that bundles it carries all of it, whatever it calls.

icu4s is a new implementation of ICU's features in Swift, made to be small in an app:

- **One product per feature.** 64 SwiftPM products (dates, numbers, currencies, collation, segmentation, bidi,
  converters, ...). An app links only the ones it uses, so it carries only their code.
- **Data cut to the app.** A data tool reads the app's code and writes only the data it names: the kinds of data
  (month names, number symbols, collation rules, ...), the keys inside a kind (calendars, currencies, zones, units) and
  the locales. The data is compiled into the app; there is no data file to ship or load.
- **ICU4C's output is the bar.** Every feature is compared with ICU4C 80 (CLDR 49) for every locale ICU ships, and
  ICU4C's own tests are ported to Swift. Each difference that remains is written down with its reason.
- **No dependencies.** The library uses only the Swift standard library and the C library: no Foundation, no ICU.

It is not a wrapper of ICU4C: the code is Swift, ported from ICU4C's algorithms; most of the calendar arithmetic is
shared with swift-foundation. The API has two layers: simple building blocks (`PlainDate`, `DateTimeFormatter` with
field sets, `DecimalNumber`, `CurrencyFormatter`, ...) on top of formatters shaped after ICU4C's (`DatePatternFormatter`,
`NumberOptionsFormatter` with ICU's number skeletons, ...).

## State (2026-12-18)

Not released. Everything below builds and passes its tests, but the public API is still being reviewed and its names
may change.

**What is there.** Almost all of ICU4C's features:

| Area | Products |
|---|---|
| Dates and times | `Dates` (`PlainDate`, `PlainTime`, `ZonedDateTime`, arithmetic), `DateTimeFormats`, `DatePatterns`, `TimeZoneNames`, `Calendars` (with `Core`, all 18 calendars of CLDR), `DateIntervals`, `RelativeDates`, `RelativeDateStyles`, `Durations`; parsing: `DateParsing` (ISO 8601), `ZonedDateParsing` (RFC 9557), `DatePatternParsing`, `DateTimeParsing` |
| Numbers | `Numbers`, `CompactNumbers`, `Currencies`, `NumberSkeletons`, `NumberRanges`, `RuleNumbers`, `SpelledOutNumbers`, `SpelledOutDecimalNumbers`, `Units`, `MeasureUnits`, `Plurals`; parsing: `NumberParsing`, `CurrencyParsing` |
| Names and messages | `DisplayNames` (languages, scripts, regions), `LocaleNames`, `Lists`, `PersonNames`, `Genders`, `MessageFormats` |
| Locales | `Core`, `Locales`, `LocaleTransforms` (likely subtags, canonical form), `LikelySubtags` |
| Text | `Normalization`, `CaseMapping`, `Titlecasing`, `Segmentation` (with `SegmentationDictionaries`, `SegmentationDictionariesCJ`, `SentenceAbbreviations`), `Collation`, `CollationSearch`, `AlphabeticIndexes`, `Bidi`, `Transliteration` |
| Unicode data | `UnicodeProperties`, `UnicodePropertyNames`, `UnicodePropertySource`, `UnicodeSets`, `UnicodeSetsRegex` (ICU's sets in Swift's `Regex`), `UnicodeNames` |
| Identifiers and security | `IDNA` (UTS #46), `StringPrep`, `Spoof` (UTS #39), `SpoofBidi` |
| Charsets | `Converters`, `UnicodeConverters`, `TableConverters`, `StatefulConverters`, `AllConverters`, `CharsetDetection` |

Not there: the Hindu calendars (on hold), and ICU4C's regular expressions (Swift's own `Regex` serves; decision 143).

**Correctness.** `Scripts/verify-icu4c.sh` compares the library with ICU4C 80 in 27 components, for all 960 locales of
ICU (907 locales and 53 aliases). The results are in `Verification/results.txt`; each difference from ICU4C has its
reason in `Verification/known-differences.md` (among them bugs of ICU4C that icu4s does not copy). ICU4C's
test files are ported to Swift in `Tests/PortedTests`; `Verification/icu4c-tests.md` lists what is ported.

**Size.** The demos in `Demos/` are small apps, one per scenario, measured in `Verification/demos-report.md` (macOS
arm64, release, stripped, 2 locales unless named). Each figure is the app's code and data together:

| App | Code and data | Of it, data |
|---|---:|---:|
| A date and a time in a time zone | 453 KB | 14 KB |
| Prices: currencies, compact numbers, percent | 224 KB | 7 KB |
| Right-to-left text in display order | 99 KB | 19 KB |
| A contact list: collation and the alphabetic index | 872 KB | 625 KB |
| Nearly every module, 1 locale | 2,937 KB | 1,045 KB |

**Speed.** `Tests/Benchmark` runs the same operations on icu4s and on ICU4C 80 as a Swift app would call it, with the
conversion between Swift's UTF-8 strings and ICU4C's UTF-16. Of its 303 rows (`Verification/benchmarks/speed-icu4c.txt`,
2026-12-11), icu4s is faster in 151 and slower in 152, and gives the same output in all of them. It is faster in most of
collation, calendars, display names, lists, plurals and Unicode properties, and slower in segmentation, IDNA, bidi and
message formatting.

## For an app

Add the package, and the products the app uses:

```swift
.package(url: "https://github.com/dra8an/icu4s.git", branch: "main"),
...
.product(name: "DateTimeFormats", package: "icu4s"),
.product(name: "Currencies", package: "icu4s"),
```

Call the API:

```swift
import Core
import DateTimeFormats
import Numbers
import Currencies

let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
DateTimeFormatter(DateFieldSet.yearMonthDayWeekday(.long).withTime(), locale: .de).format(now)
// Sonntag, 23. November 2025 um 14:33
DateTimeFormatter(DateFieldSet.yearMonthDay(.short).withTime(), locale: .en).format(now)
// 11/23/25, 2:33 PM

let price = DecimalNumber("1234.5")!.paddedEnd(-2)
CurrencyFormatter(currency: .eur, locale: .de).format(price)                   // 1.234,50 €
CurrencyFormatter(currency: .usd, width: .long, locale: .en).format(price)     // 1,234.50 US dollars
```

Then let the data tool write the app's data into a target of its own, and build:

```
swift run --package-path <icu4s> icu4s-data update --package . --data-target MyAppICUData
swift build
```

`USING.md` has the rest: the data tool, values known only at run time (`icu-data.json`), locale identifiers, and the
products that change what others do. `Demos/` has 14 small apps, one per scenario, and `Examples/DemoApp` is the app
the data tool is tested on. The API documentation: `bash Scripts/build-docs.sh` (DocC) writes an archive for each
module into `work/docs`.

## The repository

| Path | Content |
|---|---|
| `Sources/` | the library, one folder per module; `CalendarEngines` is the calendar code from swift-foundation; `CData` the declarations of the data symbols (generated); `DataKit` and `icu4s-data` the data tool; `icu4s-verify` the side of the comparison with ICU4C |
| `Plugins/DataCommand` | the data tool as a SwiftPM command |
| `Data/full.pack` | all the data (31 MB) that the tool cuts from: CLDR 49 and ICU4C 80's own data (collation, properties, converters, ...) |
| `DataBuild/` | the data build, in Python: CLDR and ICU4C's data files to `Data/full.pack` and the C header |
| `Tests/` | the library's tests, ICU4C's ported tests, the data tool's tests, samples of ICU4C's output (`Golden`), the benchmark |
| `Verification/` | the comparison with ICU4C: oracles, inputs, results, known differences, size and speed reports |
| `Demos/`, `Examples/` | small apps, and their size report |
| `Scripts/` | the checks, the data downloads, size and speed measurements |
| `experiments/`, `manifest/` | the 8 experiments that led here, and the first manifest format in Python |
| `PROGRESS.md`, `DECISIONS.md`, `QUESTIONS.md`, `OVERNIGHT.md` | the plan and its log, the numbered decisions, the open questions, the queue of unattended work |

## The checks

| Command | What it checks | Needs |
|---|---|---|
| `swift test` | the library, ICU4C's ported tests, the data format, the cut, the manifest | nothing |
| `Scripts/check-example.sh` | the data tool on example apps: a new app, code ahead of its data, identifiers at run time, the plugin | nothing |
| `Scripts/verify-icu4c.sh [component...]` | the library against ICU4C for every locale; one component at a time, or all (`--list` shows them) | a build of ICU4C 80 with its full data |

## The data build

```
Scripts/get-cldr-production.sh release-49      # CLDR's production files (the form ICU builds from), into work/cldr-production
Scripts/get-cldr.sh <cldr clone> release-49     # the files people vote on (a clone of github.com/unicode-org/cldr), into work/cldr (tests and monkeys read them)
for part in mappings collation properties idna spoof alphaindex translit dictionaries names; do
    Scripts/get-icu-$part.sh                    # ICU4C's own data files of each part, into work/icu-<part>
done
python3 -I -B DataBuild/build.py pack --cldr work/cldr-production/common --out Data/full.pack
python3 -I -B DataBuild/build.py header --pack Data/full.pack --out Sources/CData/include/CData.h
```

The layout of the data is in the first comment of `DataBuild/tables.py`.

## License

icu4s is under the Unicode License v3 (`LICENSE`), as ICU4C and ICU4X are. It contains code and data of others: ICU4C
and CLDR (Unicode License v3, and the licenses of ICU4C's dictionaries and the time zone database), swift-foundation
(Apache 2.0 with the Runtime Library Exception) and fast-world-calendars (MIT). `THIRD-PARTY-LICENSES.txt` has their
texts and says which parts of icu4s each one covers.
