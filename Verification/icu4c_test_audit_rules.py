# The hand classification of the audit of ICU4C's tests (Verification/icu4c_test_audit.py).
# Run the audit with no manual file, then this with that output: it writes Verification/icu4c-test-audit-manual.tsv,
# for the tests that the script could not match. Then run the audit again.
# The hand classification of the audit: for each ICU4C file, (regex on the function name, status, reason), first match wins.
# Writes Verification/icu4c-test-audit-manual.tsv for the functions that the script left open.
import os, re, sys
D76 = "not applicable", "by design (decision 102): ICU4C's mutable Calendar object (set fields, add, roll, limits, lenient fields); PlainDate is a value with ICU4X's arithmetic (added, until), tested with ICU4X's tests"
PARSE = "waiting", "parsing (not planned yet; your decision)"
# Number and date parsing are built (decisions 219, 228, 229; overnight T21, T22): what is left of their tests is porting work.
DATEPARSE = "missing", "strict date parsing is built (decision 229): its strict parts are portable, its lenient parts not applicable (decisions 102, 219)"
NUMPARSE = "missing", "strict number parsing is built (decision 228): its strict parts are portable, its lenient parts not applicable (decision 219)"
R = {}
R["caltest.cpp"] = [
 (r"TestBasicConversion\w+", "cases", "CalendarBasicConversionTests.TestBasicConversion: the 23 fields of each calendar (Tests/Golden/caltest-basic-conversion.tsv)"),
 (r"TestDebug$", "not applicable", "it checks ICU4C's own test framework (the udbg enum tables)"),
 (r"TestSerialize337$", "not applicable", "Java serialization; the body does nothing in ICU4C"),
 (r"TestTimeStamp$", "not applicable", "a timing loop of Calendar::getTime"),
 (r"Test3785$", "missing", "date format en@calendar=islamic with a pattern, 2 instants: portable"),
 (r"TestWeekData$", "missing", "first day and minimal days of 6 locale pairs are portable; the weekend types (getDayOfWeekType) need data icu4s does not have"),
 (r"TestChineseCalendarMapping$", "missing", "Gregorian date to Chinese fields from a table: portable (the instant from the Gregorian date)"),
 (r"TestTimeZoneInLocale$", "not applicable", "the default time zone of a Calendar object from the locale's tz keyword"),
 (r"TestClonesUnique908|TestCloneLocale|Test6703$", "not applicable", "Calendar objects: clone, getLocale, createInstance"),
 (r".*", *D76),
]
LOC = "waiting", "a public locale type (open): Locale's parts, keywords, likely subtags, canonical forms, BCP 47 tags"
NA_OBJ = "not applicable", "the C++ object API of ICU4C (clone, equality, hash, move, registration, iterators)"
# Question 25 (decisions 214–216, 2026-12-06): the public Locale (module Locales) and its transforms (LocaleTransforms).
D214 = "not applicable", "by design (decision 214): ICU's form of an identifier (\"de_DE@calendar=...\", POSIX names, legacy keyword names, ICU4C's lenient forLanguageTag and getName); icu4s reads BCP 47 only (its reading: LocaleValueTests with ICU4X's fixtures)"
D215SET = "not applicable", "by design (decision 215): Locale is a value; ICU4C's setters (setKeywordValue, setUnicodeKeywordValue), the C ULocale object and their memory bugs"
D215BUILD = "not applicable", "by design (decision 215): ICU4C's LocaleBuilder object (steps, clear, remove, setLocale, the default locale); the checks of each part are ported as Locale's validating initializers (LocaleBuilderTests)"
D215MATCH = "not applicable", "by design (decision 215): no locale matcher (ICU4X has none; no app asked for one)"
ISO3 = "not built", "the 3-letter ISO codes of a locale and ICU4C's lists of ISO codes (getISO3Language, getISO3Country, getISOLanguages): no such API or data in icu4s"
R["calregts.cpp"] = [
 (r"test4106136|TestMalaysianInstance", "not applicable", "Calendar::createInstance for each available locale; nothing formats or reads fields"),
 (r".*", *D76),
]
R["loctest.cpp"] = [
 (r"TestThaiCurrencyFormat|Test4105828", "missing", "a number format of the locale (th currency, zh percent): portable"),
 (r"Test4139940", "missing", "a date format with a locale's full pattern: portable"),
 (r"Test4143951", "missing", "the first day of the week of ru: portable (week data)"),
 (r"TestEuroSupport|TestSierraLeoneCurrency21997|TestCurrencyByDate", "not built", "the currency of a region (ucurr_forLocale, ucurr_forLocaleAndDate): icu4s has no currency-by-region data yet"),
 (r"TestIsRightToLeft", "not built", "the direction of a locale's script: icu4s has no such data yet"),
 (r"TestGetLocale|TestDataDirectory|TestBug13554|TestMoveAssign|TestMoveCtor|TestRangeIterator|TestPointerConvertingIterator|TestTagConvertingIterator|TestCapturingTagConvertingIterator|TestSetIsBogus|TestSimpleObjectStuff|TestParallelAPIValues|TestGetAvailableLocales|TestBug11421|TestKnownCanonicalizedListCorrect|TestSetKeywordValueImp", *NA_OBJ),
 (r"TestSetKeywordValue\w*|TestSetUnicodeKeywordValue\w*|TestLongLocaleSetKeyword\w*|TestLeak21419|TestNullDereferenceWrite21597|TestPayload|TestUndCAPI", *D215SET),
 (r"TestISO3Fallback|TestGetLangsAndCountries|TestUninstalledISO3Names|Test20639_DeprecatesISO3Language|Test4147315|Test4147317|Test4147552|TestSimpleResourceInfo", *ISO3),
 (r".*", *D214),
]

