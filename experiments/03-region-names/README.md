# Experiment 03: region display names, from CLDR to a Swift app

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, Apple Swift 6.4.2, SwiftPM, arm64. **Data:** CLDR `release-49`. **Repeat it:** `./run.sh` (about 20 seconds). The full output is in `out/results.txt`.

## The question

Experiment 01 showed request symbols with test tables. Experiment 02 showed a manifest from a recording, with ICU4C. They never met. This experiment puts both on one small real kind in Swift:

1. Do the symbols of the code and a recorded run give one consistent manifest?
2. Does the data cut from that manifest give the same results, in a static link and in a shared library?
3. Is the data itself right?

## The answer

**Yes to all 3.**

| | Full data | Cut data |
|---|---:|---:|
| Locales in the table | 1,148 | 7 |
| The table | 1,203,130 bytes | 22,575 bytes |
| The demo app, static link | 1,290,360 bytes | 101,480 bytes |
| The shared library | 1,360,600 bytes | 98,712 bytes |
| Output of the demo app | the reference | the same |

**The data is right:** for the 489 locales that this pack and ICU4C both have, and 295 region codes, all 144,255 names are the same as the names of `uloc_getDisplayCountry` in ICU4C 80.0.1, which is built from the same CLDR 49.

## The two sources of the manifest

The demo app names 2 locales in its code (`.de`, `.ja`) and takes more locales as arguments. The recorded run got `sv` and `es-MX`.

| Source | Kinds | Locales |
|---|---|---|
| The symbols in the object files of the app | `names/regions` | de, ja |
| The symbols in the object files of the library | none | none |
| The recorded run | `names/regions` | de, ja, sv, es-MX |
| **The manifest** | `names/regions` | de, ja (code and recording), sv, es-MX (recording only) |

This is the relation that the design expects: both sources name the same kind, the code gives the locales that it names, and the recording adds only the locales that came at run time.

**The cut adds what a lookup can reach.** For the 4 locales of the manifest, the tool added `es-419` and `es` (the parents of `es-MX`) and the root. The recording is a check on this rule: the run read values from `de`, `es`, `es-419`, `ja` and `sv`, and all of them are in the cut.

## How missing data shows

| Case | Result |
|---|---|
| The code names a locale that the data does not have (`.fr`, cut data) | the link stops: `"_icu4s_locale_fr", referenced from: _main` |
| A run time locale that the data does not have (`fr`, cut data) | `(DE), (JP), ...  [not in the data, used: und]` |
| A run time locale whose language is in the data (`de-AT`, cut data) | the German names, and `[not in the data, used: de]` |

`LocalizedNames` gives the locale that the caller asked for and the locale that the lookup starts from, so the app can see a fallback. In experiment 02, ICU4C gave root data with no sign.

## What the experiment found

1. **The parents of all locales must stay in a cut.** With the cut data, `es-AR` gives "Mundo" for the region 001. With the full data it gives "mundo". The parent of `es-AR` is `es-419`, but the cut removed the record of `es-AR`, so the lookup starts at `es`, the identifier with its last part removed. The app sees `[not in the data, used: es]`, so the case is visible, but the value differs. The table of parents is core locale data: a cut by locale must not cut it.
2. **Alias locales are not in CLDR's `main` folder.** ICU4C has 53 more locales for region names, such as `iw`, `in`, `sr-RS` and `no-NO-NY`. They are aliases from ICU's own configuration. This pack does not have them.
3. **The header with 1,148 locales costs little.** The data header declares one inline function for each locale. The whole package builds in about 2 seconds.
4. **The size is close to ICU4C.** For the same 489 locales this table is 1,143,145 bytes. The region tree of ICU4C is 1,266,420 bytes, and it also holds the alternative names (short and variant forms) that this table leaves out.
5. **The 2 entry points must not wrap each other.** The component has one function for a locale that the code names and one for a locale that comes at run time. In the first version the first function called the second. In a release build the compiler then put the first into the app, and the object files of every app showed the run time function. Now both call one internal function, and the object files show which of the 2 an app uses, in debug and release builds. The build needs this to know that an app takes locales at run time.

## The parts

| Part | File | Content |
|---|---|---|
| The CLDR reader | `tools/icu4s_data.py generate` | reads `common/main/*.xml` and the parent locales, skips draft and alternative names as the ICU data build does, and keeps for each locale only the names that differ from its parent |
| The pack | `tools/pack.py` | the table format (documented in the file), its writer and reader, and the cut |
| The C tables | `tools/icu4s_data.py emit` | one symbol for the table, one anchor symbol for each locale that has data, and a header that does not change with a cut |
| The component | `Sources/ICU4S/DisplayNames.swift` | reads the table in place: `ICUDisplayNames.regions.names(in: .de)["JP"]` |
| The recording | `Sources/ICU4S/Recorder.swift` | with `ICU4S_RECORD=<file>`, writes each request |
| The manifest tool | `tools/icu4s_data.py symbols`, `recording`, `manifest`, `cut` | the 2 sources, the manifest, the cut |
| The comparison | `oracle/icu_regions.c`, `Sources/DumpAll` | every name from ICU4C and from the Swift component |
| The apps | `Sources/RegionsDemo`, `NoData`, `NamesFr`, `Consumer/` | the demo, an app with no data, an app that names `.fr`, and the demo with the shared library |

## Limits

1. **One kind.** Region names have no key other than the locale. The calendar key and the sharing between calendars come with date names.
2. **The 2 passes are a script**, not a SwiftPM plugin: build, read the symbols, cut, build again with `ICU4S_DATA=cut`.
3. **Only macOS on arm64.** Linux, Windows, WebAssembly and Embedded Swift are not tried.
4. **The tools are Python.** The component is Swift.
5. **The recording code is always in the library.** A real library would compile it only on request.
6. **The locale parser is small.** It handles the case of the parts and `_` or `-`. It knows no aliases and no likely subtags.
7. **Alternative names** (`alt="short"`, `alt="variant"`) are not in the table.
8. **The pack file holds one table.** The index over several kinds is not needed yet.

## Files

| Path | Content |
|---|---|
| `run.sh` | repeats everything |
| `out/results.txt` | the full output of `run.sh` |
| `out/manifest.json`, `out/requests-*.json` | the manifest and its 2 sources |
| `out/demo-*.txt`, `out/shared-*.txt` | the output of the demo with each data set |
| `Data/` | the generated C targets (made by `run.sh`, not kept in git) |
| `work/` | the CLDR files, the packs and the comparison files (not kept in git) |
