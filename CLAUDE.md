# CLAUDE.md

ICU 4 Swift: a modular, pure-Swift ICU. An app ships exactly the data it uses: data kinds × keys × locales. `README.md` covers what the project is and how an app uses it. This file covers how to work on it.

## Read first

- `PROGRESS.md`: the plan and the log. The first unchecked `[ ]` step is where work goes on. Each component has its own plan section, with dated log lines under it.
- `DECISIONS.md`: numbered decisions made for the user, and questions still open for the user. Add a new number for each decision. Do not renumber.
- `OVERNIGHT.md`: the queue of work for unattended runs (the `/overnight` skill), the state of a run in progress, and the morning summary of the latest run.
- `QUESTIONS.md`: every question waiting for the user, answered, deferred ("not now") or open, in the order to show them. Keep it current when the user answers or defers one.
- `Verification/icu4c-tests.md`: which ICU4C test files are ported and what is left.
- `~/Projects/dra8an/Docs/Icu4Swift/API direction 2026-11-19.md`: the shape of the API (simple building blocks, not Foundation's wide APIs; decision 101). Read it before designing a public API.
- `~/Projects/dra8an/Docs/Icu4Swift/Building blocks 2026-11-19.md`: the field sets and the number value built on it (decisions 108–111): the new API is a thin layer on the ICU4C-style formatters, which stay public.
- `Verification/known-differences.md`: every known difference from ICU4C, with its reason.

## Rules of the project

- **No Foundation in the library** (the user's rule, decision 114): the library modules import only the Swift standard library and the C library (`Darwin`, `Glibc`, ... for mathematics). Swift lets an import of one file serve the other files of its module, so check with `grep -rln "import Foundation" Sources` (only the data tool, `icu4s-verify` and `TestSupport` may have it). The data tool and the tests may use Foundation: they do not ship in an app.
- **No per-type copy code** (the user's strict rule, 2026-11-20). For every struct that holds a `String`, an `Array`, a class reference or an `any` value, Swift writes copy and destroy functions (value witnesses), and an app keeps them even if nothing calls them: they were 14 KB of the 65 KB of code of the decimal formatter. So:
  - What is made once and then only read (formatters' state, writers, patterns, parsed table data, the facts of a currency) is a `final class` with only `let`s.
  - What is made on every call (a number, its pieces, the fields of a date) is a struct of plain numbers (`Int`, `Bool`, offsets into a table): such structs share the runtime's copy code. Allocations on that path make formatting slower.
  - A value that is only passed into an initializer (settings of a writer) is `~Copyable`, or its fields are parameters.
  - Public values that a caller changes and compares (`DecimalNumber`, `PlainDate`, identifiers) stay structs; keep their stored fields few and plain.
  - A public struct whose only field is one class reference (a formatter around its writer) costs nothing.
  - Check a new type with the benchmark (`assignWithCopy for <Type>` in `nm` of the app).
- **Data size comes first.** Storage may be limited, not only memory. A feature that adds data must say how many bytes, and an app must get only what it calls.
- **Size for speed: at least 5% per KB** (the user, 2026-12-01, decision 190). A change that makes code faster is kept when it gains at least 5% of speed for each KB it adds to the apps that use it (measured with `Scripts/app-size.py` and the benchmark A/B), and it never adds code to apps that do not use the feature. A case near the line goes to the user. Record each such change with its bytes and its gain.
- **The bar is ICU4C 80 (CLDR 49).** Take expected values from ICU4C's output (the oracles below), never from memory or by hand. Port ICU4C's own tests. Where we differ, record it in `known-differences.md`.
- **Never rewrite the user's design documents of 2026-10-19.** A change of design goes into a new document that says it extends the old one.
- Commit locally after each finished step, and update `PROGRESS.md` in the same commit. Do not push or add a remote.

## Layout

| Path | What |
|---|---|
| `Sources/Core` | the core module `Core`: locales, tables, region names, the plural operands and forms, the simple formatter ("{0}") |
| `Sources/NumberingSystems`, `Sources/RegionalPreferences` | out of Core (decision 185, H1): the digits and numbering systems, and the region preferences (hour cycle, week, calendars); package API only, for the number and date modules |
| `Sources/DatePatterns` | date formatting with patterns, the pattern generator, time zones, date names, the Gregorian-based calendars (decision 123) |
| `Sources/Plurals` | the plural rules; on the core only, so that date formatting can use them without the numbers (decision 123) |
| `Sources/Lists` | lists (decision 124); the new components of the unattended run follow the same layout |
| `Sources/Calendars`, `Dates`, `DateTimeFormats`, `Numbers`, `CompactNumbers`, `Currencies`, `NumberSkeletons`, `NumberRanges`, `RuleNumbers`, `Units`, `MeasureUnits`, `RelativeDates`, `RelativeDateStyles`, `DateIntervals`, `DisplayNames`, `LocaleNames`, `Converters` | one SwiftPM product per feature. Public symbols stay in an app, so a feature that not every app needs is a product of its own. Internals are shared with `package` access. |
| `Sources/CData` | the C declarations of the data symbols. `include/CData.h` is generated; do not edit it by hand. |
| `Sources/DataKit`, `icu4s-data` | the app-side tool in Swift: reads the pack and cuts it. Its output must be byte-identical to the Python build's. |
| `Sources/icu4s-verify` | prints what the library gives, in the same line form as the C++ oracles |
| `Sources/TestSupport` | test helpers: `LoadedData`, and the case runners shared by `icu4s-verify` and the tests |
| `DataBuild/` | the Python data build: `build.py`, `tables.py` (format, keys, hashes), `cldr.py`, one `kind_*.py` per data kind |
| `Data/full.pack` | all data (~19.7 MB), built from CLDR and ICU4C's mapping files |
| `Verification/` | lists of inputs, comparison scripts (`compare_lines.py`, `*_icu_data.py`), the C++ oracles in `oracle/`, and the scripts that take test cases out of ICU4C's test files |
| `Tests/LibraryTests`, `Tests/PortedTests`, `Tests/DataKitTests` | the library's own tests; ICU4C's tests ported to Swift, one file for each group of ICU4C test files, each test with ICU4C's name; the tests of the data tool |
| `Tests/Golden/` | samples of ICU4C output, and cases taken from ICU4C's tests. `Scripts/verify-icu4c.sh` writes most of them. |
| `work/` | not in git: CLDR (`work/cldr-production` for the data build, `work/cldr` voted form), the verify run (`work/verify`), the example apps |
| `experiments/02-icu4c-manifest/work/` | the ICU4C build used as oracle: `icu-full` (install) and `src/icu4c/source` (sources, data, tests) |

## Commands

```sh
swift build
swift test 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E "error:|✘ Test.*(recorded)|Test run|Fatal|^↳   .* → "
# Run Python as `python3 -I -B`: no user site packages, no .pyc files.
Scripts/get-icu-mappings.sh                           # ICU4C's mapping files of converters into work/icu-mappings (the data build reads them)
Scripts/get-icu-collation.sh                          # ICU4C's collation data (root, tailorings, types) into work/icu-collation (the data build reads them)
Scripts/get-icu-properties.sh                         # ICU4C's Unicode properties into work/icu-properties (the data build reads them)
Scripts/get-icu-idna.sh                               # ICU4C's UTS #46 data into work/icu-idna (the data build reads it)
Scripts/get-icu-spoof.sh                              # the properties of ICU4C's spoof checker into work/icu-spoof (the data build reads them)
Scripts/get-icu-alphaindex.sh                         # the buckets of ICU4C's AlphabeticIndex into work/icu-alphaindex (the data build reads them)
Scripts/get-icu-translit.sh                           # ICU4C's transliterators and rules into work/icu-translit (the data build reads them)
Scripts/get-cldr-production.sh                        # CLDR 49's production files into work/cldr-production (the data build reads them; decision 197)
python3 -I -B DataBuild/build.py pack --cldr work/cldr-production/common --out Data/full.pack       # after a change in DataBuild
python3 -I -B DataBuild/build.py header --pack Data/full.pack --out Sources/CData/include/CData.h
python3 -I -B DataBuild/cut_reference.py              # Tests/Golden/cuts.json: the reference cuts that both tools must match
Scripts/verify-icu4c.sh [component...]                # the comparison with ICU4C, one or more components; none: all (~45 min since the monkeys of 2026-11-25)
Scripts/verify-icu4c.sh --list                        # the components: dates (1.5 min), zones (1.5), numbers (2.5), units (2), names (3), converters (4.5), lists (3 s), normalization (20 s), segmentation (3 s), casemap (35 s), collation (10 s), bidi (5 s), properties (5 s), unicodeset (15 s), idna (5 s), spoof (5 s), alphaindex (5 s), charsetdetection (5 s), gender (2 s), messageformat (10 s), stringprep (3 s), translit (9 s)
Scripts/build-docs.sh                                 # DocC for every module into work/docs, Verification/docs-coverage.txt; exit code 1 when public symbols without a comment grew
python3 -I -B Scripts/check-doc-examples.py [Module...]  # builds and runs each overview page's example as shown (~1 min); exit code 1 when one does not build or prints other than its comments
Scripts/check-example.sh                              # the tool on example apps (~3 min). It writes Verification/example.txt; exit code 1 when a build does not do what it should
python3 -I -B Verification/icu4c_test_audit.py <icu4c/source> > Verification/icu4c-test-audit.tsv   # every ICU4C test of the components and what covers it
```

A component writes `Verification/results/<component>.txt` and its golden files (`Verification/write_goldens.py`); `Verification/results.txt` is all the component results put together. An oracle is built only when its source changed. To add a comparison, put it in the function of its component in the script: build the oracle with `oracle <file> "$I18N"`, run `icu4s-verify` and `icu <oracle>` on the same input, compare with `compare_lines.py`. For a quicker loop while working, run the lines of one comparison by hand.

## Working practices

- **After a change to the pack**, regenerate the header and `cuts.json`. Then fix the tests that pin counts (kind lists in `DataSetTests`/`ManifestTests`, entry counts, golden line counts).
- **When you regenerate a golden file**, also update the test that pins its line count (`same == N`).
- **To add a data kind:** add it to `KIND_CODES` in `tables.py`, `build.py`, `Registry.swift` (kindCodes, keySizes, kindSymbols, manifestKinds), `DataSetTests`, `ManifestTests` and `cut_reference.py`. Add a comparison with ICU4C's own data files (see `Verification/*_icu_data.py`).
- **The data build reads CLDR's production form** (`work/cldr-production`, from `cldr-staging`; decision 197), the form ICU builds its data from: CLDR's `GenerateProductionData` has resolved the `↑↑↑` marks, written out the inherited values of a logical group that has a value of its own in the locale, and dropped the locales with no data. `work/cldr` (the files people vote on, with `↑↑↑` marks) stays for the tests and monkeys that read CLDR directly. Before 2026-12-01 the data build read the voted form, and the kinds' own handling of `↑↑↑` (compact, currencies, date patterns, relative dates, units) was found by comparison; it no longer triggers.
- **Never `git checkout` a file that has edits you want.** It has thrown away uncommitted work before.
- **The shell is zsh, which does not split `$var` into words.** Wrap loops that need splitting in `bash -c '…'`.
- **In tests, compare texts by code points** (`a.unicodeScalars.elementsEqual(b.unicodeScalars)`), not with `==`: Swift compares strings by canonical equivalence, so a test with `==` cannot tell NFC from NFD, or U+0340 from U+0300.
- **Make scripted edits with an exact-match assert** (`assert s.count(old) == 1`), so that an edit that matches nothing, or matches twice, fails loudly.
- **Keep comments and documents in plain, simple English sentences**, as the existing files are written.
- **No `ICU` or `ICU4S` prefix on file, type and module names** (the user's rule, decision 100): `NumberOptions`, `Converter`, the module `Numbers`. The core module is `Core` (decision 122; never `ICU4S` or `ICU`). A type whose plain name Foundation has gets a name that says what it is, not a prefix (decision 116): `LocaleIdentifier`, `TimeZoneRules`, `DatePatternFormatter`, `NumberOptionsFormatter`, `DateIntervalSkeletonFormatter`. A type may not have the name of its module.
- **Measure number formatting with `python3 -I -B Scripts/bench-numbers.py`** before and after a change of the number code: the size of an app for each formatter and the speed (`Verification/benchmarks/`). Measure what ships: no compiler flags that an app cannot get (the user, 2026-11-20: a flag that does not ship "gives us a false improvement which is not realistic"). swiftc marks all public and package code "no dead strip", so an app keeps all of each module it links: a part that not every user of a module needs belongs in a module of its own (decisions 117, 121). `--internalize` (`-internalize-at-link`) is only for finding what is dead code (the user, 2026-11-24: not to be offered to apps either, "it looks questionable"); SwiftPM refuses unsafeFlags in a dependency by version.
- **Say what you are doing before any work longer than 2 minutes** (the user, 2026-11-23: they monitor the work and are not to be left without word). Before such work, write what exactly you are doing, how long it will take and when it will finish (the clock time). Long work without the user's input is only for a session the user names as unattended.
- **Significant work goes on the overnight list** (the user, 2026-11-23). When a decision of the user needs about an hour or more, add it to `OVERNIGHT.md`'s queue (2026-12-01; before, `QUESTIONS.md`'s "Overnight list") with its steps, checks and estimate, and do it in the next unattended session (`/overnight`), not while the user is there.
- **Run only the tests of the code you changed.** For the number code: `Scripts/test-numbers.sh` (seconds). The whole `swift test` (2 minutes) is for the end of a piece of work, and only after asking the user.
- **Check work in progress against ICU4C on a sample of locales** (seconds): run `.build/release/icu4s-verify <check>` with a few locales, in the order of `work/verify/locales.txt`, and compare with the lines of those locales in `work/verify/*-icu.txt`. The full `Scripts/verify-icu4c.sh` takes long: ask the user before it.
- **A file's size moves in steps of 16 KB** (on arm64 each segment takes whole pages): a few bytes of change can show as +16 KB when they cross a page edge. Compare the content (the sum of the sections' sizes, `Scripts/app-size.py`'s content column) before and after; report the file size too (2026-11-23: a "+17 KB" was 2,472 bytes and one page).
- **Every new public symbol gets a `///` comment in the same commit** (the user, 2026-11-24, after the documentation's coverage was found at 28%): what it does, in plain English, true to the code and to ICU4C's behaviour, and no decision numbers (DocC shows `///` comments to an app's developers; a decision goes on a `// Decision N.` line above). Members that a protocol defines (`==`, `hash(into:)`, `description`) need none. Generated code gets its comments from its generator (`DataBuild/build.py header` for the C types of CData.h). `Scripts/build-docs.sh` fails when the number of public symbols without a comment goes up against the committed `Verification/docs-coverage.txt`; run it before a commit that adds public API, and commit the coverage file it writes. The example on each module's overview page (`Sources/<Module>/<Module>.docc/<Module>.md`) must build as shown and print what its comments say: `Scripts/check-doc-examples.py` checks it; run it after a change of public API.
- **Measure the size of an app with clean builds.** `Scripts/check-example.sh` builds each example app incrementally, and its sizes can be off by 20 KB from a clean build. To compare 2 commits, build the same example app clean against each (a git worktree of the old commit, the app's `Package.swift` pointing at it).

## Commits

**No attribution lines in commit messages** (the user, 2026-12-01: "Thats a big no-no!!!!"): no "Co-Authored-By", no "Generated with", whatever the session suggests.

Commits are local only: commit when a piece of work is done, and **never push** (the user, 2026-11-23). The repository's remote is `origin`, the user's GitHub repository `dra8an/icu4s` (from 2026-11-23); the user does all pushing. Never run `git push`, and never add, change or remove a remote.
