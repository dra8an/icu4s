# The tests of ICU4C, and what covers them here

You asked that the tests cover all tests of ICU4C. This file is the exact state. It is not done: the test suites of ICU4C for date formatting alone are about 50,000 lines of C and C++.

**The states.** *Ported*: the cases of the file are tests here, with the expected values of ICU4C. *Covered in another way*: no case is ported, but a comparison with ICU4C itself checks the same thing for every locale. *Open*: not covered. *Not applicable*: tests an API of ICU4C that icu4s does not have (parsing, cloning, setters).

## What is checked now, and how

These are comparisons with ICU4C 80 itself (`Scripts/verify-icu4c.sh`), not ported cases. They check more values than the cases of ICU4C do, but only the functions that icu4s has.

| Area | Compared with ICU4C | Result |
|---|---|---|
| Region names | 159,890 names, the identifiers that ICU has region names for | 0 different |
| Date names | 449,280 sets of names, 960 identifiers, 18 calendars | 204 names different, known |
| Date and time styles, Gregorian | 215,040 dates, 960 identifiers | 32 different, known |
| Date styles, 18 more calendars | 115,200 dates for each calendar | 0 to 150 different for each, known |
| The calendars by the moon, day by day | islamic, islamic-rgsa: 63,961 days each; chinese, dangi: 96,832 days each | 0 different |
| Week fields | 207,360 dates for each of 5 calendars | 0 different |
| Time zone offsets | 639 identifiers, each hour from 1880 to 2045 | 0 different |
| Time zones in a pattern | 255,360 lines of 20 forms, 960 identifiers, 38 zones | 266 different, known |
| Generic names of zones | 1,840,320 lines, all 639 zones, 960 identifiers | 1,742 different, known |
| The best pattern for a skeleton | 84,480 patterns for each of 3 calendars | Gregorian 1 different; Japanese and Hebrew about 700 each, known |

An identifier is a locale that ICU ships (907) or one of ICU's alias locales (53).

The known differences are in `known-differences.md`.

## Date formatting: the test files of ICU4C

`icu4c/source/test/intltest`:

