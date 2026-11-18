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
| `dtfmttst.cpp` | 6,187 | the date format: patterns, fields, styles, calendars, parsing | **ported in part**: 37 of its 100 tests, the half of each that formats (`Tests/ICU4STests/ICU4CDateFormatTests.swift`, and `testNonGregoFmtParse` in `ICU4CDataDrivenFormatTests.swift`). Scripts take the cases from the C++ file: the data tables (`TestGeneral`, `TestStandAloneMonths`, `TestStandAloneDays`, `TestShortDays`, `TestNarrowNames`, `TestEras`, `TestQuarters`, `TestGenericTime`, `TestGenericTimeZoneOrder`: 251 cases), the lists of checks (`TestAmPmMidnightNoon`, `TestFlexibleDayPeriod`, `TestDayPeriodWithLocales`, `TestMinuteSecondFieldsInOddPlaces`: 104 cases), `TestTimeZoneDisplayName` (669 cases), and `TestNonGregoFmtParse` (16 cases; ICU4C turns the fields of each date into a point in time). By hand: `TestPatterns`, `TestQuotePattern161`, `TestDateFormatZone146`, `TestLocaleDateFormat`, `TestFormattingLocaleTimeSeparator` (1 of 2 cases; the other has the keyword `numbers`), `Test6726`, `TestISOEra`, `TestCreateInstanceForSkeleton`, `TestCreateInstanceForSkeletonDefault`, `TestCreateInstanceForSkeletonWithCalendar`, `TestDFSCreateForLocaleNonGregorianLocale` and `TestDFSCreateForLocaleWithCalendarInLocale` (with the calendar named), `TestChangeCalendar`, `TestBogusLocale`, `TestLongLocale`, `TestPatternFromSkeleton`, `TestMonthPatterns`, `TestFormatsWithNumberSystems`, `TestHourCycle` (6 of 16 cases; the others have the keywords `rg` and `hc`), `TestAmPmLengths23114` (without the setters), `TestDayPeriodFallback`. `TestDayNames` (the day of the month as "1st"). **Open**: `TestContext` (capitalization), `TestRelative`, `TestRelativeClone`, `TestRelativeError`, `TestRelativeOther` (relative dates), `TestFormalChineseDate` (spelled-out numbers), `TestTimeZoneInLocale` and `TestHCInLocale` (keywords of a locale), `TestNumberFormatOverride`, `TestChineseCalendar23043` (an error for a date that is out of range), `TestWallyWedel`, `TestDateFormatCalendar`. **Not applicable** (parsing, setters, clones, field positions): the other 45 tests. |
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

### Number formatting

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): 133 number skeletons × 88 numbers × 960 identifiers (11,235,840 texts); the plural category of 255 numbers, cardinal and ordinal (489,600); the symbols and names of 308 currency codes (3,252,480); 71 number patterns and styles of `DecimalFormat` × 88 numbers × 960 identifiers (5,998,080). The known differences are in `known-differences.md`.

`icu4c/source/test/intltest` and `testdata`:

| File | Lines | What it tests | State |
|---|---|---|---|
| `numbertest_permutation.cpp` with `testdata/numberpermutationtest.txt` | 9,103 | 650 skeletons of 3 settings, 3 locales, 3 numbers | **ported**: `ICU4CNumberPermutationTests`. All 650 skeletons (5,850 texts) run and pass. |
| `numbertest_api.cpp` | 6,548 | the number formatter: every setting | **ported in part**: `ICU4CNumberFormatterApiTests`. A script takes from the C++ file the calls of `assertFormatDescending`, `assertFormatDescendingBig` and `assertFormatSingle` that have a skeleton: 1,069 numbers with their expected texts. Each is formatted with the skeleton and with its short form. 1,065 run and pass: `notationSimple`, `notationScientific`, `notationCompact`, `unitCurrency`, `unitPercent` (20 of 48), `roundingFraction`, `roundingFigures`, `roundingFractionFigures`, `roundingOther`, `grouping`, `integerWidth`, `symbols`, `sign`, `decimal`, `scale`, and the formatting cases of the field position tests. With units (steps U2 to U4): `unitMeasure` 57, `unitCompoundMeasure` 66, `unitArbitraryMeasureUnits` 15, `unitPercent` 48, `locale` 2, `unitUsage` 76, `unitUsageSkeletons` 5 of 9. Not done: 4 numbers with a usage in compact notation. Not taken by the script: 66 calls with no skeleton (custom symbols, settings that a skeleton cannot say) or with a locale or a number that is not a plain value. Open: the tests that are not such calls (`padding`, `signNearZero`, `signCoverage`, `percentParity`, `roundingIncrementRegressionTest`, `roundingPriorityCoverageTest`, `skeletonUserGuideExamples`, `formatTypes`, `toDecimalNumber`, `errors`, `validRanges`, and the API tests). |
| `numbertest_skeletons.cpp` | 625 | which skeletons are valid | **ported in part**: `ICU4CNumberSkeletonTests` has `validTokens` (all 101 skeletons are taken), `invalidTokens` (60), `unknownTokens`, `unexpectedTokens`, `duplicateValues`, `stemsRequiringOption` (without the place of the error), `flexibleSeparators`, `wildcardCharacters`, `longSkeletonCrash`. With units: `perUnitInArabic` (all 1,849 pairs; ICU4C leaves out the units of volume), `unitAliases`. Open: `defaultTokens` and `perUnitToSkeleton` (the normal form of a skeleton, which the library does not write), `measurementSystemOverride` (usage). |
| `numbertest_patternstring.cpp` | 151 | number patterns | **ported in part**: `ICU4CNumberPartsTests` has `testExceptionOnInvalid`, `testBug13117`, `testCurrencyDecimal` (the text). Open: `testLocalized` and `testToPatternSimple` (the library does not write patterns). |
| `numbertest_decimalquantity.cpp` | 1,094 | the decimal number of the formatter | **ported in part**: `ICU4CNumberPartsTests` has `testNickelRounding` (53 cases), `testHardDoubleConversion`, `testToDouble`, and the texts of `testScientificAndCompactSuppressedExponent` (36). Open: the tests of the storage and the API of ICU4C's `DecimalQuantity` (most are not applicable: the library has another storage). |
| `numbertest_affixutils.cpp`, `numbertest_patternmodifier.cpp`, `numbertest_modifiers.cpp` | 645 | internal parts of ICU4C's formatter | open: what they check is covered by the comparisons of whole texts; the classes do not exist in the library |
| `numbertest_range.cpp` | | ranges of numbers ("3–5") | open: no ranges yet |
| `numfmtdatadriventest.cpp` with `numberformattestspecification.txt` | 1,891 | data-driven cases of `DecimalFormat`: a pattern, the setters, a number, the text | **ported in part**: `ICU4CNumberDataDrivenTests` reads the file as ICU4C does and runs its formatting cases with the properties and setters of `DecimalFormat` (decision 43): 381 cases in 63 tests of the file pass: all of its formatting cases but the 5 that are marked in the file as cases that ICU4C does not pass. Open: the 573 cases of parsing, of writing a pattern (`toPattern`) and of plural forms. |
| `numbertest_parse.cpp` | 421 | parsing | open: the formatting cases need the styles and patterns of `DecimalFormat` (step N6) |
| `numfmtst.cpp` | 10,233 | `NumberFormat` and `DecimalFormat`: 154 tests | **ported in part**: `ICU4CNumberFormatTests` has the formatting of 29 tests, with the expected texts of the C++ file: `TestQuotes`, `TestPerMill`, `TestSecondaryGrouping`, `TestExponent`, `TestRounding487`, `TestInt64`, `TestPad`, `TestPatterns2`, `TestCurrencyObject`, `TestSignificantDigits`, `TestShowZero`, `TestNonpositiveMultiplier`, `TestMultiplierWithScale`, `Test10419RoundingWith0FractionDigits`, `TestRoundingScientific10542`, `TestZeroScientific10547`, `TestAccountingCurrency`, `TestCurrencyUsage`, `Test10727_RoundingZero`, `TestSignAlwaysShown`, `TestMinimumGroupingDigits`, `Test13055_PercentageRounding`, `Test11025_CurrencyPadding`, `Test20358_GroupingInPattern`, `Test20425_IntegerIncrement`, `Test20425_FractionWithIntegerIncrement`, `Test10997_FormatCurrency`, `Test21556_CurrencyAsDecimal`, `TestFastFormatInt32`. Not in them: parsing, writing a pattern (`toPattern`), the getters. Open: the other 125 tests. Most are parsing, symbols that the code sets (`DecimalFormatSymbols`), the API of ICU4C (clone, equality, field positions), rule-based formats, and the plural currency style. |
| `numrgts.cpp`, `dcfmapts.cpp`, `dcfmtest.cpp`, `numfmtspectest.cpp` | | regressions and API of `NumberFormat` and `DecimalFormat` | open |
| `compactdecimalformattest.cpp` | | compact notation through `CompactDecimalFormat` | open. Compact notation is covered in another way. |
| `plurults.cpp`, `plurfmts.cpp`, `pluralmaptest.cpp` | | the plural rules, plural format | open. The rules are covered in another way. |
| `numbertest_doubleconversion.cpp`, `numbertest_simple.cpp` | | helpers of ICU4C | not applicable |