D43 = "waiting", "decision 43: the getters and setters of DecimalFormat are in the library but not public"
SYMS = "not built", "symbols that the code sets (DecimalFormatSymbols setters, custom symbols): icu4s takes symbols only from the data"
FPOS = "not built", "field positions (FieldPosition, FieldPositionIterator): icu4s gives the text only"
TOPAT = "not built", "writing a pattern back (toPattern, applyLocalizedPattern): icu4s reads patterns, it does not write them"
EMPTY = "not applicable", "the body is empty or commented out in ICU4C"
R["numfmtst.cpp"] = [
 (r"TestComplexCurrency|TestDigitList|TestCoverage|TestSpaceParsing|TestFormattableSize|TestDoubleLimit11439", *EMPTY),
 (r"Test20961_CurrencyPluralPattern", *TOPAT),
 (r"Test20186_SpacesAroundSemicolon|Test13777_ParseLongNameNonCurrencyMode|TestCurrencyFractionDigits|Test11035_FormatCurrencyAmount|Test13731_DefaultCurrency|Test13850_EmptyStringCurrency|TestFormatFastpaths", "missing", "its format part is portable (expect2 also parses back; the parse part waits for parsing)"),
 (r"TestParse|TestWhiteSpaceParsing|TestCurrencyFormatForMixParsing|TestMismatchedCurrencyFormatFail|TestDecimalFormatCurrencyParse|TestCurrencyParsing|TestParseCurrencyInUCurr|TestDecimalFormatParse7E|TestExponentParse|TestLenientParse|TestCompatibleCurrencies|TestParseNegativeWithFaLocale|TestParseNegativeWithAlternateMinusSign|TestParseSignsAndMarks|Test11739_ParseLongCurrency|Test13737_ParseScientificStrict|Test13391_chakmaParsing|Test11735_ExceptionIssue|TestParsePercentRegression|TestParseNaN|TestParseCaseSensitive|TestParseNoExponent|Test20073_StrictPercentParseErrorIndex|Test13148_ParseGroupingSeparators|Test12753_PatternDecimalPoint|Test22303_PatternDecimalPoint_InfNaN|Test13804_EmptyStringsWhenParsing|Test20037_ScientificIntegerOverflow|Test13840_ParseLongStringCrash|Test13734_StrictFlexibleWhitespace|Test13733_StrictAndLenient|Test21232_ParseTimeout|TestParseCurrencyLongLocale|TestCases", *NUMPARSE),
 (r"TestScientific|TestSurrogateSupport|TestSymbolsWithBadLocale|TestAdoptDecimalFormatSymbols|TestLocalizedPatternSymbolCoverage|TestMultiCurrencySign|TestCustomCurrencySignAndSeparator|Test11897_LocalizedPatternSeparator|Test11839|Test10354|Test9087|Test20956_MonetarySymbolGetters", *SYMS),
 (r"TestFormatAttributes|TestFieldPositionIterator|Test11868|Test11475_signRecognition|Test13763_FieldPositionIteratorOffset", *FPOS),
 (r"TestToPatternScientific11648|Test11649_toPatternWithMultiCurrency|Test11648_ExpDecFormatMalPattern|Test11649_DecFmtCurrencies|Test20348_CurrencyPrefixOverride", *TOPAT),
 (r"TestRegCurrency", "not applicable", "registering currencies at run time (ucurr_register)"),
 (r"TestCurrencyAmount|TestUFormattable|TestEquality|Test11646_Equality|Test11645_ApplyPatternEquality|Test12567|TestHostClone|TestCurrencyUnit|Test11626_CustomizeCurrencyPluralInfo|Test21134_ToNumberFormatter|TestBenchmark|Test13327_numberingSystemBufferOverflow", *NA_OBJ),
 (r"TestHost", "not applicable", "the formats of the host (Windows) through NumberFormat::createInstance"),
 (r"TestAvailableNumberingSystems", "not built", "the list of numbering systems (NumberingSystem::getAvailableNames)"),
 (r".*", *D43),
]

