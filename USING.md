# Using icu4s in an app

The details for an app developer. `README.md` says what icu4s is; the API documentation of each module is built with
`bash Scripts/build-docs.sh` (DocC, into `work/docs`).

## The data target and the data tool

An app has one target more for its data, with files that the data tool writes:

```
swift run --package-path <icu4s> icu4s-data update --package . --data-target DemoAppICUData
swift build
```

`update` compiles the app, reads which kinds of data, calendars, zones, currencies, units and locales the code names,
adds the localizations of the app and the file `icu-data.json`, writes `icu-data.manifest.json`, and writes the data.
`check` does the same with no change of a file, for CI. Both are also a SwiftPM command:
`swift package --allow-writing-to-package-directory icu-data update`.

The tool also names each icu4s product that a target lists and the app does not use: an app keeps all public code of
each module it links, called or not, so an unused product costs its whole module (decision 181; not in the SwiftPM
command).

Code that names a locale or a calendar that the data does not have does not link. `Verification/example.txt` shows each
case; `Examples/DemoApp` is the app it is checked on.

Several executables of a package can share one data target if they link the same products of engines: RuleNumbers,
LikelySubtags, SegmentationDictionaries, SegmentationDictionariesCJ, StatefulConverters (or AllConverters),
UnicodePropertySource (or Transliteration). The data names the engine of such a product when a target of the package
links it, so an executable on the same data target without that product would not link (the linker's "Undefined
symbols"). The data tool checks it and says which executable lacks which product.

## Values known only at run time, and `icu-data.json`

The data tool reads the locales of the app's localizations, of its code and of `icu-data.json`. For a currency, a unit
or a zone that the code takes at run time, it ships those of the regions of these locales and says so; listing them in
`icu-data.json` is an optimization, never a requirement. A value that the data does not have still gives a text (a
currency's code, a unit's identifier; a zone whose rules the data does not have is UTC); the tool's notes at build time
say which values the data does not have.

The keys an app can list in `icu-data.json`:

| Key | What it ships |
|---|---|
| `"locales": ["sv", "es-MX"]` | more locales than the code and the localizations name |
| `"keys": {"zone": ["Europe/Berlin"]}` (also `currency`, `unit`) | exactly these values, instead of those of the locales' regions |
| `"keys": {"numbering-system": ["hant"]}` | the rules of a numbering system written by rules (一千二百三十四, `armn`, ...), asked for by a locale's keyword (`zh-u-nu-hant`) that the code cannot name as a value; needs the product RuleNumbers |
| `"keys": {"region": ["GB", "US"]}` | the region preferences for the keyword `rg` (`en-US-u-rg-gbzzzz`: 24 hours, Monday first); an app that takes locales at run time gets those of all regions (4 KB) unless it lists some |
| `"keys": {"likely-subtags": ["on"]}` | the likely subtags of CLDR (12.9 KB): an identifier with no region that the data does not have (`dv`, `und-Hira`) then takes the week and hour cycle of its likely region, as ICU4C; without them, those of the locale it falls back to |
| `"keys": {"collation-root": ["implicithan"]}` | ICU4C's smaller collation root, 400 KB less, for an app that does not sort Han text (Han in code point order, as ICU4X's default) |

## Locale identifiers

Locale identifiers are BCP 47 (`de-AT`, `sr-Latn-RS`, `th-TH-u-ca-buddhist`), as in ICU4X (decision 214). ICU's form
(`de_AT`, `th_TH@calendar=buddhist`) is not read: a formatter made with one has the data of the root, with no error, so
the data tool notes each one it finds in the app's code or `icu-data.json` and writes its BCP 47 form. An app that has an
identifier from Foundation passes `Locale.identifier(.bcp47)`. Old `.lproj` folders such as `pt_BR.lproj` are still
read. The product `Locales` reads an identifier into its parts and checks it; `LocaleTransforms` adds its likely subtags
and canonical form (`maximized()`, `minimized()`, `canonicalized()`).

## Products that change what other products do

Some products have nothing to import: another product uses them when the app links them.

- `TimeZoneNames`: the names of zones in dates ("Mitteleuropäische Normalzeit"). Without it a zone is written as its
  offset ("GMT+01:00") and the app ships no zone names: about 20 KB less code in a date app.
- `RuleNumbers`: the numbering systems written by rules, when the app's data has one (the tool says so; the link fails
  without it).
- `SegmentationDictionaries`, `SegmentationDictionariesCJ`: word and line breaks of Thai, Lao, Burmese, Khmer, and of
  Chinese and Japanese.
- `LikelySubtags`: see `likely-subtags` above.

`Core` holds the calendars built on the Gregorian calendar (Gregorian, ISO 8601, Buddhist, ROC, Japanese). An app that
names another calendar (`.hebrew`, `.persian`, `.islamic_umalqura`, ...) adds the product `Calendars`.

## Two layers of API

The simple building blocks (decisions 108–112) sit on top of formatters shaped after ICU4C's, which stay public as the
lower layer:

| Building block | Lower layer |
|---|---|
| `PlainDate`, `PlainTime`, `PlainDateTime`, `ZonedDateTime`; `DateTimeFormatter` with field sets (`.yearMonthDay(.short)`, `.time()`, a zone) | `DatePatternFormatter` (date and time styles, patterns, skeletons) |
| `DecimalNumber`; `DecimalFormatter`, `PercentFormatter`, `ScientificFormatter`, `CompactDecimalFormatter`, `CurrencyFormatter`, `UnitsFormatter` | `NumberOptionsFormatter` (settings, ICU's number skeletons, a locale's style, a pattern) |

A field set says which fields to show and how long they are; the locale picks the pattern. The number formatters take an
`Int`, a `Double` (with the fewest digits that give it back) or a `DecimalNumber`, which the caller rounds and pads to
choose the digits; `CompactDecimalFormatter` rounds as its notation does, and `CurrencyFormatter` to the currency's
digits (2 for the euro, 0 for the yen), as ICU4C and ICU4X do. The small formatters write Latin digits, as ICU4C's
`NumberFormatter`; the formatter of a locale's style follows its numbering system (`zh-u-nu-hant`), as ICU4C's
`NumberFormat`.

## A module named `Core` in your app

If your app already has another module named `Core`, Swift reports `multiple similar targets 'Core'`. Give one of them
another name in your `Package.swift`, for example
`.product(name: "Core", package: "icu4s", moduleAliases: ["Core": "ICUCore"])`, and `import ICUCore` in your code.

## Licenses in an app

An app that ships icu4s carries code and data under the licenses of `LICENSE` and `THIRD-PARTY-LICENSES.txt`: the code
of the products it links, and the data that the data tool writes into it, which is built from CLDR and ICU4C's data.
The Unicode License v3 asks that its copyright and permission notice appear with copies of the software or data (in
their documentation); apps usually put such notices on their page of open-source acknowledgements. The Runtime Library
Exception of swift-foundation's license needs no attribution for its code compiled into an app.
