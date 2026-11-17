# Experiment 06: the manifest as a part of the build of an app

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, Apple Swift 6.4.2, SwiftPM. **Repeat it:** `./run.sh` (about 45 seconds). The full output is in `out/results.txt`.

## The question

The cut is the default (decided on 2026-11-16). So a normal build must ship only the data of the manifest, and something must write the manifest from the app. Experiment 03 did this with a script inside one package. Can it work for an app that uses the library as a dependency, with 2 commands that a developer can learn, and how much of it can be a SwiftPM plugin?

## The answer

**Yes, as a command-line tool, and as a SwiftPM command.** A SwiftPM build plugin cannot write the data during the build on this toolchain.

| Part | Result |
|---|---|
| The library as a dependency, the data in the package of the app | works, static link |
| `update`: compile, collect, write the manifest, write the data | works |
| The normal build after it | links only the data of the manifest. The app is 104,360 bytes. The full table alone is 1,203,130 bytes. |
| `check`, for CI | says if the manifest is what the app needs now, with an exit code |
| Code that is ahead of its data | the normal build stops at the link and names the symbol. `check` names the missing locale. `update` fixes it. |
| An app that takes locales at run time, with no list | `update` stops and says what to add |
| The same 2 commands as a SwiftPM command plugin | work, with 2 flaws (below) |
| A SwiftPM build plugin that writes the data during the build | does not work: SwiftPM does not compile C files that a plugin writes |

## The layout

```
ICU4SKit/                   the library, as an app depends on it
  Sources/ICU4S/            the Swift component
  Sources/CICU4SData/       only the declarations of the data symbols
  Data/full.pack            the full data of the release
  Plugins/                  the SwiftPM plugins
DemoApp/                    an app
  Package.swift             depends on ICU4SKit, and has one data target
  icu-data.json             the configuration, written by a person: {"locales": ["sv", "es-MX"]}
  icu-data.manifest.json    the manifest, written by the tool, to check in
  Sources/DemoAppICUData/   the data, written by the tool
```

The library holds no data tables. The app owns its data: one more target in its `Package.swift`, with files that the tool writes.

## The 3 sources, in one run

The demo app names `.de` in its code, is localized in English and Japanese, has `sv` and `es-MX` in its configuration, and takes more locales as arguments.

```
icu-data.manifest.json: written
  + kind names/regions
  + locale de (asked by: code)
  + locale en (asked by: localizations)
  + locale es-MX (asked by: configuration)
  + locale ja (asked by: localizations)
  + locale sv (asked by: configuration)
data: names/regions  27,826 bytes (the full table: 1,203,130 bytes)
```

## Code that is ahead of its data

One more line in the app uses `.fr`, and nobody runs `update`:

| Command | Result |
|---|---|
| `swift build` | `Undefined symbols: "_icu4s_locale_fr"` |
| `check` | `icu-data.manifest.json is not what the app needs now: + locale fr (asked by: code). Run the update command.` Exit code 1. |
| `update`, then `swift build` | the manifest gets `fr`, and the build works |

## A better cut

Experiment 03 found that a cut could give a wrong name: with `es-MX` in the data and `es-AR` not, a lookup of `es-AR` started at `es`, not at its parent `es-419`. The cut of this experiment keeps 2 kinds of helper records, which have no names of their own:

| Record | Example | Effect |
|---|---|---|
| Whole | `de-DE`: no names of its own, parent `de` | the lookup gives the same names as with the full data, and says "complete" |
| Redirect | `es-AR`: parent `es-419`, its own names are cut | the lookup starts at `es-419`, and says "not complete" |

The component now reports `isComplete`: true when the names are the same as the full data gives.

```
de-DE: Deutschland, Japan, Vereinigte Staaten, Welt
es-AR: Alemania, Japón, Estados Unidos, mundo   [the data is not complete for this locale, used: es-419]
en-GB: Germany, Japan, United States, world   [the data is not complete for this locale, used: en]
fr: (DE), (JP), (US), (001)   [the data is not complete for this locale, used: und]
```

**The check** (`tools/check_cut.py`): for 6 different cuts, for each of the 1,148 locales of CLDR and each of the 295 region codes, a lookup that says "complete" gives the name of the full table. 338,660 names for each cut, 0 wrong. The 54 helper records of the demo cost 1,269 bytes: the table is 27,826 bytes with them and 26,557 bytes without.

## What SwiftPM allows

| Tried | Result |
|---|---|
| A command plugin: `swift package --allow-writing-to-package-directory icu-data update` | works. The plugin builds the package and runs the tool on the object files. |
| The same on an app whose code is ahead of its data | the manifest and the data are written correctly, but the command ends with exit code 1, because the build inside it did not link |
| The same on a new app with no folder for its data target | SwiftPM cannot load the package, so no plugin can run. The folder must exist first. |
| A build plugin that writes the data files before each build | the plugin runs and writes the files. SwiftPM then says `C source file generation not enabled` and does not compile them. The tools versions 6.2, 6.3 and 6.4 give the same result. |
| A build plugin that looks up `python3` by name | refused. A build plugin can use only tools of the package, or a path. |

So with SwiftPM today, the data files must be in the source folder of the app, written by the `update` command. They can be checked in, or left out of git and written again on each machine.

## Limits

1. **Only SwiftPM on macOS.** Xcode projects, CMake and Linux are not tried.
2. **The tool is Python**, run by path from this folder. A real tool would be one program that the package brings.
3. **The first run needs the tool, not the plugin** (see above).
4. **The object files of the whole build folder are read.** Old object files of another configuration could add a request that the app no longer has.
5. **One kind.** The helper records are made for region names. Other kinds need the same idea for their own layouts.
6. **The linker message is the raw one.** It names `_icu4s_locale_fr`, and it does not say "run the update command". Only `check` says that.

## Files

| Path | Content |
|---|---|
| `tools/icu_data.py` | the tool: `update`, `check`, `emit` |
| `tools/check_cut.py` | the check of the cut against the full table |
| `ICU4SKit/` | the library package, with the 2 plugins |
| `DemoApp/` | the app package |
| `run.sh` | repeats everything |
| `out/results.txt` | the full output |