NOEXP = "not applicable", "no expected text: the test only logs, or checks that nothing crashes in C++"
R["dtfmttst.cpp"] = [
 (r"TestLongLocale|TestDFSCreateForLocaleNonGregorianLocale|TestDFSCreateForLocaleWithCalendarInLocale", "covered", "DateFormatTests (testBogusLocaleAndLongLocale, testDFSCreateForLocale)"),
 (r"TestChineseCalendar23043", "known difference", "ICU4C's error beyond the Chinese year 70024 (known-differences.md)"),
 (r"TestRelativeOther", *EMPTY),
 (r"TestRelativeError", "not built", "a relative style for the time part: icu4s's relative styles are for the date"),
 (r"TestTimeZoneInLocale", "not applicable", "the zone from the locale's tz keyword: in icu4s the zone is an argument (decision 71)"),
 (r"TestNumberFormatOverride", "not built", "a number format object per field set by code (adoptNumberFormat); icu4s has the numbering-system form of it"),
 (r"TestFieldPosition|Test20741_ABFields", *FPOS),
 (r"Test22023_UTCWithMinusZero", "missing", "formats -1e-9 ms with 'h a' in UTC (checks only that it works): portable"),
 (r"TestEquals|TestHost|TestHostClone|TestHebrewClone|TestDateFormatSymbolsClone|TestAdoptCalendarLeak|TestInvalidStyles", *NA_OBJ),
 (r".*", *DATEPARSE),
]
R["numrgts.cpp"] = [
 (r"Test4059870|Test4095713|Test4092561|Test4052223|Test4106662|Test4114639|Test4108738|Test4145457|Test4162198|Test4162852|Test4167494|Test4170798|Test4216742|TestJ691|Test8199|Test9109|Test9780", *NUMPARSE),
 (r"Test4092480|Test4069754|Test4087251|Test4093610|Test4099404|Test4176114|Test4147295", *TOPAT),
 (r"Test4087245|Test4122840|Test4212072|Test4087244", *SYMS),
 (r"Test4062486", *FPOS),
 (r"Test4075713|Test4074620|Test4066646|Test4083018|Test4101481|Test4061302|Test4110936|Test9677", *NA_OBJ),
 (r"Test4088503|Test4090504|Test4098741|Test4106664|Test10361", *NOEXP),
 (r".*", "?", "?"),
]

