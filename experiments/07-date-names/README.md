# Experiment 07: a second kind, with a key (date names for each calendar)

**Date:** 2026-11-16. **Machine:** Mac Studio (M5 Max), macOS 27.2, Apple Swift 6.4.2, SwiftPM. **Repeat it:** `./run.sh` (about 1 minute). The full output is in `out/results.txt`.

## The question

Region names have 2 dimensions: the kind and the locale. The design has a third one, the key: "only the Gregorian calendar, only for German". The manifest format has a place for it, and no code used it. Does the cut work on kind × key × locale, from the code of the app to the bytes that ship? And what do 2 kinds share, once there are 2?

## The answer

**Yes.** An app that names `.gregorian` and `.de` gets German Gregorian date names and nothing else.

| Part | Result |
|---|---|
| A table of date names for all 19 calendars and 1,148 locales of CLDR 49 | 464,767 bytes (experiment 04 estimated 434 KB) |
| The same table, cut to the Gregorian calendar and German | 1,876 bytes |
| The same table, cut to the Gregorian calendar and the 5 locales of the demo app | 7,564 bytes |
| The names against ICU4C, full data | 2,685,423 of 2,685,627 are the same. The 204 others are in 7 locales, and each is explained below. |
| Cuts against the full table | 7 cuts on calendars and locales, 0 wrong names |
| A calendar in the code that the data does not have | the build stops at the link and names `_icu4s_calendar_japanese`. `check` says `+ calendar japanese`. `update` fixes it. |
| An app that takes a calendar at run time, with no list | `update` stops and says what to add |
| One layout and one reader for both kinds | works. The region names give the same 144,255 names as ICU4C through the new reader. |
| The manifest format | used as specified, with no change |

## What the app writes

```swift
let names = ICUDateNames.table.names(for: .gregorian, in: .de)
names.months()                  // Januar, Februar, März, ...
names.weekdays(.short)          // So., Mo., Di., ...
names.eras()                    // (0, "v. Chr."), (1, "n. Chr.")
```

The value `.gregorian` works as `.de` does: it is declared in the C header of the library as an inline function, and it refers to a symbol, `icu4s_calendar_gregorian`. So the object files of the app name 3 symbols: the table, the locale, the calendar. The tool reads them and writes this manifest:

```json
"dates/names": { "keys": { "calendar": ["gregorian"] }, "sources": ["code"] }
```

There are 4 functions: the calendar and the locale can each be a value in the code, or an identifier at run time. For an identifier at run time, the tool needs a list in `icu-data.json`, for locales as in experiment 06, and now also for calendars: `{"keys": {"calendar": ["gregorian", "japanese"]}}`, or `"*"` for all.

## What 2 kinds share

| Shared by both kinds | Added by a kind |
|---|---|
| The header of a table, the locale records, the sorted keys, the text references, the text pool | The meaning of a key, and its size: 16 bits for a region, 32 bits for calendar + set + item |
| The reader in Swift (`Table.swift`) | A section of its own: date names keep there which calendars the table has, and the fallbacks of root |
| Where a lookup starts for a locale identifier, and "is the data complete" | The lookup rule after the locales: date names follow the fallbacks |
| The cut on locales, with the helper records | The cut on keys |
| The anchors of locales, the manifest, `update` and `check` | An anchor for each key value |

The table format is in the first comment of `tools/tables.py`. This is format 2. Experiment 03 wrote format 1, for one kind.

**The fallbacks.** CLDR does not store every set of names. Root says "the months of the Buddhist calendar are the months of the Gregorian calendar", and "the stand-alone names are the names in a date". Root has 509 such rules for the 19 calendars. The table keeps them as a list, and a lookup works as CLDR specifies: the locale, then its parents, and when none has the name, the same again for the other set, from the first locale.

**The cut on calendars follows the fallbacks.** An app that asks for the Japanese calendar also gets the Gregorian months, days and quarters, because the Japanese calendar uses them. It does not get the Gregorian eras.

## Against ICU4C

The Swift component with the full data, against ICU4C 80 with its full data, for 18 calendars (ICU4C has no calendar `generic`), 26 sets of names and 907 locales.

**ICU ships 907 of the 1,148 locales of CLDR.** For the 241 others ICU4C gives the names of the default locale of the computer, so they cannot be compared. The table has all 1,148. The 241 hold 1,610 names: the table is 431,998 bytes without them.

| Result | Names |
|---|---|
| The same | 2,685,423 |
| Different | 204 |
| Only ICU4C gives a name | 10,830 |
| Only the table gives a name | 2,721 |

**The 204 different names** come from 2 places where ICU does not follow the lookup rule of CLDR item by item. I traced each group to the data files.

| Locales | Names | What happens |
|---|---|---|
| `es-PY`, `es-VE` | 110 | Stand-alone short months. CLDR says "inherited" at each level, and root says "the same as the names in a date", which for `es-PY` are `ene.`, `feb.`. The data file of ICU for `es-419` holds a full list without dots, so ICU4C gives `ene`. The table gives `ene.`. |
| `ckb-IR` | 36 | Persian months. CLDR has one confirmed name in `ckb-IR`. The names of `ckb` are not confirmed, and ICU leaves them out of `ckb`. But the file of ICU for `ckb-IR` holds a full list of 12, with those names in it. The table gives the one confirmed name, and root names for the rest. |
| `cs`, `cs-CZ` | 48 | Short months of the Dangi calendar. Czech has only the long Dangi names. Root says "Dangi months are Chinese months", and Czech has no Chinese months, so the rule of CLDR ends at root: `M01`. ICU4C gives the long Dangi name, `První měsíc`. |
| `id`, `id-ID` | 10 | Sunday, stand-alone, in the Islamic calendars. Indonesian has `Ahad` only for the name in a date. Root says "Islamic days are Gregorian days", so the rule of CLDR gives the Gregorian `Minggu`. ICU4C gives `Ahad`. |