### Units

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): the unit data of the pack with ICU4C's unit data files (1,373,271 values) and the conversion data with ICU4C's `units.txt` (1,106 values); every unit of CLDR in 3 widths with 14 numbers, and the names (10,281,600 texts); 40 compound units, old names and texts that are no units (1,612,800 texts); 38 skeletons with a mixed unit or a usage with 13 numbers (474,240 texts). The known differences are in `known-differences.md`.

| File | Lines | What it tests | State |
|---|---|---|---|
| `numbertest_api.cpp` (the unit tests) | | `unitMeasure`, `unitCompoundMeasure`, `unitArbitraryMeasureUnits`, `unitPercent`, `unitUsage` | see the row of the file above: all cases but 4 (a usage in compact notation) |
| `numbertest_skeletons.cpp` (the unit tests) | | unit stems of a skeleton | see the row of the file above |
| `measfmttest.cpp` | 7,872 | `MeasureFormat`, `MeasureUnit`: 59 tests | **ported in part**: `ICU4CMeasureUnitTests` has `TestIdentifiers` (54 identifiers and their one form, taken from the C++ file by a script), `TestInvalidIdentifiers` (42), `TestParseBuiltIns` (every unit of CLDR), `TestKilogramIdentifier`. Open: the tests of `MeasureFormat` (the older API: several measures in one text, numeric time "1:02:03", per-unit, display names, field positions), the 20 `TestCompatible…` tests (the list of unit constants of each ICU release: not applicable, the units are data), and the operations on units (`TestCompoundUnitOperations`, `TestPrefixes`, `TestIdentifierDetails`). |
| `units_test.cpp` | 1,410 | conversion of units | **ported**: `ICU4CUnitsTests` has `testConverterWithCLDRTests` (CLDR's `unitsTest.txt`: 237 conversions, there and back), `testUnitPreferencesWithCLDRTests` (CLDR's `unitPreferencesTest.txt`: 370 cases), `testExtractConvertibility` (20), `testUnitsConstantsDenomenator` (59), `testUnitsConstantsDenomenator_getIdentifier` (17), `testConverter` (83) - these 4 with cases that a script takes from the C++ file - and `testConversionInfo`, `testComplexUnitsConverter`, `testComplexUnitsConverterSorting`. Not ported: `testUnitConstantFreshness` (it checks ICU4C's constants against its own data file) and `testMeasureUnit_withConstantDenominator` (an operation on units that the library does not have). |
| `units_data_test.cpp` | 167 | the conversion data | **ported**: `testGetUnitCategory`, `testGetAllConversionRates`, `testGetPreferencesFor`. The data is also compared with ICU4C's `units.txt` by `Verification/units_conversion_icu_data.py`. |
| `units_router_test.cpp` | 33 | the router | not applicable: its one test is empty in ICU4C |

### Display names

Compared with ICU4C itself (`Scripts/verify-icu4c.sh`): the 4 kinds of names with ICU4C's data files `lang/*.txt`, `region/*.txt` and the context transforms of `locales/*.txt` (897,566 values, 2 only in ICU4C); `LocaleDisplayNames` for 2,726 codes and identifiers with 8 settings, and `uloc_getDisplayName` and its parts for 2,428 items, in 960 locales (23,258,880 names, 36 different: see `known-differences.md`).

| File | Lines | What it tests | State |
|---|---|---|---|
| `locnmtst.cpp` | 598 | `LocaleDisplayNames`: 16 tests | **ported**, all 16 (`ICU4CLocaleDisplayNamesTests`): `TestCreate`, `TestCreateDialect`, `TestWithKeywordsAndEverything`, `TestUldnOpen`, `TestUldnOpenDialect`, `TestUldnWithKeywordsAndEverything` (the same case as the test before it), `TestUldnComponents`, `TestRootEtc`, `TestCurrencyKeyword`, `TestUnknownCurrencyKeyword`, `TestUntranslatedKeywords`, `TestPrivateUse`, `TestUldnDisplayContext` (the 40 cases of the table, taken out by a script), `TestUldnWithGarbage`, `TestSubstituteHandling`, `TestNumericRegionID`. Not there: the default locale of the process (`uldn_open(nullptr)`), a script as a number (`UScriptCode`). |
| `loctest.cpp` (the display name tests) | | `Locale::getDisplayName` and its parts | **ported** (`ICU4CLocaleTestDisplayNames`): `TestDisplayNames` (the table: 8 locales in 4 languages, 160 names), `TestSimpleDisplayNames`. Not there: the names in the default locale of the process. The other tests of the file are about `Locale` itself (its parts, ISO codes, LCIDs, keywords, likely subtags, canonical forms): open, with the public type for a locale. |
| `cintltst/cloctst.c` (the display name tests) | | `uloc_getDisplayName` and its parts | **ported** (`ICU4CLocaleCTestDisplayNames`): `TestDisplayNames` (the table: 9 locales in 4 languages, 185 names), `TestGetDisplayScriptPreFlighting21160`, `TestDisplayNameBrackets` (20), `TestIllegalArgumentWhenNoDataWithNoSubstitute`, `TestSimpleDisplayNames`, `TestDisplayKeywords` (3), `TestDisplayKeywordValues` (12), `TestDisplayNameWarning`, `TestDisplayName` (12 pairs of an old and a new identifier in every locale). Not there: the sizes of buffers and the warnings of the C functions. |

### Converters

Compared with ICU4C itself (`Scripts/verify-icu4c.sh converters`): the tables of all 190 converters with a mapping table, made by the data build from ICU4C's mapping files, are byte for byte the .cnv files of ICU4C (5,121,628 bytes); the 20 converters with no data (UTF-8, CESU-8, ISO-8859-1, US-ASCII, UTF-16 and UTF-32 in all their forms, UTF-7, IMAP-mailbox-name, BOCU-1, SCSU): 767,826 conversions (to Unicode and from it; texts in many scripts, bytes that are not valid, surrogates with no partner, what ICU4C itself wrote and the same damaged; 9 or 12 callbacks; all at once with offsets, and in pieces), all the same. The 190 converters with a mapping table, from the full data, and 5 of them with the option swaplfnl: 6,802,890 conversions in the same way, all the same. The 36 converters with states (HZ; ISO-2022-JP 0 to 4, -KR 0 and 1, -CN 0 to 2; LMBCS 1 to 19, with locales; ISCII 0 to 8; compound text): 1,359,702 conversions, all the same. The Unicode sets (`ucnv_getUnicodeSet`, roundtrip and with fallbacks) of all of them, code points and strings: all the same. The names: the alias table of the data build is byte for byte ICU4C's `cnvalias.icu`; 7,284 names (each name of `convrtrs.txt` and forms of it) give the same canonical name, aliases, names in each standard and converter of `ucnv_open` with options, with none left out.

| File | Lines | What it tests | State |
|---|---|---|---|
| `intltest/convtest.cpp` with `testdata/conversion.txt` | 1,866 + 2,123 | data-driven: 299 cases (152 toUnicode, 118 fromUnicode, 29 getUnicodeSet) | **ported in part** (`ICU4CConversionTests`): `TestToUnicode`, `TestFromUnicode`, `TestGetUnicodeSet`: all 299 cases pass, with the input all at once (with offsets) and in pieces of 1, 3 and 7; a case opens its converter by its name in conversion.txt as ICU4C does, and ICU4C's test converters (`*test1` ...) are made from its test data by the port of makeconv (`Tests/Golden/icu4c-test-converters.tsv`). The cases are taken out of `conversion.txt` by a script. Not there: `ucnv_getNextUChar`, conversion from UTF-8 with a pivot (`ucnv_convertEx`), sizes of buffers; `TestGetUnicodeSet2`, `TestDefaultIgnorableCallback`, `TestUTF8ToUTF8Overflow` and the other tests of the file: open. |
| `cintltst/nucnvtst.c` | 5,638 | each converter | **ported** (`ICU4CConverterCTests`, `ICU4CConverterInfoTests`, `ICU4CConverterJitterbugTests`, `ICU4CLMBCSTests`): the cases of its helpers are taken out by scripts (`Verification/c_test_cases.py`: 43 of testConvertFromU/testConvertToU; `c_next_uchar_cases.py`: 56 of TestNextUChar/TestNextUCharError; `c_roundtrip_cases.py`: 17 round trips of TestConv, TestToAndFromUChars and the functions' own loops, with TestGetNextUChar2022 and the small source buffers); the other tests are ported by hand: TestConverterTypesAndStarters, TestAmbiguous, TestIsFixedWidth, TestSignatureDetection, TestLMBCS, TestICCRunout, TestJitterbug255/930/1293/2346/2411/6175, TestEBCDICUS4XML, TestJB5275, TestJB5275_1; TestRoundTrippingAllUTF (exhaustive) runs in `Scripts/verify-icu4c.sh converters`. All pass. Not there: the sizes of the output buffer (TestOutBufSizes, TestSmallTargetBuffer, parts of TestLMBCS and TestJitterbug930), preflighting, the reason given to a callback (TestJitterbug6175 checks the rest), TestJitterbug981 (collation rules). |
| `cintltst/ccapitst.c` | 3,892 | the API | open |
| `cintltst/ncnvtst.c` | 2,094 | errors, input in pieces | open |
| `cintltst/nccbtst.c` | 3,388 | callbacks | **ported** (`ICU4CCallbackTests`): the 142 cases of its helpers testConvertFromUnicode/testConvertToUnicode and their forms WithContext (TestSkip, TestStop, TestSub, TestSubWithValue, TestLegalAndOthers, TestSingleByte, TestEBCDIC_STATEFUL_Sub), taken out by `Verification/c_callback_cases.py`, with the helpers' rules (the stop callback's errors are allowed; an expected U+FFFE after the output is no output): all pass, all at once with offsets and in input pieces of one. Not there: the sizes of the output buffer; `TestCallBackFailure` (C's error codes on bad arguments). |
| `cintltst/ncnvfbts.c` | 754 | fallbacks | **ported** (`ICU4CConverterCTests.testFallbackHelpers`): the 49 cases of its helpers (TestConvertFallBackWithBufferSizes, with the list of SBCS codepages expanded), taken out by `Verification/c_test_cases.py`: all pass, all at once with offsets and in input pieces of 1 to 6. Not there: the sizes of the output buffer. |
| `cintltst/bocu1tst.c` | 1,042 | BOCU-1 | open |
| `cintltst/stdnmtst.c` | 309 | names of converters in standards | **ported**, all 3 (`ICU4CStandardNamesTests`): `TestStandardName`, `TestCanonicalName`, `TestStandardNames`. Not there: the names as UChar strings (`uenum_unext`) and `uenum_reset`, parts of ICU4C's API that the library does not have. |
| `cintltst/ucnvseltst.c` | 541 | selectors | open |