NA_C = "not applicable", "C-only behaviour: buffer sizes and termination, C warnings and error codes, the process's default locale, the data directory"
R["cloctst.c"] = [
 (r"TestVariantParsing|TestBadLocaleIDs|TestBug21449InfiniteLoop|TestUldnNameVariants", "missing", "display names of a locale (variants, odd identifiers, name variants): portable with LocaleNames"),
 (r"TestLocDataWithRgTag", "not built", "the measurement system of a locale (ulocdata_getMeasurementSystem): in the unit preferences, with no API of its own"),
 (r"TestNonexistentLanguageExemplars|TestLocDataErrorCodeChaining|TestLanguageExemplarsFallbacks|TestEnglishExemplarCharacters", "not built", "exemplar characters (ulocdata): icu4s has no such data yet"),
 (r"TestOrientation|TestIsRightToLeft", "not built", "the direction of a locale's script: icu4s has no such data yet"),
 (r"TestCollation", "not built", "collation (not in icu4s)"),
 (r"TestUResourceBundle|TestULocale", "not applicable", "ICU4C's resource bundles (ures_*): icu4s has its own data format"),
 (r"TestNullDefault|TestCDefaultLocale|TestDataDirectory|TestUnicodeDefines|Test21157CorrectTerminating|TestTrailingNull|TestUsingDefaultWarning|TestCanonicalizationBuffer|TestKeywordSetError|TestBug23031VaPosix\w*|TestCanonicalization21749StackUseAfterScope|TestBug20370", *NA_C),
 (r"TestGetAvailableLocales|TestGetAvailableLocalesByType|TestGetLocale", "not applicable", "the locales installed with ICU4C's data; in icu4s the list depends on the app's cut"),
 (r"TestObsoleteNames|TestISOFunctions|TestISO3Fallback|TestUninstalledISO3Names|TestSimpleResourceInfo", *ISO3),
 (r"TestAcceptLanguage", *D215MATCH),
 (r"TestGetLocaleForLCID", "not applicable", "Windows LCIDs (uloc_getLocaleForLCID): not part of icu4s"),
 (r"TestCalendar|TestDateFormat", "not applicable", "every locale of ICU4C's resource index (res_index) opened as a calendar and a date format: ICU4C's installed data; icu4s's locales depend on the app's cut"),
 (r".*", *D214),
]
for f in ("ulocbuildertst.c", "localebuildertest.cpp"): R[f] = [(r".*", *D215BUILD)]
R["ulocaletst.c"] = [(r".*", *D215SET)]
R["localematchertest.cpp"] = [(r".*", *D215MATCH)]
LIST = "not built", "list formatting (ListFormatter): not one of the components yet (only the unit list patterns are in the data)"
R["listformattertest.cpp"] = [(r".*", *LIST)]
R["ulistfmttest.c"] = [(r".*", *LIST)]
RBNF = "waiting", "spelled-out numbers (RuleBasedNumberFormat spellout, ordinals, durations): your decision"
for f in ("itrbnf.cpp", "itrbnfrt.cpp", "itrbnfp.cpp"): R[f] = [(r".*", *RBNF)]
R["tzrulets.cpp"] = [(r".*", "not built", "time zone rule objects (TimeZoneRule, RuleBasedTimeZone, VTimeZone): icu4s has the rules as data, with no object API")]
R["plurfmts.cpp"] = [(r".*", "not built", "message formatting (PluralFormat): not one of the components yet")]
R["pluralmaptest.cpp"] = [(r".*", "not applicable", "PluralMap, an internal class of ICU4C")]
R["displayoptions_test.cpp"] = [(r".*", *NA_OBJ)]
R["ucsdetst.c"] = [(r".*", "not built", "charset detection (a separate ICU component)")]
R["scientificnumberformattertest.cpp"] = [(r".*", "waiting", "decision 97: ScientificNumberFormatter")]
R["numbertest_parse.cpp"] = [(r".*", *NUMPARSE)]
R["cgendtst.c"] = [(r".*", "not built", "GenderInfo (the gender of a list of persons): not one of the components")]
R["ccurrtst.c"] = [(r".*", "not built", "collation of currency symbols (collation is not in icu4s)")]

R["measfmttest.cpp"] = [
 (r"TestCompatible\d+", "not applicable", "the list of MeasureUnit factory functions of each ICU release (C++ API compatibility); the units are data in icu4s"),
 (r"TestGetAvailable", "not built", "the list of units by type (MeasureUnit::getAvailable): the units are in the data, with no API to list them"),
 (r"TestFieldPosition\w*", *FPOS),
 (r".*", *NA_OBJ),
]
R["cnumtst.c"] = [
 (r"TestSpelloutNumberParse|TestRBNFFormat|TestRBNFRounding|TestCloneWithRBNF|TestChangingRuleset|TestDuration", *RBNF),
 (r"TestCurrFmtNegSameAsPositive|TestNonExistentCurrency", *SYMS),
 (r"TestFormatForFields", *FPOS),
 (r"TestUNumberingSystem", "not built", "NumberingSystem as an object (radix, description, algorithmic or not): icu4s has the systems as data"),
 (r"TestTextAttributeCrash|Test12052_NullPointer", *NA_C),
 (r"TestIgnorePadding", *TOPAT),
 (r".*", *NUMPARSE),
]

