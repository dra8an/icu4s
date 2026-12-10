# The tests of ICU4C, and what covers them here

You asked that the tests cover all tests of ICU4C. This file is the exact state. It is not done: the test suites of ICU4C for date formatting alone are about 50,000 lines of C and C++.

**The states.** *Ported*: the cases of the file are tests here, with the expected values of ICU4C. *Covered in another way*: no case is ported, but a comparison with ICU4C itself checks the same thing for every locale. *Open*: not covered. *Not applicable*: tests an API of ICU4C that icu4s does not have (parsing, cloning, setters).

## The audit, test by test (2026-11-19)

The tables below are by file. `Verification/icu4c-test-audit.tsv` has one line for each test function that ICU4C registers in these files (intltest and cintltst, not counting code that ICU4C's build leaves out): 2,725 tests in 154 files (2,102 of intltest, 623 of cintltst; the counts below are of the audit of 2026-12-07, overnight T27; on 2026-11-19 it had 1,646). Where the audit and a row below differ, the audit is right; in particular, many rows below say "not applicable" for tests that wait for a decision of the user (calendar arithmetic, parsing, a locale type, spelled-out numbers).

| Status | Tests | What it means |
|---|---:|---|
| ported | 923 | a Swift test has the name of the ICU4C test, in a file that names the ICU4C file |
| cases | 82 | a script took the cases of the test out of the C or C++ file, and a Swift test runs them |
| covered | 41 | a Swift test that names the ICU4C test runs it under another name |
| known difference | 1 | ported; ICU4C and icu4s differ (`known-differences.md`) |
| missing | 149 | it could be ported now, and is not: almost all tests of parsing, which waited for it until overnight T20–T22 (decision 219) built it: `dtfmttst.cpp` 32, `numfmtst.cpp` 30, `dtfmrgts.cpp` 21, `numrgts.cpp` 17, `cnumtst.c` 17, `cdtrgtst.c` 7, `numbertest_parse.cpp` 6, 19 in 8 other files. Parsing is compared with ICU4C itself (448,101 number texts, the date round trips); these are ICU4C's own cases (0 on 2026-11-19 after step T2) |
| waiting | 26 | it needs a decision of the user: DecimalFormat's getters and setters (13, decision 43), the pattern generator's public API (7, decision 84), ScientificNumberFormatter (6, decision 97). Before T19–T24 423: the locale type, parsing and spelled-out numbers have been decided and built since |
| not built | 455 | a feature that icu4s does not have: regular expressions (41, decision 143), time zone rule objects and zones with rules of their own (37), field positions (23), parsing of spelled-out numbers (21), symbols that the code sets (18), writing a pattern back (16), the identifier API of time zones (15), MessageFormat 2 (14), ICU4C's lists of ISO codes and a locale's 3-letter codes (13), IDNA2003 (11), SimpleNumberFormatter (9), and smaller ones |
| not applicable | 1,048 | by design (704): ICU4C's string, UTF and utility API (314, decision 140: Swift's String and Character), ICU4C's mutable Calendar object (set, add, roll, limits, lenient fields: 188, decision 102; PlainDate's arithmetic is tested with ICU4X's tests, see the ICU4X section at the end), resource bundles, data loading and services (85, decision 140), ICU's forms of an identifier (54, decision 214), Locale as a value with no setters, builder object or matcher (44, decision 215), and 19 others; the C++ object API (74: clone, equality, move), C-only behaviour (34: buffers, error codes, defaults of the process), internal classes of ICU4C (DecimalQuantity, the formatter's, PluralMap: 31), the lists of MeasureUnit factory functions of each ICU release (19), empty tests (11), and smaller ones |

How it is made: `python3 -I -B Verification/icu4c_test_audit.py <icu4c/source> > Verification/icu4c-test-audit.tsv`. The script finds the tests and matches them to Swift tests and case files; the tests it cannot match are classified by hand in `Verification/icu4c_test_audit_rules.py`, which writes `Verification/icu4c-test-audit-manual.tsv` (each line with its reason). Since the components of the runs of 2026-11-20 and 2026-11-21 (collation, normalization, break iteration, transliteration, ...) the audit has their test files too, and those of regular expressions, which are not ported (decision 143).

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
| Date intervals | 549,120 intervals (52 skeletons, 11 pairs of points in time, 960 identifiers), Gregorian; 211,200 for each of the Japanese, Hebrew and Chinese calendars | Gregorian 430 different, known; the others differ only in skeletons with a time, where the best pattern does, known |

An identifier is a locale that ICU ships (907) or one of ICU's alias locales (53).

The known differences are in `known-differences.md`.

## Date formatting: the test files of ICU4C

`icu4c/source/test/intltest`:

| File | Lines | What it tests | State |
|---|---|---|---|
| `dtfmttst.cpp` | 6,187 | the date format: patterns, fields, styles, calendars, parsing | **ported in part**: 43 of its 100 tests, the half of each that formats (`Tests/LibraryTests/DateFormatTests.swift`, and `testNonGregoFmtParse` in `DataDrivenFormatTests.swift`). Scripts take the cases from the C++ file: the data tables (`TestGeneral`, `TestStandAloneMonths`, `TestStandAloneDays`, `TestShortDays`, `TestNarrowNames`, `TestEras`, `TestQuarters`, `TestGenericTime`, `TestGenericTimeZoneOrder`: 251 cases), the lists of checks (`TestAmPmMidnightNoon`, `TestFlexibleDayPeriod`, `TestDayPeriodWithLocales`, `TestMinuteSecondFieldsInOddPlaces`: 104 cases), `TestTimeZoneDisplayName` (669 cases), and `TestNonGregoFmtParse` (16 cases; ICU4C turns the fields of each date into a point in time). By hand: `TestPatterns`, `TestQuotePattern161`, `TestDateFormatZone146`, `TestLocaleDateFormat`, `TestFormattingLocaleTimeSeparator` (with the keyword nu), `Test6726`, `TestISOEra`, `TestCreateInstanceForSkeleton`, `TestCreateInstanceForSkeletonDefault`, `TestCreateInstanceForSkeletonWithCalendar`, `TestHCInLocale`, `TestContext`, `TestDFSCreateForLocaleNonGregorianLocale` and `TestDFSCreateForLocaleWithCalendarInLocale` (with the calendar named), `TestChangeCalendar`, `TestBogusLocale`, `TestLongLocale`, `TestPatternFromSkeleton`, `TestMonthPatterns`, `TestFormatsWithNumberSystems`, `TestHourCycle` (all 16, with the keywords rg and hc), `TestAmPmLengths23114` (without the setters), `TestDayPeriodFallback`. `TestDayNames` (the day of the month as "1st"), `TestRelative` and `TestRelativeClone` (`RelativeDateFormatTests`), `TestWallyWedel` (`ZoneOffsetNameTests`). `TestFormalChineseDate` passes (`FormalChineseDateTests`: a numbering system per field with the parameter `numbering`, decision 92). **Known difference**: `TestChineseCalendar23043` (ICU4C's error beyond the Chinese year 70024; `known-differences.md`). **Not applicable** (parsing, setters, clones, field positions): the other 55 tests; among them `TestRelativeError` (a relative time style: the library has none), `TestRelativeOther` (empty), `TestTimeZoneInLocale` (the keyword tz: the zone is an argument here, decision 71), `TestNumberFormatOverride` (a setter of number formats per field), `TestDateFormatCalendar` (parsing). |
| `dtfmrgts.cpp` | 1,804 | regression cases of the date format | **ported**, the tests that format (`DateFormatRegressionTests`, 11): Test4052408 (the text; not the field positions), Test4101483, Test4103340, Test4151631, Test5554, Test714, Test9237, Test12902_yWithGregoCalInThaiLoc, TestT13380, Test1684 (the format half), Test4065240. All pass. Not applicable (they parse): Test4029195, Test4056591, Test4059917, Test4060212, Test4061287, Test4071441, Test4073003, Test4089106, Test4100302, Test4103341, Test4104136, Test4104522, Test4106807, Test4108407, Test4134203, Test4151706, Test4162071, Test4182066, Test4210209, TestParsing, TestT10334, TestT10619, TestT10855, TestT10906. Not applicable: TestT10858 (a TimeZoneFormat object with its own GMT pattern). |
| `dtfmapts.cpp` | 391 | the API of the date format (setters, clone, equality) | not applicable |
| `dtfmtrtts.cpp` | 619 | format, parse, and format again | not applicable: no parsing |
| `sdtfmtts.cpp` | 282 | the API of the simple date format | not applicable |
| `dadrfmt.cpp` with `testdata/format.txt` | 366 | data-driven date format cases | **ported**: `Tests/PortedTests/DataDrivenFormatTests.swift` runs the cases of `format.txt` that format a date (`TestDateFormatBasic`, `TestYearLengths`, `TestConsistentPivot`, `TestHebrew`: 34 cases, and all 19 of `TestFormatRelative`: the relative styles, with dates from the current time). ICU4C turns the date of a case into a point in time (a date from the current time is computed by the test); the expected text is the one of the file. Left out: `TestMoreDateParse` and the parse direction of each test (no parsing). |
| `dtptngts.cpp` | 1,927 | the best pattern for a skeleton | **ported in part**: `Tests/PortedTests/PatternGeneratorTests.swift` has `testOptions`, `testAllFieldPatterns`, `testC`, `testSkeletonsWithDayPeriods`, `testBestPattern`, `testISO8601`, `testAlphabeticSubstitution23114`, `testTwoDigitYear`, with the cases and values of ICU4C. Left out of them: the cases of the Chinese calendar (the calendar is open), and `en-BN` and `und-IN` of `testC` (see below). `testJjMapping`, `test20640_HourCyclArsEnNH`, `test_jConsistencyOddLocales`, `testRegionOverride` pass (`PatternGeneratorRegionTests`). Open, for the user (decision 84): `testAPI` (it needs `addPattern`, `getSkeleton`, `replaceFieldTypes` as public API), `testStaticGetSkeleton`, `testGetFieldDisplayNames` (the display names of fields: "year", "month"), `testDateTimePatterns` (setters): the public API of the generator. Not applicable: `testFallbackWithDefaultRootLocale` (the default locale of the process), `testGetDefaultHourCycle_OnEmptyInstance` (an empty generator object). Beside the port: the best pattern for 88 skeletons in all 907 locales is compared with ICU4C (`Scripts/verify-icu4c.sh`). |
| `dtifmtts.cpp` | 2,480 | date intervals | **ported** (`DateIntervalTests`): the tables of testFormat (305 cases), testHourMetacharacters (70) and testFormatMillisecond (47), taken out by `Verification/dtifmtts_cases.py` (the dates turned into points in time by ICU4C as the test does, `oracle/icu_parse_dates.cpp`); by hand: testYearFormats, testStress, testTicket11583_2, testTicket11985, testTicket11669 (in several tasks), testContext, testCreateInstanceForAllLocales and testTicket20710_IntervalIdentity (with the share of locales of ICU4C's quick mode, and every eighth locale), testTicket20707, testTicket21222GregorianEraDiff, testTicket21222ROCEraDiff, testTicket21222JapaneseEraDiff (the texts), testTicket21939. All pass. Not applicable: testAPI, testTicket12065 (objects: clones, equality, getters), testFormatUserDII and testSetIntervalPatternNoSideEffect (interval patterns that the code sets: no such API), testFormattedDateInterval and testTicket20710_FieldIdentity (field positions). |
| `reldatefmttest.cpp` | 1,706 | relative dates ("in 3 days") | **ported** (`RelativeDateTests`): the tables of TestEnglish, TestEnglishCaps, TestEnglishShort, TestEnglishNarrow, TestSerbian, TestSerbianFallback, TestEnglishNoQuantity (and Caps, Short, Narrow), TestSpanishNoQuantity, TestAfrikaans, TestCustomNumberFormat, TestFormatNumeric, TestFormat (698 cases, taken out by `Verification/reldatefmttest_cases.py`); TestFormatWithQuantityIllegalArgument, TestFormatWithoutQuantityIllegalArgument, TestSidewaysDataLoading, TestCombineDateAndTime, TestLocales. All pass. Compared with ICU4C for all identifiers too (`Scripts/verify-icu4c.sh dates`). Not applicable: TestGetters, TestBadDisplayContext (the C API's objects and errors), TestFields (field positions), TestRBNF (a rule-based number format: no spell-out here). |
| the rules of the day periods | | (ICU4C 80 has no separate test file) | covered by `TestFlexibleDayPeriod` and `TestDayPeriodWithLocales` of `dtfmttst.cpp`, which are ported |
| `erarulestest.cpp` | 174 | the eras of the Japanese calendar | **ported in part**: `testJapanese`, through the fields of the Japanese calendar (the library has no object for era rules). `testAPIs` is not applicable. |
| `tzfmttst.cpp` | 1,469 | time zones in a format | **ported**, the parts that format (`TimeZoneFormatTests`, 5 tests): TestISOFormat (11 offsets × 11 patterns; it found that ICU4C writes no offset of 24 hours or more, now the same), TestFormat (its 9 cases, TimeZoneFormat styles as pattern letters), TestFormatCustomZone, Test22615NonASCIIID, TestBogusLocale. All pass. Covered in another way: 20 forms (z, Z, O, X, x, V, v) for 38 zones at 7 points in time, and the generic names for all 639 zones, in all 960 identifiers, compared with ICU4C. Not applicable: TestTimeZoneRoundTrip, TestTimeRoundTrip, TestParse, TestCentralTime and the parse half of TestISOFormat (parsing); TestFormatTZDBNames, TestFormatTZDBNamesAllZoneCoverage, Test22614GetMetaZoneNamesNotCrash (the TZDB abbreviations and the TimeZoneNames object); TestAdoptDefaultThreadSafe (a default zone of the process). |
| `tztest.cpp` | 2,731 | time zones: offsets, identifiers, the API | **ported**, the tests of offsets (`TimeZoneTests`, 9): TestPRTOffset, TestVariousAPI518, TestShortZoneIDs (45 identifiers: standard offset and daylight time this year; the 26 short identifiers have the offsets of their long ones), TestFractionalDST, TestHistorical, TestInDaylightTimeErrorStatus, TestGetGMT, TestCasablancaNameAndOffset22041, TestRawOffsetAndOffsetConsistency22041. All pass. The offsets of all zones are also covered in another way (each hour of 165 years). Not applicable, as the library has no such API: the zone objects with rules of their own (TestGenericAPI, TestRuleAPI, TestDSTSavings, TestAlternateRules, TestFebruary, TestCustomParse, TestGMTMinus24ICU22526), the lists and maps of identifiers (TestGetAvailableIDs913, TestGetAvailableIDsNew, TestCountries, TestEquivalentIDs, TestCanonicalID, TestCanonicalIDAPI, TestGetRegion, TestGetWindowsID, TestGetIDForWindowsID, TestGetIanaID, TestGetUnknown), and TimeZone::getDisplayName (TestDisplayName, TestAliasedNames, TestDisplayNamesMeta; zone names are covered by the formats z, v, V). |
| `tzregts.cpp` | 1,286 | regression cases of time zones | **ported**, the 4 tests with real zones (`TimeZoneRegressionTests`): Test4073209, Test4084933 (offsets around the changes of 1997), Test4126678, TestJ449. All pass. Not applicable: the 12 that build SimpleTimeZone objects with rules of their own, Test4109314 (a calendar object's fields across changes), Test4151406 (zones by raw offset), and the 4 that are empty in C++. |
| `tzrulets.cpp` | 2,710 | the rules of time zones as objects | not applicable: icu4s has no such API |
| `tzoffloc.cpp` | 331 | the offset from a local time | **ported** for America/Los_Angeles (`TimeZoneOffsetLocalTests`): the offset from a time of the clock in standard time and from a time of the clock (getOffset with local = true), at 10 times around the changes of 2006. All pass. Not applicable: the SimpleTimeZone and RuleBasedTimeZone objects of the test, and getOffsetFromLocal with its options. |
| `tzbdtest.cpp` | 517 | the boundaries of time zone transitions | covered in another way (each hour of 165 years) |
| `caltest.cpp` | 6,248 | calendars: fields, arithmetic, limits | **ported in part**, where it reads fields from a point in time (`CalendarBasicConversionTests`, 5 tests): the 18 TestBasicConversion tests (23 fields of each calendar, taken out by `Verification/caltest_cases.py`), TestEpochStartFields, TestIslamicTabularDates, TestChineseCalendarMonthInSpecialYear (without the cases of 1890, ICU4C's known issue ICU-22230), TestFirstDayOfWeek for locales with no keywords (not dv, und-Thaa, und-Hira: known difference, no likely subtags for a locale outside the data). All pass. The cases of TestFirstDayOfWeek with locale keywords (fw, rg, sd, ca) pass (`CalendarKeywordTests`). Not applicable: setting fields, add, roll, limits, the temporal API, clones and the other tests of Calendar objects (about 120 of its 145 functions). |
| `calregts.cpp` | 4,130 | regression cases of calendars | **ported in part** (`CalendarRegressionTests`): test4095407, test4083167, TestUTCWrongAMPM22023, the tests that read fields. All pass. TestRespectUExtensionFw (`CalendarKeywordTests`) passes. Not applicable: the other 65 functions set fields, add, roll, compare or clone Calendar objects, or change the Gregorian cutover. |
| `callimts.cpp` | 500 | the limits of calendars | **ported in part** (`CalendarLimitTests`): the dates of TestCalendarExtremeLimit (from about 318,000 years after 1970 to 140,000 years before it), formatted in en, de, ja and compared with ICU4C 80's texts (ICU4C's test parses them back): all 156 the same. Not applicable: TestLimits (getMinimum, getMaximum, getActualMaximum). |
| `calcasts.cpp` | 503 | cases of single calendars | **ported** (`CalendarCaseTests`): all 219 Julian dates of its tables (islamic-civil 33, hebrew 63, indian 42, coptic 27, ethiopic 27 and the same as ethiopic-amete-alem), taken out by `Verification/calcasts_cases.py` with the month constants of ICU4C's headers, in both directions (the fields of the day, and a PlainDate made from the fields); the full date of ar_JO in islamic-civil. All pass. |
| `caltztst.cpp` | 246 | helpers | not applicable |
| `incaltst.cpp` | 1,702 | the international calendars | **ported** where it reads fields or formats (`InternationalCalendarTests`, 8 tests): the tables of quasiGregorianTest (TestGregorian, TestBuddhist, TestTaiwan, TestJapanese: 23 dates), TestPersian (44), TestPersianJulianDayToYMD and TestPersianYMDToJulianDay (26 R.D. days), TestPersianJan1ToGregorian and TestGregorianToPersian (293 years, with leap years), taken out by `Verification/incaltst_cases.py`; TestBuddhistFormat, TestJapaneseFormat (with its 5 full dates), TestForceGannenNumbering (its first two parts; it found that ICU4C writes 元 for any pattern with 年 in the Japanese calendar of ja, now the same), TestPersianFormat. All pass. Not applicable: the parsing halves, TestTypes and the th_TH_TRADITIONAL cases (the calendar of a locale: the caller names the calendar here), checkConsistency and its 18 tests, TestBug21043–21046, TestIslamicUmalquraCalendarSlow, TestJapaneseLargeEra (setting fields, add, roll), TestJapanese3860 (parsing). |
| `dadrcal.cpp` with `testdata/calendar.txt` | 482 | data-driven calendar cases | **ported**, the conversion cases (`CalendarDataDrivenTests`): all 27 (ROC, Chinese, Dangi with the Gregorian calendar), taken out by `Verification/calendar_txt_cases.py`; both directions are one check, from the point in time of the Gregorian fields. All pass. Not applicable: the operation cases (add, roll), as the library has no calendar arithmetic. |

`icu4c/source/test/cintltst` (the C API):

| File | Lines | What it tests | State |
|---|---|---|---|
| `cdtdptst.c` | 392 | regression cases, mostly of parsing | **ported**, the parts that format (`DateFormatCTests`): TestQuotePattern161, TestCzechMonths459 (the format half). All pass. Not applicable: TestTwoDigitYearDSTParse, TestPartialParse994, TestRunTogetherPattern985 (parsing), TestBooleanAttributes (the attributes of a format object). |
| `cdattst.c` | 2,286 | the C API of the date format | **ported in part** (`DateFormatCTests`): TestNarrowQuarters (the 12 formats), TestHourCycle (all 16: the locales alone, with `rg`, with `hours`, with both), TestContext (the 8 skeleton and the 8 relative cases with each capitalization), TestBadErasMakesBadMonthNamesBug, TestForceGannenNumbering, TestDayNames (22 ordinal days), TestExtremeDates (255 times up to 1e30 ms; it found that the library trapped beyond about 10^15 seconds: a time is now pinned to ICU4C's range, ±0x7F000000 Julian days, and the texts at and beyond the ends are the same as ICU4C's), TestAllLocales. All pass. TestRelativeDateFormat (`RelativeDateTests`: the relative date with the time has both texts; not its patterns and parsing). TestSymbols (the names it reads: `DateSymbolsCTests`; not the zodiac names, which the data does not keep, decision 82) and the formats of TestDateFormat (`DateFormatOpenCTests`) pass. Not applicable: parsing (TestDateFormatCalendar), field positions (TestFormatForFields), the names that a test sets, number formats set into a date format, the C API's own errors. |
| `udatpg_test.c` | 885 | the C API of the pattern generator | **ported in part** (`PatternGeneratorCTests`): TestUsage (the best pattern), TestOptions, TestGetDefaultHourCycle (the hour letter of "j"), TestEras, TestRegionOverride, TestISO8601 (decision 96) pass. Open, for the user (decision 84): TestBuilder, TestGetFieldDisplayNames, TestDateTimePatterns (the public API of the generator). Not applicable: TestOpenClose (open, clone, setters), TestGetDefaultHourCycleOnEmptyInstance (an empty generator). |
| `miscdtfm.cpp` | 383 | old bug reports of the date format | **ported in part** (`DateFormatMiscTests`): test4117335 (the era names of ja and the standard name of Tokyo, through patterns). Not applicable: test4097450 (parsing), test4099975 (setters of DateFormatSymbols), the daylight name of test4117335 (read from the table of zone names). |
| `tsdtfmsy.cpp` | 419 | DateFormatSymbols | Not applicable: TestSymbols and TestGetSetSpecificItems test setters and equality; TestGetMonths, TestGetMonths2, TestGetWeekdays2, TestGetEraNames only print the names (no checks). The names themselves are compared with ICU4C for every locale (`Scripts/verify-icu4c.sh dates`). |
| `tsdate.cpp` | 299 | a helper of the date tests (format and parse back in every locale) | Not applicable: parsing. The styles of every locale are compared with ICU4C. |
| `cgendtst.c` | 54 | GenderInfo | Not applicable: not a component of the library. |
| `cdtrgtst.c` | 671 | regression cases of the C API | **ported**, the parts that format (`DateFormatCTests`): Test714, Test_GEec (16 patterns of G, E, e, c, w, Y, H, s, S; it found that ICU4C writes "cc" with 1 digit, now the same). All pass. Not applicable: the 8 tests that parse. |
| `ccaltst.c` | 2,960 | the C API of calendars | **ported in part** (`CalendarKeywordTests`): TestFWWithISO8601, TestFWwithRGSD, and the table ucalGetTypeTests of TestCalendar (the calendar of a locale, with rg). All pass. TestGetKeywordValuesForLocale passes (`CalendarPreferenceTests`, decision 83). Not applicable: every other test sets fields, adds, rolls, reads limits or attributes of a UCalendar, or maps Windows and IANA zone identifiers, which the library has not. The fields from a point in time are covered by `caltest.cpp`'s TestBasicConversion and the comparisons with ICU4C. |
| `cdateintervalformattest.c` | 563 | date intervals | **ported** (`DateIntervalTests`, cases taken out by `Verification/dtifmtts_cases.py`): TestDateIntervalFormat (20), TestFPos_SkelWithSeconds (the 81 texts, not the field positions), TestFormatCalendarToResult (the texts of cases 1 to 3; case 4 sets another date for the change to the Gregorian calendar). All pass. Not applicable: TestFormatToResult (field positions; its texts are those of TestFormatCalendarToResult). |
| `crelativedateformattest.c` | 683 | relative dates | **ported** (`RelativeDateTests`): TestRelDateFmt (110 cases of format and formatNumeric, taken out by `Verification/crelativedateformattest_cases.py`), TestCombineDateTime. All pass. Not applicable: TestNumericField and TestFields (field positions). |

## The other components

### Number formatting

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): 133 number skeletons × 88 numbers × 960 identifiers (11,235,840 texts); the plural category of 255 numbers, cardinal and ordinal (489,600); the symbols and names of 308 currency codes (3,252,480); 71 number patterns and styles of `DecimalFormat` × 88 numbers × 960 identifiers (5,998,080). The known differences are in `known-differences.md`.

`icu4c/source/test/intltest` and `testdata`:

| File | Lines | What it tests | State |
|---|---|---|---|
| `numbertest_permutation.cpp` with `testdata/numberpermutationtest.txt` | 9,103 | 650 skeletons of 3 settings, 3 locales, 3 numbers | **ported**: `NumberPermutationTests`. All 650 skeletons (5,850 texts) run and pass. |
| `numbertest_api.cpp` | 6,548 | the number formatter: every setting | **ported in part**: `NumberFormatterApiTests`. A script takes from the C++ file the calls of `assertFormatDescending`, `assertFormatDescendingBig` and `assertFormatSingle` that have a skeleton: 1,069 numbers with their expected texts. Each is formatted with the skeleton and with its short form. 1,065 run and pass: `notationSimple`, `notationScientific`, `notationCompact`, `unitCurrency`, `unitPercent` (20 of 48), `roundingFraction`, `roundingFigures`, `roundingFractionFigures`, `roundingOther`, `grouping`, `integerWidth`, `symbols`, `sign`, `decimal`, `scale`, and the formatting cases of the field position tests. With units (steps U2 to U4): `unitMeasure` 57, `unitCompoundMeasure` 66, `unitArbitraryMeasureUnits` 15, `unitPercent` 48, `locale` 2, `unitUsage` 76, `unitUsageSkeletons` 5 of 9. Not done: 4 numbers with a usage in compact notation. Not taken by the script: 66 calls with no skeleton (custom symbols, settings that a skeleton cannot say) or with a locale or a number that is not a plain value. The tests that are not such calls: `padding`, `signNearZero`, `signCoverage`, `percentParity` (all locales), `roundingIncrementRegressionTest` (the case that formats; the rest writes skeletons), `roundingPriorityCoverageTest`, `skeletonUserGuideExamples`, `formatTypes`, `toDecimalNumber` (the texts), `errors` and `validRanges` (what a skeleton can express) pass (`NumberFormatterApiOtherTests`). Not applicable: the API tests (copy, move, field positions, toSkeleton, the Formattable and C APIs). |
| `numbertest_skeletons.cpp` | 625 | which skeletons are valid | **ported in part**: `NumberSkeletonTests` has `validTokens` (all 101 skeletons are taken), `invalidTokens` (60), `unknownTokens`, `unexpectedTokens`, `duplicateValues`, `stemsRequiringOption` (without the place of the error), `flexibleSeparators`, `wildcardCharacters`, `longSkeletonCrash`. With units: `perUnitInArabic` (all 1,849 pairs; ICU4C leaves out the units of volume), `unitAliases`. `measurementSystemOverride` passes (`MeasurementSystemTests`, decision 89). Not applicable: `defaultTokens` and `perUnitToSkeleton` (the normal form of a skeleton, which the library does not write). |
| `numbertest_patternstring.cpp` | 151 | number patterns | **ported in part**: `NumberPartsTests` has `testExceptionOnInvalid`, `testBug13117`, `testCurrencyDecimal` (the text). Open: `testLocalized` and `testToPatternSimple` (the library does not write patterns). |
| `numbertest_decimalquantity.cpp` | 1,094 | the decimal number of the formatter | **ported in part**: `NumberPartsTests` has `testNickelRounding` (53 cases), `testHardDoubleConversion`, `testToDouble`, and the texts of `testScientificAndCompactSuppressedExponent` (36). Open: the tests of the storage and the API of ICU4C's `DecimalQuantity` (most are not applicable: the library has another storage). |
| `numbertest_affixutils.cpp`, `numbertest_patternmodifier.cpp`, `numbertest_modifiers.cpp` | 645 | internal parts of ICU4C's formatter | open: what they check is covered by the comparisons of whole texts; the classes do not exist in the library |
| `numbertest_range.cpp` | 1,288 | ranges of numbers ("3–5") | **ported** (`NumberRangeTests`): the 36 calls of `assertFormatRange` in testBasic, testCollapse, testIdentity, test21358_SignPosition, test23110_PercentApproximately (360 cases, taken out by `Verification/numbertest_range_cases.py`, which turns the settings of each formatter into a number skeleton); by hand testNaNInfinity, testPlurals, testCreateLNRFFromNumberingSystemInSkeleton (3 of 5), test21683_StateLeak (the texts). All pass. Not done: 2 different formatters for the 2 numbers (testDifferentFormatters, test22288_DifferentStartEndSettings, the 2 calls of testBasic with them, 2 cases of testCreateLNRF…), test23539_LargeRangeError (an error for numbers of 220 million digits). Not applicable: testSanity, testCopyMove, toObject, locale, testGetDecimalNumbers (objects of the API), testFieldPositions, test21684_Performance. |
| `numfmtdatadriventest.cpp` with `numberformattestspecification.txt` | 1,891 | data-driven cases of `DecimalFormat`: a pattern, the setters, a number, the text | **ported in part**: `NumberDataDrivenTests` reads the file as ICU4C does and runs its formatting cases with the properties and setters of `DecimalFormat` (decision 43): 381 cases in 63 tests of the file pass: all of its formatting cases but the 5 that are marked in the file as cases that ICU4C does not pass. Open: the 560 cases of parsing and of writing a pattern (`toPattern`). The 13 cases of plural forms ("test select") pass; ICU4C itself does not check them, and for one ("2E0" in sr) it gives "few" where the file has ICU4J's "other" (`Verification/oracle/icu_plural_select.cpp`): the test takes ICU4C's value. |
| `numbertest_parse.cpp` | 421 | parsing | Missing: number parsing is built (decision 228, overnight T21); these tests drive ICU4C's matchers with lenient and strict flags; their strict parts are portable, the lenient ones not applicable (decision 219). |
| `numfmtst.cpp` | 10,233 | `NumberFormat` and `DecimalFormat`: 154 tests | **ported in part**: `NumberFormatTests` has the formatting of 29 tests, with the expected texts of the C++ file: `TestQuotes`, `TestPerMill`, `TestSecondaryGrouping`, `TestExponent`, `TestRounding487`, `TestInt64`, `TestPad`, `TestPatterns2`, `TestCurrencyObject`, `TestSignificantDigits`, `TestShowZero`, `TestNonpositiveMultiplier`, `TestMultiplierWithScale`, `Test10419RoundingWith0FractionDigits`, `TestRoundingScientific10542`, `TestZeroScientific10547`, `TestAccountingCurrency`, `TestCurrencyUsage`, `Test10727_RoundingZero`, `TestSignAlwaysShown`, `TestMinimumGroupingDigits`, `Test13055_PercentageRounding`, `Test11025_CurrencyPadding`, `Test20358_GroupingInPattern`, `Test20425_IntegerIncrement`, `Test20425_FractionWithIntegerIncrement`, `Test10997_FormatCurrency`, `Test21556_CurrencyAsDecimal`, `TestFastFormatInt32`. Not in them: parsing, writing a pattern (`toPattern`), the getters. Also (`NumberFormatMoreTests`): TestJB3832, TestFormatCurrencyPlural, Test20499_CurrencyVisibleDigitsPlural, Test13035_MultiCodePointPaddingInPattern, Test11647_PatternCurrencySymbols (decision 88), Test11913_BigDecimal, Test22983_LongFraction, TestCurrencyPatterns (all locales), TestIllegalPatterns, TestExplicitParents, TestRoundingPattern, TestCurrencyFormatForMissingLocale, Test11020_RoundingInScientificNotation, TestCurrencyNames and TestCurrencyVariants (the names and symbols; not the warnings of the C API), TestNumberingSystems (all cases: the positional systems, and those written by rules, `TestNumberingSystemsByRules`), TestCurrencySign, TestExponential (the formats), TestScientific2, TestScientificGrouping, TestCurrency, Test11318_DoubleConversion. Not applicable: the other 102 tests (2026-11-18, each read): parsing (TestParse, TestLenientParse, TestCurrencyParsing, TestRounding's check, ...), symbols that the code sets (`DecimalFormatSymbols`: TestScientific, TestSurrogateSupport, ...), getters, setters and equality of the C++ API (Test13056_GroupingSize, Test12567, Test11640_TripleCurrencySymbol, ...), field positions, `Formattable`, writing patterns (`toPattern`), and the error of TestFormatFailIfMoreThanMaxDigits. Test22088_Ethiopic passes (decision 92). |
| `tsnmfmt.cpp` | 454 | NumberFormat in every locale: format and parse back | Not applicable: parsing (the formats of every locale are compared with ICU4C in `Scripts/verify-icu4c.sh numbers`). |
| `nmfmapts.cpp` | 398 | the API of NumberFormat and the registration of formats | Not applicable: the C++ API and registration. |
| `cnumtst.c` | 3,906 | the C API of NumberFormat | **ported in part** (`NumberFormatCnumTests`, the attributes as properties of DecimalFormat): TestSignificantDigits, TestSigDigRounding, TestSignAlwaysShown, TestMinimumGroupingDigits, TestMaxInt (not its error), TestCurrencyIsoPluralFormat (5 styles; not the rows with the keyword cf, decision 71; the plural style of zh-CN differs: ICU4C's DecimalFormat adds a space by currency spacing, its NumberFormatter and the library do not), TestCurrencyUsage, Test21479_ExactCurrency, TestSciNotationMaxFracCap, TestVariousStylesAndAttributes (102 compact texts), TestSetMaxFracAndRoundIncr (26 cases), TestMinIntMinFracZero, the formats of TestNumberFormat (currency styles, an amount in yen, a decimal of 30 digits) and of TestNumberFormatPadding pass; Test22088_Ethiopic is in `numfmtst.cpp`. Not applicable: TestInt64Format (its formats are checked by parsing them back), TestIgnorePadding (the pattern that ICU4C writes back), the setters of symbols and text attributes in TestNumberFormat, parsing (13 tests), spelled-out numbers (TestRBNF*, TestSpelloutNumberParse, TestContext, TestChangingRuleset, TestDuration, TestCloneWithRBNF), setters of symbols (TestCurrFmtNegSameAsPositive), parse round trips (TestNBSPInPattern), Formattable (TestUFormattable), field positions, the C objects (TestUNumberingSystem, Test12052_NullPointer, TestTextAttributeCrash). |
| `cnmdptst.c` | 1,048 | the C API of the number format, older tests | **ported in part** (`NumberFormatCTests`): TestPatterns (the formats), TestQuotes, TestCurrency, TestRounding487, TestSecondaryGrouping, TestRounding5350 (37 cases of rounding modes) pass. TestExponential and TestCurrencySign have the same formats as the tests of `numfmtst.cpp` that are ported. Not applicable: parsing, toPattern, attributes (TestDoubleAttribute), TestCurrencyObject (setters), TestCurrencyKeywords and TestGetKeywordValuesForLocale (the currency of a keyword and the currencies of a region as API lists). |
| `cpluralrulestest.c` | 355 | the C API of plural rules | **ported** (`PluralRulesCTests`): TestPluralRules (with the forms of numbers with 2 decimals), TestOrdinalRules, TestGetKeywords, TestFormatted, TestSelectRange (the plural ranges of sl) pass. |
| `unumberformattertst.c` | 532 | the C API of the number formatter | **ported in part** (`NumberFormatterCTests`): TestSkeletonFormatToString, TestExampleCode, the formats of TestSimpleNumberFormatterExample and TestSimpleNumberFormatterFull (as skeletons), TestPerUnitInArabic (every pair of 42 units in ar), TestNegativeDegrees pass. Not applicable: field positions (TestSkeletonFormatToFields, TestFormattedValue), the errors of the C API (TestSkeletonParseError), toDecimalNumber, the operations of the simple number on itself, Test21674_State (a state of the C objects). |
| `unumberrangeformattertst.c` | 197 | the C API of number ranges | **ported in part** (`NumberRangeAndCurrencyCTests`): TestExampleCode, the text of TestFormattedValue pass. Not applicable: field positions, the errors of the C API, the decimal numbers of the result (TestGetDecimalNumbers). |
| `currtest.c` | 315 | the C API of currencies | **ported in part** (`NumberRangeAndCurrencyCTests`): TestFractionDigitOverride passes. Not applicable: the lists of currency codes (TestEnumList, TestEnumListReset, TestEnumListCount: the library has no such list API), TestPrefixSuffix (setters and parsing), TestNumericCode (the numeric codes of ISO 4217 are not in the data). |
| `scientificnumberformattertest.cpp` | 221 | ScientificNumberFormatter: the exponent as markup (`10<sup>-78</sup>`) or in superscript digits | **Open, for the user**: the library has no such formatter (a public API of its own; decision 97). |
| `itrbnf.cpp` | 2,900 | the rule-based number format: spelled-out numbers, ordinals, durations | Not done: the library has the rule-based engine only for the numbering systems that are written by rules (decision 90), not spelled-out numbers (`%spellout-cardinal` of each language). The engine's own cases are in `RuleNumbersEngineTests`. |
| `numfmtspectest.cpp` | 273 | DecimalFormat patterns with the symbols of fr-FR | **ported** (`NumberFormatSpecificationTests`, all 8 tests, 65 patterns): the currency of the symbols is set as the currency of the format. Not applicable: the one case that sets the exponent symbol to "EE" (a setter of symbols). |
| `dcfmtest.cpp` with `testdata/dcfmtest.txt` | 489 | data-driven: a pattern, a rounding mode, a decimal number as text, the text | **ported** (`DecimalFormatDataDrivenTests`, reads the file as ICU4C does; `Scripts/verify-icu4c.sh numbers` copies it to `Tests/Golden`): 1,486 cases pass. Not run: the 4 cases of the mode "unnecessary" that ICU4C answers with an error ("Inexact"; the library has no such mode, and its 4 exact cases are run with the default mode), the 1 parse line. |
| `dcfmapts.cpp` | 1,397 | the API of DecimalFormat | **ported in part** (`DecimalFormatAPITests`): the formats of testAPI (grouping set off and on), testRounding (7 modes with an increment of 1), TestScale, TestBadFastpath, TestFixedDecimal (the plural operands v, f, t, i, n of 39 formatted numbers, with the formatter's own steps; numbers of up to 60 digits). Not applicable: TestCurrencyPluralInfo (the C++ object), TestRequiredDecimalPoint (parsing), testErrorCode and testInvalidObject (the C++ objects), the getters, setters of symbols and affixes, and the patterns written back in testAPI; testRoundingInc only checks a getter. |
| `numrgts.cpp` | 3,070 | 66 regressions of `NumberFormat` | **ported in part** (`NumberRegressionTests`, 19 tests that cover 22 of ICU4C's, all pass): Test4088161, Test4087535, Test4071492, Test4086575 (its localized pattern of fr as the pattern it stands for), Test4068693 (the format of the number it parses), Test4090489, Test4070798, Test4071005, Test4071014, Test4071859, Test4074454, Test4106658, Test4106667, Test4147706, Test4125885, Test4134034, Test4134300, Test4140009 (decision 99: an empty pattern), Test4141750, Test4179818, Test4217661, Test4161100, Test4243011, Test4243108 (its format). Not applicable: parsing and round trips (Test4059870, Test4095713, Test4092561, Test4052223, Test4106662, Test4114639, Test4108738, Test4145457, Test4162198, Test4162852, Test4167494, Test4170798, Test4216742, TestJ691, Test8199, Test9109, Test9780), patterns written back (Test4092480, Test4069754, Test4087251, Test4093610, Test4099404, Test4176114, Test4147295), setters of symbols (Test4087245, Test4122840, Test4212072, Test4087244), field positions (Test4062486), the C++ objects and their errors (Test4075713, Test4074620, Test4066646, Test4083018, Test4101481, Test4061302, Test4110936, Test9677), tests with no expected text (Test4088503, Test4090504, Test4098741, Test4106664, Test10361). |
| `compactdecimalformattest.cpp` | 583 | compact notation through `CompactDecimalFormat` | **ported** (`CompactDecimalFormatTests`): the 13 tests with tables (168 cases, taken out by `Verification/compactdecimalformattest_cases.py`; the format with 2 significant digits is the skeleton `compact-short @#`), TestDefaultSignificantDigits, TestAPIVariants (the texts). All pass. Not applicable: TestFieldPosition (field positions); TestBug12975 is empty in ICU4C 80. |
| `plurults.cpp` | 1,673 | the plural rules | **ported in part** (`PluralRulesTests`): testOrdinal, testSelectTrailingZeros (the plural form of a number as a formatter with 2 fraction digits rounds it), testLocaleExtension pass. The rules of every locale are also compared with ICU4C in `Scripts/verify-icu4c.sh numbers`, and the plural forms of formatted compact numbers ("1,2 millions") in the compact comparisons. Not applicable: the tests of rules made from a text of their own (`createRules` with keywords such as "a" and "s", and "is", "within", "mod": testAPI, testSelect, testWithin, testScientificPluralKeyword, testCompactDecimalPluralKeyword, testParseErrors, testDoubleEqualSign, test22638LongNumberValue), the samples (testGetSamples and its variants, testSamplesWith*, testGetAllKeywordValues), testFixedDecimal, testDoubleValue, testLongValue (ICU4C's FixedDecimal class), testAvailableLocales, testSelectRange (the range rules are in `unumberrangeformattertst.c`). |
| `plurfmts.cpp` | 780 | PluralFormat (a message with plural forms) | Not applicable: message formatting is not one of the components. |
| `pluralmaptest.cpp` | 211 | PluralMap, an internal class of ICU4C | Not applicable. |
| `numbertest_doubleconversion.cpp`, `numbertest_simple.cpp` | | helpers of ICU4C | not applicable |

### Units

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): the unit data of the pack with ICU4C's unit data files (1,373,271 values) and the conversion data with ICU4C's `units.txt` (1,106 values); every unit of CLDR in 3 widths with 14 numbers, and the names (10,281,600 texts); 40 compound units, old names and texts that are no units (1,612,800 texts); 38 skeletons with a mixed unit or a usage with 13 numbers (474,240 texts). The known differences are in `known-differences.md`.

| File | Lines | What it tests | State |
|---|---|---|---|
| `numbertest_api.cpp` (the unit tests) | | `unitMeasure`, `unitCompoundMeasure`, `unitArbitraryMeasureUnits`, `unitPercent`, `unitUsage` | see the row of the file above: all cases but 4 (a usage in compact notation) |
| `numbertest_skeletons.cpp` (the unit tests) | | unit stems of a skeleton | see the row of the file above |
| `measfmttest.cpp` | 7,872 | `MeasureFormat`, `MeasureUnit`: 59 tests | **ported in part**: `MeasureUnitTests` has `TestIdentifiers` (54 identifiers and their one form, taken from the C++ file by a script), `TestInvalidIdentifiers` (42), `TestParseBuiltIns` (every unit of CLDR), `TestKilogramIdentifier`; `MeasureFormatTests` has the tests of one measure: TestGram, TestGreek (56), Test20332_PersonUnits, TestSimplePer, TestNumeratorPlurals, TestUnitPerUnitResolution, TestIndividualPluralFallback, Test10219FractionalPlurals (98 cases, taken out by `Verification/measfmttest_cases.py`; MeasureFormat's width as the skeleton's unit width): all pass. Several measures in one text (decision 65): TestDoubleZero, TestExamplesInDocs, TestMultiples, Test21223_FrenchDuration, TestFormatMeasuresZeroArg, all pass. The operations on units (decision 78): TestCompoundUnitOperations, TestDimensionlessBehaviour, TestIdentifierDetails, TestPrefixes, all pass. Numeric time (decision 77): TestNumericTime, TestNumericTimeSomeSpecialFormats, TestManyLocaleDurations, TestFormatPeriodEn (71 rows of 8 tables, taken out by `Verification/measfmttest_periods.py`; not the 2 tables with spelled-out numbers), all pass. TestDisplayNames (21 names), all pass. TestFormatSingleArg, TestCurrencies (a currency amount in the 4 widths), TestGroupingSeparator (its text), TestParseToBuiltIn, Test21060_AddressSanitizerProblem (from "per-meter": the empty identifier is no unit in the library), all pass. Not applicable: field positions (TestFieldPosition, TestFieldPositionMultiple), the C++ objects and their equality and errors (TestBasic, TestBadArg, TestEquality, TestMeasureEquality, TestMeasureUnitMove, TestInternalMeasureUnitImpl), TestGetAvailable (the list of ICU4C's unit constants), the 20 `TestCompatible…` tests (the list of unit constants of each ICU release; the units are data). |
| `tufmtts.cpp` | 529 | TimeUnitFormat: a time as a unit of measure | **ported in part** (`TimeUnitFormatTests`, as unit skeletons): testGreekWithFallback (48 texts), test10219Plurals, TestBritishShortHourFallback pass. Not applicable: testBasic (format and parse back), testAPI (the C++ API), testGreekWithSanitization (an object made from bad data). |
| `units_test.cpp` | 1,410 | conversion of units | **ported**: `UnitsTests` has `testConverterWithCLDRTests` (CLDR's `unitsTest.txt`: 237 conversions, there and back), `testUnitPreferencesWithCLDRTests` (CLDR's `unitPreferencesTest.txt`: 370 cases), `testExtractConvertibility` (20), `testUnitsConstantsDenomenator` (59), `testUnitsConstantsDenomenator_getIdentifier` (17), `testConverter` (83) - these 4 with cases that a script takes from the C++ file - and `testConversionInfo`, `testComplexUnitsConverter`, `testComplexUnitsConverterSorting`. Not ported: `testUnitConstantFreshness` (it checks ICU4C's constants against its own data file) and `testMeasureUnit_withConstantDenominator` (an operation on units that the library does not have). |
| `units_data_test.cpp` | 167 | the conversion data | **ported**: `testGetUnitCategory`, `testGetAllConversionRates`, `testGetPreferencesFor`. The data is also compared with ICU4C's `units.txt` by `Verification/units_conversion_icu_data.py`. |
| `units_router_test.cpp` | 33 | the router | not applicable: its one test is empty in ICU4C |

### Display names

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): the 4 kinds of names with ICU4C's data files `lang/*.txt`, `region/*.txt` and the context transforms of `locales/*.txt` (897,566 values, 2 only in ICU4C); `LocaleDisplayNames` for 2,726 codes and identifiers with 8 settings, (until 2026-11-24 also `uloc_getDisplayName` and its parts for 2,428 items, which icu4s no longer has, decision 52), in 960 locales (23,258,880 names, 36 different: see `known-differences.md`).

| File | Lines | What it tests | State |
|---|---|---|---|
| `locnmtst.cpp` | 598 | `LocaleDisplayNames`: 16 tests | **ported**, all 16 (`LocaleDisplayNamesTests`): `TestCreate`, `TestCreateDialect`, `TestWithKeywordsAndEverything`, `TestUldnOpen`, `TestUldnOpenDialect`, `TestUldnWithKeywordsAndEverything` (the same case as the test before it), `TestUldnComponents`, `TestRootEtc`, `TestCurrencyKeyword`, `TestUnknownCurrencyKeyword`, `TestUntranslatedKeywords`, `TestPrivateUse`, `TestUldnDisplayContext` (the 40 cases of the table, taken out by a script), `TestUldnWithGarbage`, `TestSubstituteHandling`, `TestNumericRegionID`. Not there: the default locale of the process (`uldn_open(nullptr)`), a script as a number (`UScriptCode`). |
| `loctest.cpp` (the display name tests) | | `Locale::getDisplayName` and its parts | **not applicable** since 2026-11-24 (decision 52; the user: "yes, drop it"): ICU4C's older display functions, which icu4s no longer has; `LocaleDisplayNames` covers the same names (`TestDisplayNames`, `TestSimpleDisplayNames`, `TestVariantParsing` were ported until then). The other tests of the file are about `Locale` itself. |
| `cintltst/cloctst.c` (the display name tests) | | `uloc_getDisplayName` and its parts | **not applicable** since 2026-11-24 (decision 52): `TestDisplayNames`, `TestGetDisplayScriptPreFlighting21160`, `TestSimpleDisplayNames`, `TestVariantParsing`, `TestDisplayKeywords`, `TestDisplayKeywordValues`, `TestDisplayNameWarning`, `TestDisplayName`, `TestBadLocaleIDs`, `TestBug21449InfiniteLoop` test only the older functions. **Ported**: `TestDisplayNameBrackets` (its 10 cases of `LocaleDisplayNames`), `TestIllegalArgumentWhenNoDataWithNoSubstitute`, `TestUldnNameVariants` (its 54 items of `LocaleDisplayNames`). |

### Lists (2026-11-20, decision 124)

| File | Lines | What | Status |
|---|---|---|---|
| `listformattertest.cpp` | 870 | ListFormatter | **ported** (`ListFormatterTests`, 13): TestRoot, TestEnglish, Test9946, TestEnglishUS, TestEnglishGB, TestNynorsk, TestChineseTradHK, TestRussian, TestMalayalam, TestZulu, TestDifferentStyles, TestCreateStyled, TestContextual (all its Spanish and Hebrew cases, 3 widths, 4 spellings of each locale). Not built: the field positions (TestFieldPositionIteratorWith1Item, …With2Items, …With2ItemsPatternShift, …With3Items, …With3ItemsPatternShift, TestFormattedValue, TestNextPosition, Test21871), patterns of the caller (TestOutOfOrderPatterns). Not applicable: TestBogus (the default locale of the process), TestInt32Overflow (a limit of UTF-16 lengths). |
| `ulistfmttest.c` | 300 | the C API of ListFormatter | **ported** (`ListFormatterCTests`): TestUListFmt, TestUListOpenStyled (the text). Not built: TestUListFmtToValue, TestUList21871_A, TestUList21871_B (field positions). |

The comparison of every locale: `Scripts/verify-icu4c.sh lists` (9 styles × 36 cases of `Verification/list-cases.txt`), with the golden file `Tests/Golden/lists-icu4c.txt` for 8 locales (`ListGoldenTests`).

### Normalization (2026-11-20, decision 125)

| File | Lines | What | Status |
|---|---|---|---|
| `normconf.cpp` | 690 | Unicode's NormalizationTest.txt | **ported** (`NormalizerConformanceTests`): TestConformance (every line in all 4 forms and isNormalized; every code point not in Part 1 unchanged), TestCase6. Not built: TestConformance32 (Unicode 3.2 normalization, for IDNA2003). |
| `tstnorm.cpp` | 1,920 | the Normalizer and Normalizer2 | **ported**, the tests that normalize a text (`NormalizationBasicTests`, 13): TestDecomp, TestCompatDecomp, TestCanonCompose, TestCompatCompose, TestHangulDecomp, TestHangulCompose (the tables, by `Verification/tstnorm_cases.py`), TestTibetan, TestCompositionExclusion, TestZeroIndex (the texts), TestVerisign, TestComposeJamoTBase, TestComposeBoundaryAfter (the text). Not built: ICU4C's iterating Normalizer (TestPrevious, TestPreviousNext, TestNormalizerAPI), TestConcatenate, TestCompare, FCD (FindFoldFCDExceptions, TestCustomFCC, TestLowMappingToEmpty_FCD), TestSkippable, custom data (TestCustomComp), filtered normalizers, edits (TestComposeUTF8WithEdits, TestDecomposeUTF8WithEdits), NFKC_SCF, TestLowMappingToEmpty_D, TestNormalizeIllFormedText (UTF-8 input), TestReorderingBufferOverflow. |

The comparison of every code point: `Scripts/verify-icu4c.sh normalization` (ICU4C's Normalizer2, all 4 forms).

### Segmentation (2026-11-20, decision 126)

| File | Lines | What | Status |
|---|---|---|---|
| `rbbitst.cpp` with `rbbitst.txt` | 5,400 | the BreakIterator | **ported** in part (`BreakIteratorTests`): TestExtended for characters (276 texts), words (62, with rule statuses), sentences (36, with rule statuses), by `Verification/rbbitst_cases.py`; TestUnicodeFiles with Unicode's GraphemeBreakTest.txt, WordBreakTest.txt, SentenceBreakTest.txt (all pass). Lines (144, with rule statuses and the styles of the keywords lb and lw), and Unicode's LineBreakTest.txt (all pass; step N5). Left out: 7 texts with a lone surrogate (a Swift string cannot hold one), 5 sentence texts with ss=standard (the exceptions after abbreviations, not built), the word and line texts in dictionary scripts (not built), custom rules, title, ICU4C's monkey tests and the BreakIterator object API (moving backwards, following(), isBoundary()). |

The comparison of every locale: `Scripts/verify-icu4c.sh segmentation` (24 texts of `Verification/segment-texts.txt`, 3 kinds), with the golden file `Tests/Golden/segment-icu4c.txt` for 8 locales (`SegmentGoldenTests`).

### Case mapping (2026-11-20, decision 127)

| File | Lines | What | Status |
|---|---|---|---|
| `strcase.cpp` with `casing.txt` | 1,900 | case mapping of strings | **ported** in part (`StringCaseTests`): TestCasing (all of casing.txt but 1 title case with UBRK_TITLE), TestGreekUpper, TestArmenian, TestDutchTitle (its 2 texts). Not built: the title break iterator, edits (TestEdits, TestCopyMoveEdits, TestEditsFindFwdBwd, TestMergeEdits, TestCaseMapWithEdits, TestCaseMapUTF8WithEdits, TestCaseMapEditsIteratorDocs, the edit column of TestDutchTitle), UTF-8 and in-place APIs (TestMalformedUTF8, TestCaseMapUTF8ToString, TestInPlaceTitle, TestBufferOverflow), TestFullCaseFoldingIterator (case closure), TestCaseConversion, TestTitleOptions, TestLongUpper, TestLongUnicodeString, TestBug13127, TestCaseMapToString, TestCaseMapGreekExtended (to port next). |

The comparison of every code point and of texts in every locale: `Scripts/verify-icu4c.sh casemap`, with the golden file `Tests/Golden/casemap-icu4c.txt` for 8 locales (`CaseMapGoldenTests`).

### Collation (2026-11-20, decision 129)

The tests of the user's collation branch of swift-foundation, which ported these, are ported with ICU4C 80's test files (in `Tests/Golden`), in `Tests/PortedTests/CollationTests.swift`.

| File | What | Status |
|---|---|---|
| `ucaconf.cpp` with `CollationTest_NON_IGNORABLE_SHORT.txt`, `CollationTest_SHIFTED_SHORT.txt` | UCA conformance: the strings are in the root order | **ported** (`UCAConformanceTest`): every pair of neighbors, compare and sort keys, strength identical; lines with a lone surrogate left out (a Swift String cannot hold one) |
| `collationtest.cpp` with `collationtest.txt` | TestDataDriven: relations in root and in locales, with attributes | **ported** (`CollationTest`): 456 lines checked (both orders, the level of the difference, the NFD forms); left out: 109 sections with rules (no rule builder), 5 with `% reorder` and 1 locale with `-u-kr-` (no reordering by options), 6 lines with a lone surrogate |
| `thcoll.cpp` with `riwords.txt` | TestDictionary: Thai words in order | **ported** (`CollationThaiTest`) |
| `apicoll.cpp`, `regcoll.cpp`, `g7coll.cpp`, `cmsccoll.cpp`, `usrchtst.cpp` and the others | the C++ API, rules, regressions, search | not ported: much of them builds collators from rules or tests ICU4C's object API; the comparison below covers the locales. The branch has JSON forms of g7coll, regcoll and cmsccoll (a later step) |

The comparison of every locale: `Scripts/verify-icu4c.sh collation`: the sort keys (`ucol_getSortKey`) and 2 compares (`ucol_strcoll`) of each of the 61 strings of `Verification/collation-strings.txt` with 8 sets of options, in every locale and in the 459 identifiers with a collation type of `Verification/collation-type-locales.txt`, with the golden file `Tests/Golden/collation-icu4c.txt` for 10 locales (`CollationGoldenTests`).

### Bidi (2026-11-21, decision 131)

| File | Lines | What | Status |
|---|---|---|---|
| `bidiconf.cpp` with `BidiTest.txt`, `BidiCharacterTest.txt` | 682 | Unicode's conformance files | **ported** (`BiDiConformanceTest`): TestBidiTest, TestBidiCharacterTest, all lines; the files are read from ICU4C's source tree |
| `cbiditst.c` | 5,204 | the C API of ubidi: reordering modes, options, inverse bidi, shaping, the transform | not ported: those modes and options are not built (decision 131) |

The comparison with ICU4C: `Scripts/verify-icu4c.sh bidi`, 20,000 random texts in 3 directions.

### Unicode properties (2026-11-21, decision 132)

| File | What | Status |
|---|---|---|
| `ucdtest.cpp`, `cucdtst.c` | the property API: values of code points, names, the POSIX properties, numeric values, scripts | covered by the comparison of every property of every code point (below) and `PropertyTests` (names with loose matching, known values); not ported one by one. Not built: character names (u_charName), the case and string functions of uchar.h that other modules have |

The comparison with ICU4C: `Scripts/verify-icu4c.sh properties`, 105 properties × every code point.

### UnicodeSet (2026-11-21, decision 133)

| File | What | Status |
|---|---|---|
| `usettest.cpp`, `usettest.c`, `usetheaderonlytest.cpp`, `static_unisets_test.cpp` | UnicodeSet: patterns, operations, strings, spans, closeOver, freezing, serialization, the C++ iterators | in part (`UnicodeSetTest`: TestAddRemove, TestStrings, TestCategories, TestEscapePattern, TestContainsAllNoneSome, TestExhaustiveComparisons, TestParseErrors, TestDeepPattern, TestUnusedCcc with TestIntOverflow; decisions 152, 162; all the patterns of usettest.cpp are in the comparison); patterns are compared in full (below). Not built: spans, case closure, freezing, serialization |

The comparison with ICU4C: `Scripts/verify-icu4c.sh unicodeset`, 4,516 patterns.

### IDNA (2026-11-21, decision 134)

| File | What | Status |
|---|---|---|
| `uts46test.cpp` with `IdnaTestV2.txt` | UTS #46 | **ported**: IdnaTest (`UTS46Test`, all lines, ICU4C's rules), TestSomeCases in part; the comparison with ICU4C covers the API |
| `idnaconf.cpp`, `idnatest.c` | IDNA2003 (uidna_toASCII ...) | not applicable: deprecated in ICU4C 55, not built (decision 134) |
| `spreptst.c` | StringPrep | step M3b |

The comparison with ICU4C: `Scripts/verify-icu4c.sh idna`, the sources of IdnaTestV2.txt × 4 functions × 4 sets of options.

### Spoof checking (2026-11-21, decision 135)

| File | What | Status |
|---|---|---|
| `itspoof.cpp` | the spoof checker | in part (`IntlTestSpoof`: testSkeleton, testMixedNumbers, testCombiningDot, testAreConfusable, testRestrictionLevel; testBidiSkeleton and testAreBidiConfusable on the module SpoofBidi, decision 154); not built: allowed locales, serialization (testConfData) |
| `spooftest.c` | the C API | covered by the comparison (below) |

The comparison with ICU4C: `Scripts/verify-icu4c.sh spoof`, 5,000 identifiers and 10,000 pairs.

### The alphabetic index (2026-11-21, decision 136)

| File | What | Status |
|---|---|---|
| `alphaindextst.cpp` | AlphabeticIndex | in part (`AlphabeticIndexTest`: TestBasics, TestPinyinFirst, stroke counts, Swedish); not built: custom labels, records, other options |

The comparison with ICU4C: `Scripts/verify-icu4c.sh alphaindex`, every locale.

### Charset detection (2026-11-21, decision 137)

| File | What | Status |
|---|---|---|
| `ucsdetst.c` | the C API of the detector | in part (`CharsetDetectionTest`: TestUTF8, TestUTF16, TestC1Bytes, TestInputFilter); the comparison covers the recognizers; not built: getUChars, detectable charsets |
| `csdetest.cpp` with `csdetest.xml` | detection of the texts of the XML file | covered in kind by the comparison (texts in 25 languages and 32 charsets) |

The comparison with ICU4C: `Scripts/verify-icu4c.sh charsetdetection`.

### The gender of lists (2026-11-21, decision 138)

| File | What | Status |
|---|---|---|
| `genderinfotest.cpp` | GenderInfo | **ported** (`GenderInfoTest`: TestGetListGender, TestFallback) |

The comparison with ICU4C: `Scripts/verify-icu4c.sh gender`.

### MessageFormat (2026-11-21, decision 139)

| File | What | Status |
|---|---|---|
| `tmsgfmt.cpp`, `msfmrgts.cpp`, `cmsgtst.c` | MessageFormat | in part (`MessageFormatTest`: TestPattern, a golden file of ICU4C in 4 locales); the comparison covers the syntax and the argument types in every locale; not built: spellout/ordinal/duration, setFormat, parsing |
| `selfmts.cpp`, `tchcfmt.cpp`, `plurfmts.cpp` | SelectFormat, ChoiceFormat, PluralFormat as classes | covered inside MessageFormat (the sub-message choice); the classes are not built on their own |
| `messageformat2test.cpp` | MessageFormat 2 | not built (decision 139) |

The comparison with ICU4C: `Scripts/verify-icu4c.sh messageformat`.

### Not applicable by design (2026-11-21, decision 140)

These areas of ICU4C have no counterpart in icu4s by design. The audit lists each of their test functions as "not
applicable" with the reason (Verification/icu4c-test-audit-manual.tsv). ICU4C's ustdio (test/iotest: filetst.c,
iotest.cpp, stream.cpp, strtst.c, trnstst.c) is not applicable either (Swift has its own I/O); the audit does not read
the iotest suite.

| File | What | Status |
|---|---|---|
| `ustrtest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `strtest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `utfiteratortest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `utfstringtest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `utf8tst.c` | ICU4C's string, UTF and utility API | not applicable |
| `utf16tst.c` | ICU4C's string, UTF and utility API | not applicable |
| `cstrtest.c` | ICU4C's string, UTF and utility API | not applicable |
| `custrtst.c` | ICU4C's string, UTF and utility API | not applicable |
| `custrtrn.c` | ICU4C's string, UTF and utility API | not applicable |
| `utxttest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `utexttst.c` | ICU4C's string, UTF and utility API | not applicable |
| `reptest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `uenumtst.c` | ICU4C's string, UTF and utility API | not applicable |
| `chashtst.c` | ICU4C's string, UTF and utility API | not applicable |
| `itutil.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `putiltst.c` | ICU4C's string, UTF and utility API | not applicable |
| `tsputil.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `uobjtest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `unifiedcachetest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `tsmthred.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `tracetst.c` | ICU4C's string, UTF and utility API | not applicable |
| `hpmufn.c` | ICU4C's string, UTF and utility API | not applicable |
| `intltesttest.cpp` | ICU4C's string, UTF and utility API | not applicable |
| `cposxtst.c` | ICU4C's string, UTF and utility API | not applicable |
| `utmstest.c` | ICU4C's string, UTF and utility API | not applicable |
| `restsnew.cpp` | ICU4C's resource bundles, data loading and services | not applicable |
| `crestst.c` | ICU4C's resource bundles, data loading and services | not applicable |
| `creststn.c` | ICU4C's resource bundles, data loading and services | not applicable |
| `udatatst.c` | ICU4C's resource bundles, data loading and services | not applicable |
| `aliastst.cpp` | ICU4C's resource bundles, data loading and services | not applicable |
| `icusvtst.cpp` | ICU4C's resource bundles, data loading and services | not applicable |
| `cldrtest.c` | ICU4C's resource bundles, data loading and services | not applicable |
| `astrotst.cpp` | ICU4C's CalendarAstronomer | not applicable |

### StringPrep (2026-11-21, decision 141)

| File | What | Status |
|---|---|---|
| `spreptst.c` | StringPrep profiles | in part (`StringPrepTest`: TestStringPrepProfiles); every code point and 20,000 random texts in the 12 profiles are compared with ICU4C; the NFS4 tests (nfsprep.c) are not ported one by one |

The comparison with ICU4C: `Scripts/verify-icu4c.sh stringprep`.

### Transliteration (2026-11-21, decision 142)

| File | What | Status |
|---|---|---|
| `transtst.cpp` | rules, identifiers, the built-in transliterators | in part (`TransliteratorTest`: 11 tests, non-incremental); every transliterator of ICU4C, both directions, is compared with ICU4C on 30 texts; not built: incremental (keyboard) transliteration, toRules, source and target sets, display names, character names, registering at run time |
| `transapi.cpp`, `cpdtrtst.cpp`, `trnserr.cpp` | the API of Transliterator, CompoundTransliterator, errors | the API of ICU4C's objects is not built as such (decision 101); the results are compared with ICU4C |
| `transrt.cpp`, `jamotest.cpp` | round trips of scripts, Jamo | covered by the comparison of both directions with ICU4C; not ported one by one |

The comparison with ICU4C: `Scripts/verify-icu4c.sh translit`.

### Regular expressions (2026-11-21, decision 143)

| File | What | Status |
|---|---|---|
| `regextst.cpp`, `reapits.c` | ICU4C's regular expressions | not built (decision 143): Swift's own Regex is measured on ICU4C's regextst.txt instead (`icu4s-verify regex-swift`, Verification/results/regex-swift.txt) |

### Converters

Compared with ICU4C itself (`Scripts/verify-icu4c.sh converters`): the tables of all 190 converters with a mapping table, made by the data build from ICU4C's mapping files, are byte for byte the .cnv files of ICU4C (5,121,628 bytes); the 20 converters with no data (UTF-8, CESU-8, ISO-8859-1, US-ASCII, UTF-16 and UTF-32 in all their forms, UTF-7, IMAP-mailbox-name, BOCU-1, SCSU): 767,826 conversions (to Unicode and from it; texts in many scripts, bytes that are not valid, surrogates with no partner, what ICU4C itself wrote and the same damaged; 9 or 12 callbacks; all at once with offsets, and in pieces), all the same. The 190 converters with a mapping table, from the full data, and 5 of them with the option swaplfnl: 6,802,890 conversions in the same way, all the same. The 36 converters with states (HZ; ISO-2022-JP 0 to 4, -KR 0 and 1, -CN 0 to 2; LMBCS 1 to 19, with locales; ISCII 0 to 8; compound text): 1,359,702 conversions, all the same. The Unicode sets (`ucnv_getUnicodeSet`, roundtrip and with fallbacks) of all of them, code points and strings: all the same. The names: the alias table of the data build is byte for byte ICU4C's `cnvalias.icu`; 7,284 names (each name of `convrtrs.txt` and forms of it) give the same canonical name, aliases, names in each standard and converter of `ucnv_open` with options, with none left out.

| File | Lines | What it tests | State |
|---|---|---|---|
| `intltest/convtest.cpp` with `testdata/conversion.txt` | 1,866 + 2,123 | data-driven: 299 cases (152 toUnicode, 118 fromUnicode, 29 getUnicodeSet), and 4 other tests | **ported** (`ConversionTests`, `ConvTestOtherTests`): `TestToUnicode`, `TestFromUnicode`, `TestGetUnicodeSet`: all 299 cases pass, with the input all at once (with offsets) and in pieces of 1, 3 and 7; also ucnv_getNextUChar to the end of the input (145 toUnicode cases with a final flush) and the text as UTF-8 through a pivot in the same pieces (93 fromUnicode cases with no surrogate alone): all pass. A case opens its converter by its name in conversion.txt as ICU4C does, and ICU4C's test converters (`*test1` ...) are made from its test data by the port of makeconv (`Tests/Golden/icu4c-test-converters.tsv`). The cases are taken out of `conversion.txt` by a script. `TestGetUnicodeSet2` (15 converters, both sets, the BMP as in ICU4C's quick mode; its callback of its own is the stop callback with `callbackSeesDefaultIgnorables`), `TestDefaultIgnorableCallback` (euc-jp-2007, with the sets from ICU4C's DerivedCoreProperties.txt and UnicodeData.txt), `TestUTF8ToUTF8Streaming`, and the parts of `TestUTF8ToUTF8Overflow` that are not about the size of the target: all pass. Not there: sizes of buffers, and so the steps that mix getNextUChar with toUnicode into one unit of output. |
| `cintltst/nucnvtst.c` | 5,638 | each converter | **ported** (`ConverterCTests`, `ConverterInfoTests`, `ConverterJitterbugTests`, `LMBCSTests`): the cases of its helpers are taken out by scripts (`Verification/c_test_cases.py`: 43 of testConvertFromU/testConvertToU; `c_next_uchar_cases.py`: 56 of TestNextUChar/TestNextUCharError; `c_roundtrip_cases.py`: 17 round trips of TestConv, TestToAndFromUChars and the functions' own loops, with TestGetNextUChar2022 and the small source buffers); the other tests are ported by hand: TestConverterTypesAndStarters, TestAmbiguous, TestIsFixedWidth, TestSignatureDetection, TestLMBCS, TestICCRunout, TestJitterbug255/930/1293/2346/2411/6175, TestEBCDICUS4XML, TestJB5275, TestJB5275_1; TestRoundTrippingAllUTF (exhaustive) runs in `Scripts/verify-icu4c.sh converters`. All pass. Not there: the sizes of the output buffer (TestOutBufSizes, TestSmallTargetBuffer, parts of TestLMBCS and TestJitterbug930), preflighting, the reason given to a callback (TestJitterbug6175 checks the rest), TestJitterbug981 (collation rules). |
| `cintltst/ccapitst.c` | 3,892 | the API | **ported** (`ConverterAPITests`, 22 tests): TestConvert (opening, ucnv_convert, ibm-949's properties and substitution bytes, ICU4C's `uni-text.bin` there and back), TestCCSID, TestAlias, TestDuplicateAlias, ListNames, TestJ932 (bug1–3: the whole output), TestConvertEx (streaming, pieces of 1, 3, 7), TestConvertExFromUTF8, TestConvertExFromUTF8_C5F0, TestConvertAlgorithmic, TestLMBCSMaxChar, TestJ1968, TestEBCDICSwapLFNL, TestCompareNames, TestSubstString, TestGetName, TestUTFBOM, TestConvertClone (a copy). All pass. Not there (decision 62): TestFromUCountPending and TestToUCountPending (no pending counts), TestDefaultName, TestFlushCache, ucnv_getDisplayName, TestConvertSafeClone and TestConvertSafeCloneCallback (C memory and callback contexts), InvalidArguments and the other checks of null arguments, buffer sizes and C error codes passed in. |
| `cintltst/ncnvtst.c` | 2,094 | errors, input in pieces | **ported** (`ConverterErrorTests`): the 113 cases of its helpers convertFromU/ToU and testConvertFromU/ToU (TestSurrogateBehaviour, TestErrorBehaviour, TestToUnicodeErrorBehaviour, TestResetBehaviour, TestFlushInternalBuffer through TestWithBufferSize), taken out by `Verification/c_ncnvtst_cases.py` and run with the helpers' rules of flushing for each buffer size; by hand: TestGetNextErrorBehaviour, TestAvailableConverters, TestTruncated, TestISO2022Crash, TestRegressionUTF8, TestRegressionUTF32, TestUnicodeSet. All pass; the status U_AMBIGUOUS_ALIAS_WARNING of ucnv_open is `ConverterNames.isAmbiguousToOpen` (compared with ICU4C for all 7,303 names). Not there: the sizes of the output buffer; C's error codes on null arguments. |
| `cintltst/nccbtst.c` | 3,388 | callbacks | **ported** (`CallbackTests`): the 142 cases of its helpers testConvertFromUnicode/testConvertToUnicode and their forms WithContext (TestSkip, TestStop, TestSub, TestSubWithValue, TestLegalAndOthers, TestSingleByte, TestEBCDIC_STATEFUL_Sub), taken out by `Verification/c_callback_cases.py`, with the helpers' rules (the stop callback's errors are allowed; an expected U+FFFE after the output is no output): all pass, all at once with offsets and in input pieces of one. Not there: the sizes of the output buffer; `TestCallBackFailure` (C's error codes on bad arguments). |
| `cintltst/ncnvfbts.c` | 754 | fallbacks | **ported** (`ConverterCTests.testFallbackHelpers`): the 49 cases of its helpers (TestConvertFallBackWithBufferSizes, with the list of SBCS codepages expanded), taken out by `Verification/c_test_cases.py`: all pass, all at once with offsets and in input pieces of 1 to 6. Not there: the sizes of the output buffer. |
| `cintltst/bocu1tst.c` | 1,042 | BOCU-1 | **ported** (`BOCU1Tests`): its reference encoder and decoder in Swift; TestBOCU1RefDiff (every difference from -0x10FFFF to 0x10FFFF in order, and back) and TestBOCU1 (three texts, the library's bytes the same as the reference's, and back). All pass. |
| `cintltst/stdnmtst.c` | 309 | names of converters in standards | **ported**, all 3 (`StandardNamesTests`): `TestStandardName`, `TestCanonicalName`, `TestStandardNames`. Not there: the names as UChar strings (`uenum_unext`) and `uenum_reset`, parts of ICU4C's API that the library does not have. |
| `cintltst/ucnvseltst.c` | 541 | the converter selector | **ported** (`ConverterSelectorTests`, `ConverterSelector`): TestSelector as in ICU4C's quick mode (the lists of at most 25 converters, all 15 strings, 3 sets of excluded code points, UTF-8 and UTF-16). The selector of all converters is compared with ICU4C's own in `Scripts/verify-icu4c.sh`: 180 lines, all the same. Not there: ucnvsel_serialize and ucnvsel_openFromSerialized, and TestUPropsVector (an internal structure of ICU4C). |

### Other test files near these components (2026-11-18, each read)

| File | What it tests | State |
|---|---|---|
| `ulocaletst.c`, `ulocbuildertst.c`, `localebuildertest.cpp`, `localematchertest.cpp` | the locale objects of ICU4C, the locale builder and the locale matcher | Since 2026-12-06 (question 25, decisions 214–217: `Locale` in the module Locales, its likely subtags and canonical forms in LocaleTransforms): **ported** the checks of each part of the builder (`LocaleBuilderTests`, 21 of its tests in both files, as `Locale`'s validating initializer and reading; a language of 4 letters and "_" between variants differ on purpose). Not applicable by design: the builder object's steps (decision 215), the C ULocale object (`ulocaletst.c`), the locale matcher (`localematchertest.cpp`: no matcher, decision 215). |
| `loctest.cpp`, `cloctst.c` (the tests of Locale itself) | parts, keywords, likely subtags, canonical forms, BCP 47 | Since 2026-12-06: **ported** CLDR's likelySubtags.txt and localeCanonicalization.txt (`LocaleTransformTests`: 1,856 and 1,777 cases, all as expected), ICU4C's tables (`LocaleTransformICU4CTests`: TestAddLikelyAndMinimizeSubtags 533, TestCanonicalize 78, cloctst's TestLikelySubtags 561, TestPseudoLocales, TestBug20900, TestLangAndRegionCanonicalize), the small BCP 47 tests (`LocaleICU4CTests`). Not applicable by design: ICU's form of identifiers (decision 214: POSIX names, legacy keywords, ICU4C's lenient forLanguageTag), setters and the C object (decision 215). Not built: the ISO 3-letter codes and lists. Differences (known-differences.md): "yes" as true, RFC 5646's extended language subtags. |
| `displayoptions_test.cpp` | the DisplayOptions object | Not applicable: an API object of ICU4C. |
| `ulistfmttest.c`, `listformattertest.cpp` | ListFormatter | Not applicable: list formatting is not one of the components (the list patterns that mixed units use are compared in the units component). |
| `ucsdetst.c`, `csdetest.cpp` | charset detection (CharsetDetector) | Not applicable: the converters component converts; it does not detect charsets. |
| `cconvtst.c` | the list of the converter tests | Not applicable: it only registers the tests of the other files. |
| `nmfmtrt.cpp`, `itrbnfp.cpp`, `itrbnfrt.cpp` | number formats and rule-based formats, formatted and parsed back | Not applicable: parsing. |
| `datadrivennumberformattestsuite.cpp`, `numberformattesttuple.cpp` | helpers of `numfmtdatadriventest.cpp` | See that row. |
| `windttst.cpp`, `winnmtst.cpp` | the formats of Windows | Not applicable: Windows only. |
| `ccurrtst.c`, `currcoll.cpp` | the collation of currency symbols | Not applicable: collation. |

## ICU4X's calendar tests (the bar for date arithmetic, decision 102)

ICU4X 2.4.0, `components/calendar`. The tests are in `Tests/PortedTests/DateArithmeticTests.swift`; what they match is in `known-differences.md` (section Dates).

| File | Status |
|---|---|
| `src/tests/arithmetic.rs` and its 51 snapshots (`test_arithmetic`, `date_add_snapshot`, `test_date_until_snapshot`) | **ported**, all 17 calendars: 146,759 + 204 + 8,228 cases from the snapshots (`Verification/icu4x_arithmetic_cases.py`); the same but 226 named cases (Chinese and Korean before year 72) |
| `tests/arithmetic.rs` | **ported**: `test_arithmetic_cases`, `test_hebrew`, `test_gregory_leap_addition`, `test_tricky_leap_months` |
| `src/tests/continuity_test.rs` | **ported**, all 17 tests |
| `src/tests/extended_year.rs` | **ported** (`ICU4XConstructorTests.extended_year`) |
| `src/tests/constructor_roundtrip.rs` | **ported in part**: from the extended year and from the era year (tests 1, 4, 5). Not there: a month as text or as an ordinal, which PlainDate does not take |
| `src/tests/exhaustive.rs` | `check_from_fields` **ported** with every 211th year (ICU4X runs it only by hand); `check_round_trip` (every day of ICU4X's range) is covered by sampling in `PlainDateFieldsRoundTripTests` |
| `src/tests/extrema.rs` | **ported in part**: `check_ecma_extrema` (not the Chinese and Korean calendars: checked with the ICU4X oracle on 2026-12-07, overnight T28: icu4s trapped on single days far from the present (the `assert` of decision 107 in debug; in release a day between two years, fixed 2026-12-09: no release trap since), at the ends of ECMAScript's range and as near as 10,000,000 days inside them, about the year 248,000; none in the years −5000 to 10000, 782,664 days sampled; there ICU4X approximates the years, so the days differ too), `check_generous_duration`. Not applicable: the checks of the exact border of ICU4X's own range (icu4s's range is its own) |
| `src/tests/month.rs` | not applicable: month codes as text ("M05L") |
| `src/tests/not_enough_fields.rs` | not applicable: dates from partial fields or ordinal months |
| `tests/reference_year.rs` | not applicable: month-day values (Temporal's PlainMonthDay) |
| `tests/reingold.rs` | not applicable: a comparison with another Rust library |

## ICU4X's tests of the decimal number and the field sets (decisions 108, 109)

| ICU4X file | Status |
|---|---|
| `utils/fixed_decimal/src/decimal.rs`, `signed_decimal.rs`: `test_pad`, `test_set_max_position`, `test_rounding`, `test_rounding_increment` | **ported** (`DecimalNumberTests.icu4xCases`, 429 cases taken out by `Verification/icu4x_decimal_cases.py`); the cases at the limits of `i16` positions are not applicable (a position of DecimalNumber is an `Int`) |
| the same files: `test_from_str`, `test_sign_display`, `test_float` | **ported** (`DecimalNumberTests`: the cases of the text and of the signs as written; the doubles with each precision) |
| `components/datetime/src/options/mod.rs`: the examples of Length, Alignment, YearStyle, TimePrecision, SubsecondDigits | **ported** (`DateTimeFormatterTests`); YearStyle's NoEra is not in the library |

### The ICU4X oracle (overnight T28, decision 235)

`Scripts/verify-icu4c.sh icu4x` runs ICU4X 2.4.0 itself (`Verification/oracle-icu4x`, built by
`Scripts/build-icu4x-oracle.sh` into `work/`) where ICU4X is the bar: date arithmetic on the 40,000 cases of the
calendararithmetic component (all the same), every day of the Chinese and Korean calendars of 1645–2100 (the same from
1921; before, ICU4X's tables, known), 50,000 random numbers through DecimalNumber's operations (all the same, after 2
fixes), and the patterns of the field sets in every locale (91% the same skeleton; the rest the data of each side).
Since 2026-12-09 the field sets with a zone too: their patterns (the zone alone: all 9,990 the same) and their texts
(12,987: 9,790 the same; 2,150 differ only in the zone's text: names of the data 1,185, the form of an offset 510,
ICU4X's fallback for a specific name that a locale lacks, root's "{0} (+0)", 455; the rest the patterns' or data's).