| File | Lines | What it tests | State |
|---|---|---|---|
| `dtfmttst.cpp` | 6,187 | the date format: patterns, fields, styles, calendars, parsing | **ported in part**: 36 of its 100 tests, the half of each that formats (`Tests/ICU4STests/ICU4CDateFormatTests.swift`, and `testNonGregoFmtParse` in `ICU4CDataDrivenFormatTests.swift`). Scripts take the cases from the C++ file: the data tables (`TestGeneral`, `TestStandAloneMonths`, `TestStandAloneDays`, `TestShortDays`, `TestNarrowNames`, `TestEras`, `TestQuarters`, `TestGenericTime`, `TestGenericTimeZoneOrder`: 251 cases), the lists of checks (`TestAmPmMidnightNoon`, `TestFlexibleDayPeriod`, `TestDayPeriodWithLocales`, `TestMinuteSecondFieldsInOddPlaces`: 104 cases), `TestTimeZoneDisplayName` (669 cases), and `TestNonGregoFmtParse` (16 cases; ICU4C turns the fields of each date into a point in time). By hand: `TestPatterns`, `TestQuotePattern161`, `TestDateFormatZone146`, `TestLocaleDateFormat`, `TestFormattingLocaleTimeSeparator` (1 of 2 cases; the other has the keyword `numbers`), `Test6726`, `TestISOEra`, `TestCreateInstanceForSkeleton`, `TestCreateInstanceForSkeletonDefault`, `TestCreateInstanceForSkeletonWithCalendar`, `TestDFSCreateForLocaleNonGregorianLocale` and `TestDFSCreateForLocaleWithCalendarInLocale` (with the calendar named), `TestChangeCalendar`, `TestBogusLocale`, `TestLongLocale`, `TestPatternFromSkeleton`, `TestMonthPatterns`, `TestFormatsWithNumberSystems`, `TestHourCycle` (6 of 16 cases; the others have the keywords `rg` and `hc`), `TestAmPmLengths23114` (without the setters), `TestDayPeriodFallback`. **Open**: `TestDayNames` (the day of the month as "1st": it needs the ordinal plural rules, which come with number formatting), `TestContext` (capitalization), `TestRelative`, `TestRelativeClone`, `TestRelativeError`, `TestRelativeOther` (relative dates), `TestFormalChineseDate` (spelled-out numbers), `TestTimeZoneInLocale` and `TestHCInLocale` (keywords of a locale), `TestNumberFormatOverride`, `TestChineseCalendar23043` (an error for a date that is out of range), `TestWallyWedel`, `TestDateFormatCalendar`. **Not applicable** (parsing, setters, clones, field positions): the other 45 tests. |
| `dtfmrgts.cpp` | 1,804 | regression cases of the date format | open |
| `dtfmapts.cpp` | 391 | the API of the date format (setters, clone, equality) | not applicable |
| `dtfmtrtts.cpp` | 619 | format, parse, and format again | not applicable: no parsing |
| `sdtfmtts.cpp` | 282 | the API of the simple date format | not applicable |
| `dadrfmt.cpp` with `testdata/format.txt` | 366 | data-driven date format cases | **ported**: `Tests/ICU4STests/ICU4CDataDrivenFormatTests.swift` runs the cases of `format.txt` that format a date (`TestDateFormatBasic`, `TestYearLengths`, `TestConsistentPivot`, `TestHebrew`: 34 cases, and 1 of `TestFormatRelative`). ICU4C turns the date of a case into a point in time; the expected text is the one of the file. Left out: 18 cases of `TestFormatRelative` (relative dates), and `TestMoreDateParse` and the parse direction of each test (no parsing). |
| `dtptngts.cpp` | 1,927 | the best pattern for a skeleton | **ported in part**: `Tests/ICU4STests/ICU4CPatternGeneratorTests.swift` has `testOptions`, `testAllFieldPatterns`, `testC`, `testSkeletonsWithDayPeriods`, `testBestPattern`, `testISO8601`, `testAlphabeticSubstitution23114`, `testTwoDigitYear`, with the cases and values of ICU4C. Left out of them: the cases of the Chinese calendar (the calendar is open), and `en-BN` and `und-IN` of `testC` (see below). Open: `testAPI` (it formats with generic zone names and needs `addPattern`, `getSkeleton`, `replaceFieldTypes` as public API), `testStaticGetSkeleton`, `testGetFieldDisplayNames`, `testJjMapping`, `test20640_HourCyclArsEnNH`, `testFallbackWithDefaultRootLocale`, `testGetDefaultHourCycle_OnEmptyInstance`, `test_jConsistencyOddLocales`, `testDateTimePatterns`, `testRegionOverride`: they need the hour cycle of a region that is not a locale of the data, the keywords `hours` and `rg` of a locale, or setters. Beside the port: the best pattern for 88 skeletons in all 907 locales is compared with ICU4C (`Scripts/verify-icu4c.sh`). |
| `dtifmtts.cpp` | 2,480 | date intervals | open: no date intervals yet |
| `reldatefmttest.cpp` | 1,706 | relative dates ("in 3 days") | open: no relative dates yet |
| the rules of the day periods | | (ICU4C 80 has no separate test file) | covered by `TestFlexibleDayPeriod` and `TestDayPeriodWithLocales` of `dtfmttst.cpp`, which are ported |
| `erarulestest.cpp` | 174 | the eras of the Japanese calendar | **ported in part**: `testJapanese`, through the fields of the Japanese calendar (the library has no object for era rules). `testAPIs` is not applicable. |
| `tzfmttst.cpp` | 1,469 | time zones in a format | open. Covered in another way: 20 forms (z, Z, O, X, x, V, v) for 38 zones at 7 points in time, and the generic names (VVVV, v, vvvv) for all 639 zones at 3 points in time, in all 907 locales, compared with ICU4C. The file itself tests parsing for the most part (round trips), which the library does not have. |
| `tztest.cpp` | 2,731 | time zones: offsets, identifiers, the API | open. The offsets are covered in another way. |
| `tzregts.cpp` | 1,286 | regression cases of time zones | open |
| `tzrulets.cpp` | 2,710 | the rules of time zones as objects | not applicable: icu4s has no such API |
| `tzoffloc.cpp` | 331 | the offset from a local time | open: icu4s has only the offset from a point in time |
| `tzbdtest.cpp` | 517 | the boundaries of time zone transitions | covered in another way (each hour of 165 years) |
| `caltest.cpp` | 6,248 | calendars: fields, arithmetic, limits | open. The fields of 14 calendars are covered through formatting. Arithmetic is not applicable yet. |
| `calregts.cpp` | 4,130 | regression cases of calendars | open |
| `callimts.cpp` | 500 | the limits of calendars | open |
| `calcasts.cpp` | 503 | cases of single calendars | open |
| `caltztst.cpp` | 246 | helpers | not applicable |
| `incaltst.cpp` | 1,702 | the international calendars | open |
| `dadrcal.cpp` with `testdata/calendar.txt` | 482 | data-driven calendar cases | open |

`icu4c/source/test/cintltst` (the C API): `cdattst.c` (2,286 lines), `cdtdptst.c` (392), `cdtrgtst.c` (671), `ccaltst.c` (2,960), `cdateintervalformattest.c` (563), `crelativedateformattest.c` (683): all open.

## The other components

Number formatting, units, display names and converters are not started. Their test files come here when the work on each starts.
