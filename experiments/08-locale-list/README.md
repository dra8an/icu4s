# Experiment 08: the locales of ICU, and one list of locales for all tables

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, Apple Swift 6.4.2, SwiftPM. **Repeat it:** `./run.sh` (about 1 minute). The full output is in `out/results.txt`.

## The decisions that this experiment carries out

Experiment 07 ended with 3 questions. The answers of 2026-11-16:

| Question | Answer | What this experiment does |
|---|---|---|
| ICU4C differs from the rule of CLDR in 204 names of 7 locales. Follow CLDR or ICU4C? | Not important, easy to change later | Nothing. The tables still follow the rule of CLDR, and the 204 names are still different. |
| CLDR has 1,148 locales and ICU ships 907. Which to ship? | Go with ICU | The data has the 907 locales of ICU. |
| One list of locales for the whole data set, shared by its tables? | Yes | Table format 3: the locales are one symbol, and a table has no locale records of its own. |

## The result

**Both work, and nothing else changed for an app.** The API, the manifest and the 2 commands are the same as in experiment 07.

| Check | Result |
|---|---|
| The date names against ICU4C, full data, all 907 locales | 2,685,423 of 2,685,627 the same (the same 204 as before) |
| The region names against ICU4C | 144,255 names, 0 different |
| 9 cuts against the full data, 2 of them with other locales for each kind | 0 wrong names |
| The demo app, the stale code, the calendar at run time, the plugin | as in experiment 07 |
| A table of one data set with the list of another | the app stops at the first lookup and says so |

## The locales of ICU

The list is the file `data/icu-locales.txt`: the files of `data/locales` in the ICU source that are also locales of CLDR. `tools/icu_locales.py` writes it. ICU has 55 more files, the alias locales (`iw`, `zh_TW`); they are still not in the data.

**The list cannot be made from CLDR alone.** I tried the coverage file of CLDR (`common/properties/coverageLevels.txt`): every locale at the level "basic" or above, with its regions. That gives 732 locales, not 907. ICU ships 199 locales that the file does not list (`agq`, `bm`, `gsw`, ...), and leaves out 24 that it lists (`ady`, `cop`, `kek`, ...). So the list of ICU is an input of the data build, taken from a release of ICU.

## One list of locales

In experiment 07 each table had a record for each of its locales: the identifier, the parent, a flag, and where its entries are. Two tables of one app repeated the same identifiers and parents.

Now a data set has 3 parts:

```
icu4s_locales_v1         the list: each locale and its parent        (once)
icu4s_names_regions_v1   a table: for each locale with region names, where its entries are
icu4s_dates_names_v1     a table: the same for the date names
```

| Was in each table | Is now |
|---|---|
| The identifier and the parent of each locale | in the list, once |
| The helper records (experiment 06) | in the list, once |
| "A cut removed a part of the data of this locale" | one bit for each locale of the list, in each table, because it differs by kind |
| A record for a locale with no entries in this table | nothing |

A value of a kind in the C header now refers to 2 symbols, its table and the list. The app code does not change:

```swift
ICUDateNames.table.names(for: .gregorian, in: .de)
```

**The stamp.** A table is no longer complete on its own: it needs the list that it was cut with. The list has a stamp (a CRC-32 of its content) and each table carries the stamp of its list. The reader compares them at the first lookup. With a table of another data set, the app stops: `the data table dates/names and the list of locales are of 2 different data sets`. The tool always writes the list and the tables together, so this only happens when someone copies a file by hand.

**Kinds with different locales.** The manifest can give a kind its own locales. The list then has the locales of all kinds, and the bits of each table say what is complete for that kind. The check has 2 such cuts (region names for `de fr es-AR`, date names for `ja pt-PT`), with 0 wrong names.

## What it saves

The same data and the same cuts, in the layout of experiment 07 and in this one:

| Data | Experiment 07 | This experiment | Change |
|---|---|---|---|
| Full: 907 locales, both kinds | 1,585,114 bytes | 1,556,563 bytes | −28,551 |
| 5 locales, Gregorian | 35,194 bytes | 33,313 bytes | −1,881 |
| Only `de`, Gregorian | 7,598 bytes | 7,464 bytes | −134 |
| Root only | 844 bytes | 858 bytes | +14 |

With 2 kinds the saving is small. What matters is the cost of the next kind:

| For the locales, one more kind costs | Experiment 07 | This experiment |
|---|---|---|
| In the full data | about 21,000 bytes | about 2,000 bytes (the indexes of its locales with data) |
| In the cut to 5 locales | about 1,300 bytes | about 60 bytes |

In the cut to 5 locales the list is 596 bytes: 57 locales, 49 of them helper records.

The other saving is the choice of locales: the 2 full tables were 1,667,913 bytes with the 1,148 locales of CLDR, and the full data set is now 1,556,563 bytes.

## What changed in the code

| File | Change |
|---|---|
| `tools/tables.py` | format 3: `LocaleList`, `Table` with no parents, `DataSet` with the cut for all kinds at once |
| `tools/make_pack.py` | reads the list of locales to ship |
| `tools/icu_data.py` | writes `locale_list.c`; one cut for the whole manifest; the report has the list and the total |
| `ICU4SKit/Sources/ICU4S/Table.swift` | `LocaleList` (reader of the list), `TableReader` for format 3, the check of the stamp |
| `DisplayNames.swift`, `DateNames.swift` | a few lines each: they give the list to the reader |

## Limits

1. **The list is one symbol for the whole app.** 2 libraries that each bring data would need 2 lists, or one data set for both. This is the same question as the shared library for several apps, and it is not tried.
2. **A locale index is 16 bits.** A data set can have 65,535 locales. CLDR has 1,148.
3. **The helper records are not cheaper, only paid once.** A cut to `th en-GB es-419` has 151 of them, because every English locale of the world gets a record.
4. **The data of ICU's alias locales is still missing,** and the limits of experiment 07 still hold (names only, SwiftPM on macOS, the tool is Python).

## Files

| Path | Content |
|---|---|
| `tools/tables.py` | format 3: the list, the tables, the data set and its cut |
| `tools/icu_locales.py`, `data/icu-locales.txt` | the locales that ICU ships |
| `tools/make_pack.py` | CLDR XML to the full pack |
| `tools/icu_data.py` | the tool: `update`, `check`, `emit`, `header` |
| `tools/measure.py` | the sizes against the layout of experiment 07 |
| `tools/check_cut.py` | the check of cuts against the full data |
| `tools/compare.py`, `oracle/icu_dates.cpp` | the comparison with ICU4C |
| `ICU4SKit/`, `DemoApp/`, `Verify/` | the library, the app, the apps for the comparison |
| `run.sh`, `out/results.txt` | repeats everything, and the full output |
