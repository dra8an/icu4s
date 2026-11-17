# Experiment 02: a manifest that tailors the data of ICU4C

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, arm64. **ICU:** 80.0.1, commit `bf835bad36a` of `unicode-org/icu`. **Repeat it:** `./run.sh`. The full output is in `out/results.txt`.

## The question

Can a tool find out which data an app uses (functions and locales), build an ICU library with only that data, and can the same app then run on that library with the same results?

This tests the organization part of the data design with real functions and real data. ICU4C stands in for the Swift components, which do not exist yet.

## The answer

**Yes.** The data library goes from 33.8 MB to 1.0 MB, and the output of the app does not change.

| ICU library | Data library | Output of the app |
|---|---:|---|
| Full | 33,833,376 bytes | the reference |
| Cut by files (kind and locale) | 1,915,680 bytes | the same |
| Cut by keys (kind, locale, and the tables and keys inside each file) | 1,040,544 bytes | the same |

The app is one binary in all 3 runs. In the 2 cut runs it loads the 3 ICU libraries from the new build, and none from the system.

## The steps

1. **The app** (`app/main.c`) uses 5 services of ICU4C: region names, language names, date formatting, collation and currency formatting. Each argument is one request, for example `dates:de`.
2. **The usage of the app** is 6 requests: `regions:de regions:ja dates:de collate:de collate:sv currency:fr`.
3. **The recording.** ICU4C, built with `--enable-tracing`, reports each data access. The app writes them to a file: 1,278 accesses in 30 files.
4. **The manifest** (`tools/icu4c_manifest.py collect`, result in `out/manifest.json`). The tool sorts the accesses with a small registry: each data tree of ICU4C is one kind, and for 3 tables it knows where the key is (the calendar, the numbering system, the collation type).
5. **The filter files** (`filters`, results in `out/filters-*.json`). The tool writes the manifest in the form that the data build of ICU4C reads.
6. **The build.** ICU4C is configured with `ICU_DATA_FILTER_FILE` and built. On this machine that takes about 30 seconds.
7. **The proof.** The app runs with each library, selected with `DYLD_LIBRARY_PATH`, and the outputs are compared.

## The manifest

| Kind | Locales | Tables and keys |
|---|---|---|
| `names/regions` | de, ja | regions |
| `collation` | de, sv | the types `default` and `standard`, and the root data |
| `currencies` | de, fr | currencies, currency spacing, currency metadata |
| `zones/names` | de | zone names |
| `locale` (dates, numbers and more) | de, de_DE, en, en_US, fr | dates of the Gregorian calendar, numbers of the system `latn`, and 4 small tables |
| `core` | none | 7 supplemental files: likely subtags, time zone rules, metazones, numbering systems, week data and others |

Each kind has its own list of locales. Collation needs `de` and `sv`, region names need `de` and `ja`, and no other kind needs `ja`.

## The data by kind

| Kind | Full | Cut by files | Cut by keys |
|---|---:|---:|---:|
| Collation | 3,380,552 | 1,005,968 | 613,508 |
| Core (supplemental files) | 685,156 | 535,328 | 299,388 |
| Currencies | 3,021,652 | 97,984 | 40,524 |
| Locale (dates, numbers and more) | 3,371,450 | 206,128 | 27,308 |
| Time zone names | 3,392,204 | 26,436 | 26,412 |
| Region names | 1,266,420 | 15,000 | 14,172 |
| Converters | 5,148,988 | 0 | 0 |
| Language names | 3,577,852 | 0 | 0 |
| Break iteration | 3,422,177 | 0 | 0 |
| Units | 3,204,960 | 0 | 0 |
| Spellout rules | 1,353,448 | 0 | 0 |
| Transforms | 1,098,268 | 0 | 0 |
| Other (normalization, names, string prep) | 473,464 | 0 | 0 |
| **Total of the data files** | **33,396,591** | **1,886,844** | **1,021,312** |

All sizes are bytes. After the cut, collation is 60% of the data: its root table does not depend on the locale.

## Control: requests that are not in the manifest

The same app, with 6 requests that the recording did not have:

| Request | Full library | Library cut by keys |
|---|---|---|
| `regions:fr` | Allemagne, Japon, États-Unis, Brésil | DE, JP, US, BR |
| `languages:de` | Deutsch, Japanisch, Französisch, Schwedisch | de, ja, fr, sv |
| `dates:ja` | 2026年11月16日 13:00:00 GMT+1 | November 16, 2026 at 1:00:00 PM GMT+1 |
| `collate:ja` | (the same order) | (the same order) |
| `currency:ja` | €1,234,567.89 | €1,234,567.89 |
| `dates:fr` | 16 novembre 2026 à 13:00:00 UTC+1 | 16 novembre 2026 à 13:00:00 GMT+1 |

This shows 2 things:
* The data is really not in the library.
* **Missing data does not stop the app.** ICU4C falls back to root. For some requests it sets a warning code, for `dates:ja` and `dates:fr` it sets none. The last row is the hard case: the French date is almost right, because the French numbers were in the manifest for another request, but the French zone names were not.

## What this means for the design

* The manifest, with a list of locales for each kind, is enough to build a correct library. Function and locale are independent cuts.
* The registry is small: 9 trees and a table of 3 key depths gave a cut of 97%.
* A recording is a working source for the manifest. It is the "test run" source of the design document.
* The fallback of ICU4C makes a wrong manifest invisible. The design needs the result to carry the locale that was really used, and a strict mode.
* The default locale of the machine (`en_US`) is in the manifest, because ICU4C reads it. A manifest must fix the default locale, or it differs between machines.

## Limits

1. **The manifest comes from one recording, not from the code.** A request that the run did not make is not in it. ICU4C loads data by name at run time, so it has no request symbols.
2. **Only the data is cut.** The code libraries stay at 5.9 MB.
3. **The inputs of the app are fixed.** The cut by keys keeps whole tables (all regions, all months), so other dates and other regions should work, but that is not tested.
4. **6 requests, 5 services, 4 locales.** Break iteration, converters, units and transforms are not used.
5. **Only macOS.** The library is selected with `DYLD_LIBRARY_PATH`.
6. **The filter of ICU4C does the cut**, from the source data. The pack of the design document is not part of this experiment.

## Files

| Path | Content |
|---|---|
| `app/main.c` | the app |
| `tools/icu4c_manifest.py` | the manifest tool: `collect`, `filters`, `sizes` |
| `run.sh` | repeats everything |
| `out/manifest.json` | the manifest |
| `out/filters-files.json`, `out/filters-keys.json` | the filter files for the data build of ICU4C |
| `out/profile-*.txt` | the output of the app with each library |
| `out/results.txt` | the full output of `run.sh` |
| `work/` | the copy of the ICU source, the 3 builds and the recording (not kept in git, about 580 MB) |