TZOBJ = "not built", "time zone objects with rules of their own (SimpleTimeZone, setStartRule, custom zones): icu4s has zones only from the data"
TZIDS = "not built", "the identifier API of time zones (lists by region, canonical and equivalent IDs, regions, Windows IDs)"
R["incaltst.cpp"] = [
 (r"TestTypes", "missing", "the calendar of a locale (with ca and the region): portable in part with the preferred-calendar function (decision 83); the th_TH_TRADITIONAL cases are old forms"),
 (r"TestJapanese3860", *DATEPARSE),
 (r".*", *D76),
]
R["dtfmrgts.cpp"] = [
 (r"Test4100302", "not applicable", "Java serialization"),
 (r"Test4071441", *NA_OBJ),
 (r"TestT10858", "not built", "a TimeZoneFormat object with a GMT pattern set by code"),
 (r".*", *DATEPARSE),
]
R["tztest.cpp"] = [
 (r"TestGenericAPI|TestRuleAPI|TestDSTSavings|TestAlternateRules|TestFebruary|TestCustomParse|TestGMTMinus24ICU22526", *TZOBJ),
 (r"TestDisplayNamesMeta|TestAliasedNames|TestDisplayName", "not built", "TimeZone::getDisplayName: the same names are covered through the pattern letters z, v, V"),
 (r".*", *TZIDS),
]

R["plurults.cpp"] = [
 (r"testGetUniqueKeywordValue", *EMPTY),
 (r"testDoubleValue|testLongValue|testAvailableLocales", "not applicable", "ICU4C's FixedDecimal class, and the list of locales of ICU4C's data"),
 (r"testGetSamples|testGetDecimalQuantitySamples|testGetOrAddSamplesFromString\w*|testSamplesWith\w+|testGetAllKeywordValues", "not built", "the samples of the plural rules (getSamples, getAllKeywordValues): icu4s does not keep the samples"),
 (r".*", "not built", "PluralRules::createRules: rules from the caller's text, with keywords of their own (a, s, r) and syntax errors; icu4s reads only CLDR's rules, and skips a rule that it cannot read"),
]
R["ccaltst.c"] = [
 (r"TestWeekend", "not built", "the weekend days (ucal_getDayOfWeekType): icu4s has no weekend data yet"),
 (r"TestGetWindowsTimeZoneID|TestGetTimeZoneIDByWindowsID|TestGetIanaTimeZoneID", *TZIDS),
 (r"TestGetTZTransition", "not built", "the transitions of a zone as API (the rules are in the data)"),
 (r"TestUcalOpenBufferRead", *NA_C),
 (r".*", *D76),
]
R["numbertest_api.cpp"] = [
 (r"symbolsOverride", *EMPTY),
 (r"unitSkeletons", "not built", "writing a skeleton back (its normal form, toSkeleton)"),
 (r"unitLocaleTags|testIssue22378|formatUnitsAliases|formatArbitraryConstant|TestPortionFormat|unitNotConvertible|unitUsageErrorCodes", "missing", "units by identifier, the keyword mu, and the errors of units that do not convert: portable"),
 (r"unitInflections|unitNounClass", "not built", "the grammatical case of unit names as a setting (unitDisplayCase) and the noun class of the output (getNounClass); the data has the forms, the API does not"),
 (r".*", *NA_OBJ),
]
R["tzregts.cpp"] = [
 (r"Test4052967|Test4073215|Test4151429|Test4096952", *EMPTY),
 (r"Test4109314", *D76),
 (r"Test4151406", *TZIDS),
 (r".*", *TZOBJ),
]

