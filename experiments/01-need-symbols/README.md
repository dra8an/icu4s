# Experiment 01: can the symbols of an app say which data it needs?

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, Apple Swift 6.4.2, SwiftPM, arm64. **Repeat it:** `./run.sh`. The full output is in `out/results.txt`.

## The question

ICU4X finds the data of an app in two steps: the linker removes the markers that no code uses, then a tool searches the built app for the marker tags that are left. The prototypes of 2026-10-23 showed that this works in normal Swift only with 3 compiler flags, and not at all with LTO in ICU4X.

This experiment tries another way. Each table is one C symbol. An identifier such as `.gregorian` is a value that refers to the symbol of its table, and this reference is compiled into the app, not into the library. Then:

1. Do the object files of the app name exactly the tables that the app uses?
2. Does the linker keep only those tables, with no special flags?
3. Does a missing table stop the build with a clear message?
4. Does all of this also work when the library and its data are a shared library?

## The answer

**Yes to all 4, with style 3 below.** Styles 1 and 2 fail in at least one case.

| | Style 1: a calendar is a type | Style 2: a calendar is a Swift static value | Style 3: a calendar is a C inline value |
|---|---|---|---|
| How | `TypedDateFormatter<Hebrew>`, the data behind a protocol conformance (as an ICU4X marker) | `static var gregorian`, marked `@_alwaysEmitIntoClient` | a `static inline` C function in the data header, which Swift imports as `ICUCalendar.gregorian` |
| App, release: tables kept | **all 3** calendars | only the tables in use | **only the tables in use** |
| App object files name the needs, release | no | yes | **yes** |
| App object files name the needs, debug | no | yes | **yes** |
| The library itself asks for tables | all, always | none in release, **all in debug** | **none** |
| Cut data links, release | no | yes | **yes** |
| Cut data links, debug | no | **no** | **yes** |

Notes:
* Style 2 with only `@inlinable`, not `@_alwaysEmitIntoClient` (the module `ICUValueInlinable`), fails in release too: the library keeps a public copy of the getter, and that copy keeps the table. An app that uses no data then still holds the table, and cut data does not link.
* Style 2 fails in debug because a debug build also writes the bodies of these static values into the library, so the library asks for every table.

## The measures (style 3)

Each table is 16,384 bytes. "Asks for" is the list of undefined `icu4s_` symbols in the object files of the app.

| App | Code in the app | Asks for | Tables in the release app |
|---|---|---|---|
| `AppCNone` | imports the library, uses no data | nothing | none |
| `AppCGregorian` | `ICUDateFormatter(calendar: .gregorian, locale: .de)` | `dates_names_gregorian_v1`, `locale_de` | `gregorian` |
| `AppCDynamic` | a calendar from a name at run time | `locale_en` (and the lookup module asks for all 3 calendars) | all 3 calendars |

The table of region names is in no app, because no app uses it.

**Data cut to the Gregorian table:**

| App | Release | Debug |
|---|---|---|
| `AppCNone` | links | links |
| `AppCGregorian` | links, 16 KB of tables | links |
| `AppCDynamic` | stops: `"_icu4s_dates_names_hebrew_v1", referenced from: ICUDynamicC.icuCalendar(named:)` | stops, same symbols |

**The library and the data as one shared library** (`Consumer/`):

| Case | Result |
|---|---|
| App with the full library | The app holds no tables. Its list of imports is `dates_names_gregorian_v1 locale_de`: the need list is in the built app itself. |
| Library built with the Gregorian table only | 72,376 bytes, against 123,272 bytes for the full library |
| App that uses `.gregorian`, with the cut library | links and runs |
| App that uses `.hebrew`, with the cut library | stops at link: `"_icu4s_dates_names_hebrew_v1", referenced from: _main` |
| App linked with the full library, started with the cut library | stops at launch: `dyld: Symbol not found: _icu4s_dates_names_hebrew_v1` |

## What this means

* A table symbol can be the request and the data at once. The same list of symbols drives the static link, the shared library and the tool that collects the needs of an app.
* The need list comes from the object files, so it does not depend on what the linker removes. It works in a debug build. It should also work with LTO, which is not tried here.
* A locale that the code names (`.de`) is a symbol too, so a tool can collect those locales. A locale that comes from the user at run time is not.
* Code that turns a name into a calendar at run time still refers to every calendar. That is the same limit as before, but now it is one explicit module.

## Limits

1. Only macOS on arm64. Linux, Windows, WebAssembly and Embedded Swift are not tried.
2. The tables are test bytes, not real data. The format of a table and the lookup of a locale inside it are not part of this experiment.
3. The identifier values are declared in a C header and `@_exported` from the Swift module. The effect on the documentation and on the names of the API is not studied.
4. Each table is one C file. One file with many tables is not tried on Linux, where the linker removes whole sections.
5. The build that first collects the needs and then makes the data (2 passes) is not built. The data set here is selected by hand, with `ICU4S_DATA`.

## Files

| Path | Content |
|---|---|
| `tools/gen_tables.py` | writes the C data target: the tables, the locale anchors and the header |
| `Sources/CICUData/` | the generated data target |
| `Sources/ICUGeneric/`, `ICUValueSwift/`, `ICUValueC/` | the library in styles 1, 2 and 3 |
| `Sources/ICUValueInlinable/` | style 2 with only `@inlinable` |
| `Sources/ICUDynamicSwift/`, `ICUDynamicC/` | the lookup of a calendar by name |
| `Sources/App*/` | the test apps |
| `Consumer/` | a second package that uses the shared library |
| `tools/needs.sh`, `tools/tables.sh` | the 2 measures |
| `run.sh` | repeats everything |