In the first 2 rows the cause is the data of ICU: a list in a resource file is always whole, so one name of a child locale brings along names that were resolved for another locale. In the last 2 rows the cause is the reader of ICU4C: it first collects what a calendar has in the locale, and applies "the same as another set" after that. For Czech and Indonesian, the answer of ICU4C looks like the better one to me. **This is a decision:** follow the rule of CLDR (as the table does now), or follow ICU4C in these cases.

**Names that only one side gives** are eras, and they come from the code of the calendars, not from the data. ICU4C adds the 2 Gregorian eras to the Japanese calendar and one to the Chinese and Dangi calendars; CLDR 49 has only the eras 232 to 236 (Meiji to Reiwa) for the Japanese calendar. The table gives 2 eras for `ethiopic-amete-alem`, because root says that it is the same as `ethiopic`; ICU4C gives one.

## Sizes

| Table of date names | Bytes |
|---|---|
| Full: 19 calendars, 1,148 locales | 464,767 |
| All locales, only Gregorian | 328,120 |
| All calendars, 5 locales | 23,010 |
| Gregorian, 5 locales (`de en ja sv es-MX`) | 7,564 |
| Gregorian and Japanese, 5 locales | 7,877 |
| Gregorian, only `de` | 1,876 |

The demo app with both kinds, cut to its manifest, is 143,656 bytes. The 2 full tables are 1,667,913 bytes.

## 2 costs that this experiment measured

**The helper records.** The cut of experiment 06 keeps a record for a locale that it removed, when a lookup of that locale would still be complete. The first cut of the date names had 184 such records in every cut, 4,331 bytes, more than the German data itself (1,807 bytes). The reason: root has date names, so each locale of CLDR with no date names of its own was "complete with the data of root". The rule is now: no record for a locale that has nothing but the data of root. Its lookup says "not complete, the data is from root", which is what a developer needs to know. After the change the records cost 69 bytes for German and 1,200 bytes for the 5 locales.

They still repeat in each table: the 5 locales cost about 1,200 bytes in the region names and again in the date names. If each of 18 kinds costs the same, that is about 20 KB. One list of locales for the whole data set, shared by its tables, would pay it once. That is a question for the shared data layer.

**Pairs.** The manifest lists calendars and locales, not pairs, so every calendar goes to every locale.

| The app needs | Exact pairs | What the manifest ships |
|---|---|---|
| Gregorian for `de`, Japanese only for `ja` | 2,747 bytes | 2,806 bytes |
| Gregorian for 5 locales, Hebrew only for `he` | 7,920 bytes | 10,073 bytes |
| Gregorian for 5 locales, Islamic only for `ar` | 8,162 bytes | 10,567 bytes |

The cost is about 2 KB for a calendar with its own month names in 5 more locales. It is small for calendars that share the Gregorian names.

## What I learned about the tools

1. **The name of a Swift function in an object file can be shortened.** The function `names(forCalendarIdentifier:inLocaleIdentifier:)` is stored as `...forCalendarIdentifier08inLocaleG0...`: the second "Identifier" is a reference to the first. The tool of experiment 06 searched the raw name and would have missed it. The tool now reads the names through `swift demangle`.
2. **A calendar in the code belongs to no kind.** `.gregorian` is one symbol, whatever function uses it. The tool gives the calendar to every kind of the app that has calendars. Today that is one kind. With date patterns it will be 2, and a calendar that the app uses only for names will also ship its patterns.
3. **The configuration can ask for a key value, and the manifest cannot say so.** The manifest records who asked for a kind and for a locale. It has no such record for a key value.

## Limits

1. **Names only.** No date formatting, no patterns. The component reads names and does nothing else.
2. **Not every name of a calendar.** The table has months, days, quarters, eras, and am/pm. It does not have the other day periods (noon, morning), the cyclic names and the leap month patterns of the Chinese calendar.
3. **Not compared with ICU4C:** the calendar `generic`, the stand-alone am/pm, and the 241 locales that ICU does not ship.
4. **A lookup of a list is one search for each name.** 12 searches for the months. A real component would read a list in one step.
5. **The alias locales of ICU are still missing** (`zh-TW`, `iw`, 53 in all), as in experiment 03.
6. **The ICU4C side of experiment 05 has no calendars.** The same manifest could filter the calendars of the ICU4C data; this is not done.
7. **Only SwiftPM on macOS,** and the tool is Python, as in experiment 06.

## Files

| Path | Content |
|---|---|
| `tools/tables.py` | table format 2: the layout, the keys of both kinds, the cut on calendars and on locales |
| `tools/make_pack.py` | CLDR XML to the full pack |
| `tools/icu_data.py` | the tool: `update`, `check`, `emit`, `header` |
| `tools/compare.py`, `oracle/icu_dates.cpp` | the comparison with ICU4C |
| `tools/check_cut.py` | the check of cuts against the full tables |
| `tools/measure.py` | the sizes and the 2 costs |
| `ICU4SKit/` | the library: `Table.swift` (shared), `DisplayNames.swift`, `DateNames.swift` |
| `DemoApp/` | the app |
| `Verify/` | the apps for the comparison, with the full data |
| `run.sh`, `out/results.txt` | repeats everything, and the full output |