OUTBUF = "not applicable", "the size of the output buffer (C memory); icu4s returns the whole output"
R["numbertest_decimalquantity.cpp"] = [
 (r"testDecimalQuantityBehaviorStandalone|testSwitchStorage|testCopyMove|testAppend|testDecNumAllocationFailure", "not applicable", "the storage of ICU4C's DecimalQuantity (bytes or a long, decNumber allocation); icu4s stores the number another way"),
 (r".*", "not applicable", "the API of ICU4C's DecimalQuantity class (fitsInLong, toPlainString, isExplicitExactDouble, toExponentString); the decimal number of icu4s is another implementation with no such API, and its results are in the texts compared with ICU4C"),
]
R["cdattst.c"] = [
 (r"TestOverrideNumberFormat", "not built", "a number format object per field set by code (udat_setNumberFormatForField)"),
 (r"TestFormatForFields", *FPOS),
 (r"TestMapDateToCalFields|TestRelativeCrash|TestLocaleNameCrash|TestInvalidStyles", *NA_C),
 (r".*", *DATEPARSE),
]
R["ccapitst.c"] = [
 (r"TestJ932", "covered", "ConverterAPITests (its bug1-bug3 parts)"),
 (r"TestToUCountPending|TestFromUCountPending", "waiting", "decision 62: the pending counts of a converter"),
 (r".*", "not applicable", "C-only converter API: the cache, the default converter of the process, safeClone into caller memory, null and bad arguments"),
]
R["numbertest_range.cpp"] = [
 (r"testDifferentFormatters|test22288_DifferentStartEndSettings", "not built", "two different formatters for the two ends of a range"),
 (r"test23539_LargeRangeError", "missing", "an error for a range of numbers with 220 million digits: portable"),
 (r"testFieldPositions", *FPOS),
 (r".*", *NA_OBJ),
]
R["tzfmttst.cpp"] = [
 (r"TestFormatTZDBNames|TestFormatTZDBNamesAllZoneCoverage|Test22614GetMetaZoneNamesNotCrash", "not built", "the TZDB abbreviations (TimeZoneNames::createTZDBInstance)"),
 (r"TestAdoptDefaultThreadSafe", "not applicable", "the default time zone of the process"),
 (r".*", *DATEPARSE),
]
R["cdtrgtst.c"] = [(r".*", *DATEPARSE)]
R["nccbtst.c"] = [
 (r"TestCallBackFailure", *NA_C),
 (r".*", "cases", "CallbackTests: the cases of the functions it calls (Tests/Golden/c-callback-cases.tsv)"),
]
R["nucnvtst.c"] = [
 (r"TestInBufSizes", "cases", "ConverterCTests: the cases of TestNewConvertWithBufferSizes (Tests/Golden/c-test-cases.tsv), whole and in pieces"),
 (r"TestOutBufSizes", *OUTBUF),
 (r"TestJitterbug981", "not built", "collation (not in icu4s)"),
 (r"TestRoundTrippingAllUTF", "covered", "Scripts/verify-icu4c.sh converters (icu4s-verify full-roundtrip: 57.8 million texts)"),
 (r".*", "?", "?"),
]

D84 = "waiting", "decision 84: the public API of the pattern generator (skeletons, field names, date-time patterns, adding patterns)"
INTERNAL = "not applicable", "internal classes of ICU4C's formatter (affixes, modifiers, double conversion); their effect is in the texts compared with ICU4C"
SKEL = "not built", "writing a skeleton back (its normal form, toSkeleton)"
R["dtifmtts.cpp"] = [
 (r"testFormatUserDII|testSetIntervalPatternNoSideEffect", "not built", "interval patterns set by code (DateIntervalInfo)"),
 (r"testFormattedDateInterval|testTicket20710_FieldIdentity", *FPOS),
 (r".*", *NA_OBJ),
]
R["dtptngts.cpp"] = [
 (r"testFallbackWithDefaultRootLocale|testGetDefaultHourCycle_OnEmptyInstance", "not applicable", "the default locale of the process, an empty generator object"),
 (r".*", *D84),
]
R["udatpg_test.c"] = [
 (r"TestOpenClose|TestGetDefaultHourCycleOnEmptyInstance", *NA_OBJ),
 (r".*", *D84),
]
for f in ("numbertest_affixutils.cpp", "numbertest_modifiers.cpp", "numbertest_patternmodifier.cpp", "numbertest_doubleconversion.cpp"): R[f] = [(r".*", *INTERNAL)]
SNF = "not built", "SimpleNumberFormatter (ICU's small number formatter for integers): not in icu4s"
R["numbertest_simple.cpp"] = [(r".*", *SNF)]
R["tsdtfmsy.cpp"] = [
 (r"TestGetSetSpecificItems", "not built", "date symbols set by code (DateFormatSymbols setters)"),
 (r".*", *NOEXP),
]
R["currtest.c"] = [
 (r"TestEnumList\w*", "not built", "the list of currency codes (ucurr_openISOCurrencies)"),
 (r"TestNumericCode", "not built", "the numeric codes of ISO 4217: not in the data"),
 (r".*", *NUMPARSE),
]
R["unumberformattertst.c"] = [
 (r"TestSimpleNumberFormatter\w+", *SNF),
 (r"TestSkeletonFormatToFields", *FPOS),
 (r".*", *NA_C),
]
R["calcasts.cpp"] = [(r".*", "cases", "CalendarCaseTests: the Julian dates of its tables (Verification/calcasts_cases.py)")]
R["reldatefmttest.cpp"] = [
 (r"TestRBNF", *RBNF),
 (r"TestFields", *FPOS),
 (r".*", *NA_OBJ),
]
R["cdtdptst.c"] = [
 (r"TestBooleanAttributes", *NA_C),
 (r".*", *DATEPARSE),
]
R["numbertest_skeletons.cpp"] = [
 (r"defaultTokens|perUnitToSkeleton", *SKEL),
 (r".*", "missing", "a skeleton formatted in a locale: portable"),
]

R["compactdecimalformattest.cpp"] = [(r"TestFieldPosition", *FPOS), (r".*", *EMPTY)]
R["dtfmtrtts.cpp"] = [(r".*", *DATEPARSE)]
R["miscdtfm.cpp"] = [(r"test4099975", "not built", "date symbols set by code (DateFormatSymbols setters)"), (r".*", *DATEPARSE)]
R["numbertest_patternstring.cpp"] = [(r".*", *TOPAT)]
R["numfmtdatadriventest.cpp"] = [
 (r"TestDataDrivenICU4C", "covered", "NumberDataDrivenTests runs the formatting cases of numberformattestspecification.txt (381); its parse cases wait for parsing"),
 (r".*", "not applicable", "a helper of ICU4C's test framework (NumberFormatTestTuple)"),
]
R["units_test.cpp"] = [
 (r"testUnitConstantFreshness", "not applicable", "it checks ICU4C's constants in code against its own data file"),
 (r".*", "not built", "units with a constant denominator as an operation (withConstantDenominator)"),
]
R["cnmdptst.c"] = [(r"TestDoubleAttribute", *D43), (r".*", "not built", "the currency of a region or keyword as API (ucurr_forLocale, keyword values)")]
R["crelativedateformattest.c"] = [(r".*", *FPOS)]
R["unumberrangeformattertst.c"] = [(r".*", *NA_C)]
R["erarulestest.cpp"] = [(r".*", "not applicable", "EraRules, an internal class of ICU4C (the eras themselves are compared through the formats)")]
R["tufmtts.cpp"] = [(r".*", *NA_OBJ)]
R["cdateintervalformattest.c"] = [(r".*", *FPOS)]
R["ncnvtst.c"] = [(r".*", "cases", "ConverterErrorTests: the cases of TestWithBufferSize, which it calls (Tests/Golden/c-ncnvtst-cases.tsv)")]

R["units_router_test.cpp"] = [(r".*", *EMPTY)]
R["plurults.cpp"].insert(0, (r"testFixedDecimal", "not applicable", "ICU4C's FixedDecimal class"))
R["numfmtst.cpp"].insert(0, (r"TestAPI", *NA_OBJ))
R["numfmtst.cpp"].insert(0, (r"TestDecimal", "missing", "mostly Formattable (not applicable); its last part formats decimal strings with a pattern: portable"))
# Rows that the script matched by a mention in a sentence that says the test is not there.
R["nmfmtrt.cpp"] = [(r".*", *NUMPARSE)]
FORCE = {
 ("ucnvseltst.c", "TestUPropsVector"): ("not applicable", "UPropsVectors, an internal structure of ICU4C"),
 ("unumberformattertst.c", "TestFormattedValue"): FPOS,
 ("unumberrangeformattertst.c", "TestFormattedValue"): FPOS,
}

if __name__ == "__main__":
    audit = sys.argv[1]
    rows = [l.split("\t") for l in open(audit, encoding="utf-8").read().split("\n")[1:] if l]
    out = ["# file\tfunction\tstatus\treason (by hand, 2026-11-19; see Verification/icu4c_test_audit.py)"]
    for suite, file, function, status, evidence in rows:
        if (file, function) in FORCE:
            out.append("\t".join((file, function) + FORCE[(file, function)])); continue
        if status or file not in R: continue
        for pattern, st, reason in R[file]:
            if re.fullmatch(pattern, function):
                out.append("\t".join((file, function, st, reason))); break
    open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Verification/icu4c-test-audit-manual.tsv"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(len(out) - 1, "lines by hand")
