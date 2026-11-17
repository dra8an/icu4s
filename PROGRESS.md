# Progress

The state of the unattended work that started on 2026-11-16. Read this first after any restart.
Rules of the run: `DECISIONS.md` gets every decision made without the user. Commit after each finished step. No push.

## Order of work

1. The repository (phase A)
2. Date formatting (phase B)
3. Number formatting
4. Units
5. Display names
6. Converters

## Phase A: the repository

- [x] A1. git repository with the experiments as they are
- [x] A2. The package at the root: library, C declarations, data build (Python), full data
- [x] A3. The app-side tool in Swift (`icu4s-data`): update, check, emit. Same bytes as the Python tool of experiment 08
- [x] A4. Tests: the format, the cut, the manifest, the library with the full data
- [x] A5. The comparison with ICU4C as a script, with its result checked in
- [x] A6. The example app and the SwiftPM plugin on the Swift tool
- [x] A7. README of the repository

## Phase B: date formatting

(planned when phase A is done)

## Log

- 2026-11-16 17:10. A1 to A3 done. The Swift tool writes the same bytes as the Python tool of experiment 08 (checked with diff on Examples/DemoApp).
- 2026-11-16 17:20. Phase A done. `swift test`: 25 tests pass. `Scripts/verify-icu4c.sh`: date names 2,685,423 of 2,685,627 the same, regions 144,255 with 0 different. `Scripts/check-example.sh`: 6 cases as expected, plugin on the Swift tool.

## Phase B: date formatting (plan of 2026-11-16)

Each step ends with tests and, where ICU4C has the function, a comparison for every locale.

- [x] B1. Kind `numbers`, first part: the default numbering system of each locale, and the digits of each system
- [x] B2. Kind `dates/patterns`: the date, time and date-time patterns of every calendar, with the fallbacks of root; the skeleton patterns (availableFormats) as data
- [x] B3. The Gregorian calendar from an instant; the pattern engine for the fields with no time zone; `ICUDateFormat`; against ICU4C: 4 date styles, medium and short time, in UTC, all locales
- [x] B4. The other day periods (noon, morning, ...): names and rules, for the pattern letters b and B
- [ ] B5. The other calendars, with the calendar code of `icu-swift`
- [ ] B6. Time zones: names (`zones/names`) and rules (`zones/rules`); full and long time styles
- [x] B7. Skeletons: the best pattern for a skeleton (the date-time pattern generator of ICU), hour cycles
- [ ] B8. The tests of ICU4C for date formatting, file by file, listed in `Verification/icu4c-tests.md`
- 2026-11-16 17:50. B1 to B4 done. Date formatting against ICU4C (Gregorian, 4 date styles, medium and short time, each pair, 16 points in time, all 907 locales): 203,136 of 203,168 the same; the 32 others are fr-ML (known). `swift test`: 38 tests. The cut tests now read `Tests/Golden/cuts.json`, written by `DataBuild/cut_reference.py` (run it after a change of the data). Next: B5, the other calendars.
- 2026-11-16 18:25. B5 first part: the calendars iso8601, buddhist, roc, japanese (built on the Gregorian calendar, as in ICU4C). Date styles against ICU4C, 907 locales, 23 points in time each: iso8601 all the same; buddhist, roc, japanese the same except known causes (Verification/known-differences.md). The Japanese calendar inherits the Gregorian eras (new rule in the table: a fallback with the bit 128). `swift test`: 40 tests. Next in B5: bring the calendar code of icu-swift (coptic, ethiopic, hebrew, indian, persian, islamic, chinese, dangi). Then weeks (letter Y, w, e), B6, B7.
- 2026-11-16 18:50. B5 second part: the calendar modules of icu-swift are in `Sources/Calendars`; coptic, ethiopic, ethiopic-amete-alem, indian, persian, hebrew, islamic-civil, islamic-tbla, islamic-umalqura format dates. Against ICU4C, date styles, 907 locales, 30 points in time: each calendar 99.5% or more the same, the rest are the causes in Verification/known-differences.md. Hebrew numerals (he, yi). `swift test`: 41 tests. Open in B5: islamic and islamic-rgsa (ICU4C's moon-age rule is not ported), chinese and dangi (need cyclic names and leap month patterns in the data, the numbering hanidays). Next: weeks (letters Y, w, W, e, c numeric; week data per locale), then B6 time zones, B7 skeletons.
- 2026-11-16 19:15. The code of the calendars is cut too: a calendar value carries its function (`icu4s_fields_<calendar>`), the other calendars are the product `ICU4SCalendars`, a calendar at run time is `calendarIdentifier:among:`. Example app 265 KB (was 791 KB with all calendars). `swift test`: 41 tests; `Scripts/check-example.sh`: 7 cases.
- 2026-11-16 19:45. Weeks: the letters Y, w, W, e, c (as numbers), F, with the week rule of each locale in the data (first day, days of the first week; by region, through the likely subtags). Against ICU4C: the pattern "Y w W e c F D u" at 232 points in time, 5 calendars, 907 locales: all the same. Number symbols are in the kind `numbers` (15 symbols for each numbering system); the minus sign of the locale is used for a year below 1. Hebrew numerals have final letters and thousands. All 13 calendars: the only differences from ICU4C are the group "ICU takes the patterns of a parent locale". Next: B6 time zones, B7 skeletons; still open in B5: islamic, islamic-rgsa, chinese, dangi.

### Plan of B6, time zones (2026-11-16 19:55)

- [x] B6a. Kind `zones/rules` (code 5, no locales, binary values): from `zoneinfo64.txt` of the ICU source (tz 2026f): for each zone its transitions, its offsets, its final rule; aliases. Reader in Swift: the offset of a zone at a point in time. Against ICU4C: every zone, many points in time.
- [x] B6b. A time zone in the formatter (`ICUTimeZone` values, and an identifier at run time). The pattern letters Z, X, x, O: they need `gmtFormat`, `hourFormat`, `gmtZeroFormat` of the locale (kind `zones/names`, code 6).
- [ ] B6c. The names: z, v, V. Metazones (supplemental `metaZones.xml`), the names of zones and metazones of each locale, the location formats. Then the full and long time styles against ICU4C.
- [x] B6d. The cut by zone (manifest key `zone`), and the tool: a zone in the code, a zone at run time.
- 2026-11-16 20:25. B6a done: the kind `zones/rules` (131 KB, 359 zones, 280 aliases, tz 2026f, from `DataBuild/input/zoneinfo64.txt` of the ICU source) and `ICUTimeZones.table.zone(identifier:)` with `offset(atSecondsSince1970:)`. Against ICU4C: all 639 identifiers, each hour from 1880 to 2045: the same 47,242 changes of the offset. `swift test`: 46 tests. Next: B6b (a zone in the formatter; the letters Z, X, x, O), B6c (zone names), B6d (the cut by zone).
- 2026-11-16 21:05. B6b done and the first part of B6c: the kind `zones/names` (2.9 MB for all locales and zones: formats, names of zones and metazones, the metazones of each zone, the identifiers of CLDR). `formatter.format(secondsSince1970:in: zone)`. The letters z (the name of the zone at that time), Z, O, X, x (offsets), V (identifier, city). Against ICU4C: 17 forms, 24 zones, 7 points in time, 907 locales: all the same except sr-Cyrl-ME (ICU ships no zone names for it). `swift test`: 51 tests. Open in B6c: the generic names (v, vvvv, VVVV: "Pacific Time", "Germany Time"), which need the regions of zones and the region names. Then B6d: the cut by zone, zone values in the header, the tool.
- 2026-11-16 21:30. B6d done: a cut keeps only the zones of the manifest (key `zone`). A zone is a value in the code (`.europe_berlin`, 639 values in the header), or an identifier at run time with a list in `icu-data.json` (`{"keys": {"zone": [...]}}`, or `"*"`). German with one zone: zone names 1,115 bytes, rules 514 bytes. The example app (4 kinds of use, 5 locales, 1 zone): 46,857 bytes of data, 321 KB. With all zones: 289 KB of data. `Scripts/check-example.sh`: 8 cases. Open in B6: the generic names (v, VVVV). Then B7 skeletons, B8 the tests of ICU4C.

### Plan of B7, skeletons (2026-11-16 21:50)

A port of the date-time pattern generator of ICU4C (`icu4c/source/i18n/dtptngen.cpp` in `experiments/02-icu4c-manifest/work/src`): the table `dtTypes`, `DateTimeMatcher::set` and `getDistance`, `getBestRaw`, `adjustFieldTypes`, `getBestAppending`, `getBestPattern`, `addICUPatterns`, `addCanonicalItems`, `mapSkeletonMetacharacters`.

- [x] B7a. Data: the hour cycle of each locale (supplemental `timeData`: preferred and allowed, by region) in the table of date names under the calendar 0, as the week rule is. The skeleton patterns and the append items are already in `dates/patterns`.
- [x] B7b. `Sources/ICU4S/Skeleton.swift`: the matcher and the best pattern. API: `ICUDateFormat.tables.formatter(skeleton: "yMMMd", calendar: .gregorian, in: .de)`.
- [x] B7c. Against ICU4C: an oracle with `udatpg_getBestPattern` for about 60 skeletons, all locales, the Gregorian calendar and 3 others. Then the cases of `dtptngts.cpp`.
- After B7: the generic names of zones (v, VVVV), the calendars that are open (islamic, islamic-rgsa, chinese, dangi), `dadrfmt.cpp` with `format.txt`, then number formatting.
- 2026-11-17. B7 done: skeletons. `formatter(skeleton: "yMMMd", options:, calendar:, in:)`. Against ICU4C: 88 skeletons × 907 locales, Gregorian 79,815 of 79,816 the same (fr-ML known); Japanese and Hebrew: all date skeletons the same, the skeletons with a time differ in about 250 locales (known cause, `Verification/known-differences.md`). 8 tests of `dtptngts.cpp` ported (`Tests/ICU4STests/ICU4CPatternGeneratorTests.swift`). Tests: 45 + 19.

- 2026-11-17. Generic zone names done (v, vvvv, VVVV). Against ICU4C: all 639 zones × 3 points in time × 907 locales, 1,736,977 of 1,738,719 lines the same (the rest: sr-Cyrl-ME, known). A cut to zones keeps the reference zones (decision 28). Found: the linker keeps all public code (decision 29, to decide with the user). Tests: 48 + 19.

- 2026-11-17. The calendars islamic and islamic-rgsa done (decision 30): 63,961 days the same as ICU4C. Tests: 50 + 19.

- 2026-11-17. The calendars chinese and dangi done (decision 31): 96,832 days each the same as ICU4C, the date styles the same in all locales. All 19 calendars of CLDR now have a formatter. Tests: 53 + 19.

### Next (in this order)
1. The date tests of ICU4C: `dadrfmt.cpp` with `testdata/format.txt`, then `dtfmttst.cpp`, `dtfmrgts.cpp`, `calregts.cpp` and the rest of the table in `Verification/icu4c-tests.md`.
2. Number formatting, units, display names, converters.
- 2026-11-17. `dadrfmt.cpp` with `format.txt` ported (decision 33). It found that `zh-TW` went to `zh`: ICU's 53 alias locales are now in the list (decision 32), 960 identifiers. Tests: 60 + 19.
- 2026-11-17. `dtfmttst.cpp`: 36 of its 100 tests ported, 1,040 cases from the C++ file by scripts and 20 tests by hand; `erarulestest.cpp` in part. All pass. Tests: 94 + 19.

### The state of date formatting (2026-11-17)
Done: names, styles, patterns, skeletons, 19 calendars, weeks, time zones (rules, all name forms), alias locales; compared with ICU4C for 960 identifiers; ICU4C's own tests where they format (`format.txt`, `dtptngts.cpp` in part, `dtfmttst.cpp` in part, `erarulestest.cpp` in part).

Open, in the order that I would do them:
1. (done) The day of the month as "1st" (`ddd`).
2. Relative dates ("tomorrow", "in 3 days"; `reldatefmttest.cpp`, `TestRelative*`, the relative styles of `format.txt`): needs plural rules.
3. Date intervals (`dtifmtts.cpp`).
4. The keywords of a locale: `-u-ca-`, `-u-nu-`, `-u-hc-`, `-u-rg-`; the calendar of a locale (`fa` is Persian); the hour cycle of a region that is not a locale of the data.
5. Capitalization context (`TestContext`).
6. Calendars as objects: from fields to a point in time, add, roll (`caltest.cpp`, `calregts.cpp`, `incaltst.cpp`, `dadrcal.cpp`): the library has only the way from a point in time to fields.
7. Parsing: not planned yet.
8. The modules (decision 29), the Japanese eras as data (decision 17).

### Number formatting (plan of 2026-11-17)
A port of ICU4C's number formatter (decision 35). Steps:
- [x] N1. Data: the number patterns and the minimum grouping digits in the kind `numbers`.
- [x] N2. The core: `DecimalQuantity.swift`, `NumberPattern.swift`, `NumberFormat.swift`, `NumberSkeleton.swift`. Against ICU4C: 84 skeletons × 63 numbers × 960 identifiers = 5,080,320 texts, all the same but 2 known cases where ICU4C is wrong (decision 36).
- [x] N3. The plural rules (cardinal and ordinal): a new kind `plurals`, from `supplemental/plurals.xml` and `ordinals.xml`. ICU4C: `plurrule.cpp`; tests `plurults.cpp`. Then the day of the month as "1st" in dates (`ddd`, `TestDayNames`).
- [x] N4. Compact notation (`compact-short`, `compact-long`): a new kind with the compact patterns. ICU4C: `number_compact.cpp`.
- [x] N5. Currencies: names and symbols (a new kind, cut by currency), the digits and rounding of each currency (`supplementalData.xml`), the currency patterns and spacing, `unit-width-*`. ICU4C: `number_currencysymbols.cpp`, `ucurr.cpp`.
- [x] N6. A scale by any factor; the styles and patterns of `DecimalFormat` (`number_mapper.cpp`): decimal, percent, scientific, currency, a pattern as text, padding (decision 42).
- [x] N7 (the formatting; see `Verification/icu4c-tests.md` for what is open). ICU4C's tests: `numbertest_api.cpp`, `numbertest_skeletons.cpp`, `numbertest_decimalquantity.cpp`, `numbertest_patternstring.cpp`, `numberpermutationtest.txt`, `numberformattestspecification.txt`, `numfmtst.cpp`.
- 2026-11-17. Number formatting N1 and N2 done. Tests: 102 + 19.
- 2026-11-17. Number formatting is the module `ICU4SNumbers` (decision 37). The plural rules are done (decision 38): 489,600 categories the same as ICU4C. Tests: 106 + 19.
- 2026-11-17. The day of the month as a name in dates (`ddd`: "Jan 1st", "1er avr."): the same as ICU4C for 31 days in 960 identifiers and 3 calendars; `TestDayNames` of `dtfmttst.cpp` ported. Tests: 107 + 19.
- 2026-11-17. Compact notation done (decision 39): 8,110,080 texts the same as ICU4C but the 2 known cases. Tests: 110 + 19.
- 2026-11-17. Currencies done (decision 40) but the cut by currency. Numbers: 133 skeletons × 88 numbers × 960 identifiers = 11,235,840 texts, the same as ICU4C but 3 known cases. Tests: 114 + 19.
- 2026-11-17. The cut by currency done: currency values in the code (`.eur`), the manifest key `currency`, `currencyCode:` at run time with a list in the configuration. The example check has a money app (case 9). Tests: 114 + 19.
- 2026-11-17. A scale by any factor (`scale/0.5`). ICU4C's number permutation test ported: 4,752 texts of 528 skeletons pass. Tests: 115 + 19.
- 2026-11-17. `numbertest_api.cpp` ported in part: 813 numbers of ICU4C's own cases pass (with the skeleton and its short form); 256 need units. Tests: 132 + 19.
- 2026-11-17. `numbertest_skeletons.cpp` ported in part (9 tests). Tests: 141 + 19.
- 2026-11-17. N6 done: styles and patterns (`NumberStyle.swift`), oracle `icu_patterns.cpp`, list `Verification/number-patterns.txt`; 5,998,080 texts the same as ICU4C but the known cases. A bug fixed in the rounding of very large numbers to an increment. The script of the golden files reused a variable (weeks and zones would have been written for the wrong locales): fixed. Tests: 151 + 19. Next: the rest of N7 (`numbertest_decimalquantity.cpp`, `numbertest_patternstring.cpp`, `numberformattestspecification.txt`, `numfmtst.cpp`), then units.
- 2026-11-17. `numberformattestspecification.txt`: 378 formatting cases pass (decision 43: the properties and setters of `DecimalFormat`, internal). Tests: 152 + 19.
- 2026-11-17. The currency of a region (decision 44): data in root of `currencies`, cut by the regions of the locales, the same as ICU4C; the data-driven test has 381 cases, none not done. Tests: 153 + 19.
- 2026-11-17. `numfmtst.cpp`: the formatting of 29 tests ported (`ICU4CNumberFormatTests`), all pass. Tests: 182 + 19. N7 is done as far as formatting goes; open in numbers: parsing, ranges, symbols set by code, units (percent in compact notation), the keywords of a locale. Next: units.
- 2026-11-17. `numbertest_patternstring.cpp` (3 tests) and `numbertest_decimalquantity.cpp` (4 tests) ported. Tests: 189 + 19. Number formatting is done but: parsing, ranges, symbols set by code, the keywords of a locale, percent in compact notation (with units). **Next component: units.**

## Units (plan of 2026-11-17)

What ICU4C has: `number_longnames.cpp` (the patterns of a unit and of compound units), `measunit_extra.cpp` (unit identifiers: `meter-per-second`, `square-kilometer`), `units_*.cpp` and `number_usageprefs.cpp` (conversion, and the unit that a region prefers for a usage), `measfmt.cpp` (the older `MeasureFormat`). Data: `units` of each locale in CLDR (long, short, narrow; plural forms; grammatical cases and gender for compound units), `units.xml` (conversion, preferences), `grammaticalFeatures.xml`.

- [x] U1 (decision 45). Data: a new kind `units` (number 10). For a unit, a width and a plural form: the pattern; the display name; the "per" pattern; gender. For compound units: the patterns `per`, `times`, `power2`, `power3`, and the prefixes (`kilo{0}`). The cases of a language (for the parts of a compound unit). Cut by locale and by unit (a unit is a value that the code names, as a currency).
- [x] U2 (decision 46). A new product `ICU4SUnits` (it uses `ICU4SNumbers`): a number with a unit that CLDR has ("5 meters", "5 m", "5m"), 3 widths; percent and permille as units (in compact notation, with their names). Oracle: every unit of CLDR × 3 widths × numbers × 960 identifiers.
- [x] U3 (decision 47). Compound units that CLDR does not have as one unit (`meter-per-second-squared` by rule; `per`, `times`, powers, prefixes), as `LongNameHandler::forArbitraryUnit`; unit identifiers as `measunit_extra.cpp`; the skeleton stems `measure-unit/`, `per-measure-unit/`, `unit/`.
- [x] U4 (decision 48). Mixed units ("5 ft, 3 in"; needs list patterns); conversion; the unit of a region for a usage (`usage-road`).
- [ ] U5. ICU4C's tests: the unit tests of `numbertest_api.cpp` (256 numbers wait for this), `measfmttest.cpp`, `units_test.cpp`, `units_data_test.cpp`, `units_router_test.cpp`, `numbertest_skeletons.cpp` (the unit tests).
- 2026-11-17. U1 started. Done: `DataBuild/kind_units.py` (the kind `units`, 3.1 MB in the pack; keys and rules in its header), registered in `tables.py`, `build.py`, `Registry.swift`; `Verification/units_icu_data.py` compares the kind with ICU4C's own unit data files (`icu4c/source/data/unit/*.txt`), value by value: 1,367,235 values the same, 6,060 only in ICU4C, none wrong and none extra. **Open in U1:** (1) the 6,060: nearly all in `sr-Latn` and its children (patterns with a case: the build finds no cases for `sr-Latn` because its parent is root; ICU4C has them, so the cases must be looked up by language there), and 2 values each in fa, fr, ha, kok, ps, sr-Cyrl-BA; (2) one test fails: `ManifestTests.theDataOfAManifest` (a manifest with everything must give the full pack; the manifest of the test has no kind `units` yet); (3) the cut by unit in Swift (`DataSet.swift`; Python has `cut_units`), the key `units` in `cut_reference.py`; (4) the unit identifiers in the header; (5) decision to write in DECISIONS.md: the number of a unit in a key is made from its letters (FNV-1a, 16 bits; the build stops if 2 units of CLDR collide), the rules for CLDR's "inherited" marks (in the header of `kind_units.py`), not done: `coordinateUnit`, `durationUnit`. Then U2 (the product `ICU4SUnits`). The analysis script of the marks is in the scratchpad only (not needed again).
- 2026-11-17. U1 done: the kind `units` is the same as ICU4C's unit data files but 24 values (decision 45); the cut by unit in both tools (26 cuts in `cuts.json`); all tests pass (189 + 19). The unit identifiers of the header and the manifest key `unit` of the tool come with U2 (they need the Swift value). Next: U2.
- 2026-11-17. U2 done: `Sources/ICU4SUnits/UnitFormat.swift`, values `ICUUnitFormat` and `ICUCompactUnitFormat`, unit identifiers in the header, the tool (unit values, `unitIdentifier:` at run time, `keys.unit`, `unit_names.c`), oracle `icu_units.cpp`, lists `Verification/units.txt` and `unit-numbers.txt`, example case 10. 10,281,600 texts the same as ICU4C but sr-Cyrl-ME. ICU4C's API test: 921 of 1,069 numbers; the permutation test: all 650 skeletons. Tests: 200 + 19. Next: U3 (compound units: `forArbitraryUnit`, unit identifiers as `measunit_extra.cpp`).
- 2026-11-17. U3 started. U3a done (data): root of `units` has the 156 simple units with their order (form 11), the 13 old names (form 12), and the rules of root, de, fr for the parts of a compound unit (unit 5); the cut keeps them and the simple units of a compound unit that is asked for. Next: U3b the unit identifier in Swift (`measunit_extra.cpp`: parse, order, write; `Parser`, `serialize`, `compareTo`), U3c the patterns of a compound unit (`number_longnames.cpp`: `forArbitraryUnit`, `processPatternTimes`; needs `toLower` by locale), U3d oracle with compound units and ICU4C's tests.
- 2026-11-17. U3 done: `UnitIdentifier.swift` (the parser, order, serialization of `measunit_extra.cpp`), `CompoundUnits.swift` (`forArbitraryUnit`, `processPatternTimes`), list `Verification/compound-units.txt`; 1,612,800 texts the same as ICU4C but sr-Cyrl-ME. ICU4C's API test: 977 of 1,069 numbers. Tests: 203 + 19. Next: the unit tests of `numbertest_skeletons.cpp`, then U4 (mixed units, conversion, usage), U5 (`measfmttest.cpp`, `units_test.cpp`).
- 2026-11-17. `measfmttest.cpp`: the 4 tests of unit identifiers ported (`ICU4CMeasureUnitTests`); `numbertest_skeletons.cpp`: `perUnitInArabic`, `unitAliases`. Tests: 209 + 19. Next: U4.

### U4 in parts (plan of 2026-11-17)

- [x] U4a. Conversion data: a new kind with no locales (`units/conversion`): the factors and offsets of `units.xml` (`convertUnits`), its constants, and the unit preferences by usage and region (`unitPreferenceData`). As ICU4C reads them in `units_data.cpp`.
- [x] U4b. Conversion (`units_converter.cpp`): a unit to its base units, the factor as a ratio with constants, offsets (temperature), the special scale of Beaufort; is one unit convertible to another. Oracle: `icu::units::UnitsConverter` is internal, so the oracle is the number formatter with a usage or a mixed unit, and ICU4C's `units_test.cpp` with CLDR's `unitsTest.txt`.
- [x] U4c. Mixed units (`units_complexconverter.cpp`, `MixedUnitLongNameHandler`): "5 ft, 3 in"; needs the list patterns for units (a new part of the kind `units`, from `listPatterns` of type unit).
- [x] U4d. Usage (`units_router.cpp`, `number_usageprefs.cpp`): the unit that a region prefers ("usage-road": miles in the US), with the region of the locale.
- [x] U4e. ICU4C's tests: `unitUsage` of `numbertest_api.cpp` (85 numbers), `units_test.cpp`, `units_data_test.cpp`, `units_router_test.cpp`.
- 2026-11-17. U4a done: the kind `units/conversion` (number 11, no locales, 25 KB: 157 simple units, 48 quantities, the preferences), `DataBuild/kind_unit_conversion.py`; the same as ICU4C's `misc/units.txt` (1,106 values, `Verification/units_conversion_icu_data.py`; the reader of ICU's resource files is now `Verification/icu_resource.py`). Still to add for usage: the likely region of a locale with no region. Next: U4b the converter in Swift (`units_converter.cpp`; constants are in ICU4C's code: `units_converter.h`).
- 2026-11-17. U4b done: `Sources/ICU4SUnits/UnitConversion.swift` (`ConversionData`, `ConversionFactor`, `UnitsConverter`, `ComplexUnitsConverter`), values `ICUUnitConversion` (public `convert(_:from:to:)`, `quantity(ofUnitIdentifier:)`) and `ICUConvertedUnitFormat` (no code yet) in the header; ICU4C's `testConverterWithCLDRTests` ported with CLDR's `unitsTest.txt` (237 conversions pass). A cut with the kind `units/conversion` keeps the list of simple units in `units`. Tests: 211 + 19. Next: U4c mixed units (needs list patterns of type unit in the kind `units`; a hook in `ICUNumberFormatter.format` that takes the value and gives the converted value and the pattern), U4d usage (needs the likely region of a locale).
- 2026-11-17. U4c and U4d done (decision 48): `Sources/ICU4SUnits/UnitUsage.swift` (preferences, `UnitsRouter`, `MixedUnitPatterns`, `ICUConvertedUnitFormat.formatter(unitIdentifier:usage:…)`), the hook `unitConversion` in `ICUNumberFormatter`, the setting `usage` and the skeleton stem `usage/`; data: list patterns (unit 6) and regions (unit 7) in the kind `units`. 474,240 texts the same as ICU4C but sr-Cyrl-ME. ICU4C's API test: 1,065 of 1,069. Tests: 214 + 19. Next: U4e/U5: the rest of `units_test.cpp`, `units_data_test.cpp`, `units_router_test.cpp` (CLDR's `unitPreferencesTest.txt`), then the open tests of `measfmttest.cpp` (`MeasureFormat`: decide what of the older API to build), then the next component: display names.
- 2026-11-17. U4e done: `units_test.cpp` (9 of 11 tests, with CLDR's `unitsTest.txt` and `unitPreferencesTest.txt`) and `units_data_test.cpp` (3 tests) ported; scripts `Verification/units_test_cases.py`. Tests: 225 + 19. Units are done but: `MeasureFormat` (the older API; see `measfmttest.cpp` in `Verification/icu4c-tests.md`), `coordinateUnit`/`durationUnit`, a usage in compact notation, the keywords of a locale, the operations on units as API. **Next component: display names.**

## Display names (plan of 2026-11-17)

What ICU4C has: `common/locdspnm.cpp` (`LocaleDisplayNames`: the name of a language, script, region, variant, key, key value, and of a whole locale: "English (United States)", with dialect names, short names, capitalization for a context, and what to do with a code that has no name), `common/locdispnames.cpp` (the older functions of `Locale`). Data: `localeDisplayNames` of each locale in CLDR (ICU4C: `lang/*.txt`, `region/*.txt`), `contextTransforms`. The library has only the names of regions now (`names/regions`, no short forms).

- [x] D1 (decision 49). Data: new kinds `names/languages` (with the forms short, long, variant, menu), `names/scripts` (short, stand-alone, variant), `names/locales` (variants, keys, key values, the 3 patterns of a locale name, the context transforms); `names/regions` gets the forms short and variant. Compared with ICU4C's `lang/*.txt` and `region/*.txt`, value by value.
- [x] D2 (decision 50). Library: the parts of a locale identifier (language, script, region, variants, keywords: a need of the core), and `LocaleDisplayNamesImpl` in Swift: each name, and the name of a locale. In the core product or a product of its own (decision to record).
- [x] D3. Oracle: `LocaleDisplayNames` of ICU4C for every code and for every locale of the list, in every locale; the 2 dialect settings, the 2 lengths, the capitalization contexts, the 2 substitute settings.
- [x] D4. ICU4C's tests: `locnmtst.cpp` (16 tests), the display name tests of `loctest.cpp` and of `cintltst/cloctst.c`.
- 2026-11-17. D1 done: kinds `names/languages` (12), `names/scripts` (13), `names/locales` (14), `DataBuild/kind_display_names.py`; `names/regions` has the forms short and variant (key: form << 11 | region). `Verification/names_icu_data.py` compares with ICU4C's `lang/*.txt`, `region/*.txt` and the context transforms of `locales/*.txt`: 897,566 values the same, 2 short region names missing (oc-ES Hong Kong, sw-KE US). Tests: 225 + 19. Next: D2 the library (the parts of a locale identifier; `LocaleDisplayNamesImpl` of `common/locdspnm.cpp`).
- 2026-11-17. D2 and D3 done: product `ICU4SDisplayNames` (`Sources/ICU4SDisplayNames/LocaleDisplayNames.swift`): `ICULocaleDisplayNames` (4 kinds), `ICULanguageNames`, `ICUScriptNames`, `ICUDisplayNames.regionNames` (one kind each); `LocaleParts` reads an identifier with keywords in both forms. Data: the context transforms are in the kind of their names (form 14 of languages and scripts, form 15 of regions); root has the old codes of languages (form 15) and the names of extension keys and values (groups 7, 8 of `names/locales`). Oracle `Verification/oracle/icu_locale_names.cpp`, `icu4s-verify localenames`, items `Verification/locale-name-items.txt` (2,586), golden `Tests/Golden/locale-names-icu4c.txt`: 19,860,480 names in 960 locales with 8 settings, 16 different (sr-Cyrl-ME, the names of currencies: known). Example check case 11. Tests: 236 + 19. Next: D4, ICU4C's tests (`locnmtst.cpp`, the display tests of `loctest.cpp`, `cloctst.c`), then the full `Scripts/verify-icu4c.sh` run for `Verification/results.txt`.
- 2026-11-17. D4 started. The reading of a locale identifier is now a port of ICU4C's code (`Sources/ICU4SDisplayNames/LocaleIdentifier.swift`: `ulocimp_getName`, `ulocimp_getSubtags`, `ulocimp_getKeywords`, `ulocimp_forLanguageTag`, `Locale::init`); the oracle gets identifiers as they are. Root of `names/locales` has the codes of 3 letters (groups 9, 10; `Verification/three_letter_codes.py` compares them with ICU4C's lists). Items: 2,726; 20,928,000 names, 32 different (sr-Cyrl-ME, currencies). Golden: 33,096 lines. Tests: 236 + 19. Open in D4: (1) port `common/locdispnames.cpp` (`uloc_getDisplayName`, `uloc_getDisplayLanguage/Script/Country/Variant/Keyword/KeywordValue`: the older API that `loctest.cpp` and `cloctst.c` test; scripts use the form stand-alone), with an oracle; (2) port the tests: `locnmtst.cpp` (16 tests; the table `ctxtItems` by a script), `loctest.cpp` (`TestDisplayNames`, `TestSimpleDisplayNames`), `cloctst.c` (`TestDisplayNames`, `TestDisplayNameBrackets`, `TestSimpleDisplayNames`, `TestDisplayKeywords`, `TestDisplayKeywordValues`, `TestDisplayNameWarning`, `TestDisplayName`, `TestGetDisplayScriptPreFlighting21160`); (3) the full `Scripts/verify-icu4c.sh` run for `Verification/results.txt`.
- 2026-11-17. D4 (1) done: `Sources/ICU4SDisplayNames/LocaleDisplayNamesOlder.swift` is `common/locdispnames.cpp` in Swift (`displayName(ofLocaleIdentifier:)`, `displayLanguage`, `displayScript`, `displayRegion`, `displayVariant`, `displayKeyword`, `displayKeywordValue` on `ICULocaleNames`); the oracle has the item kinds `uname`, `ulanguage`, `uscript`, `ucountry`, `uvariant`, `ukeyword`, `uvalue`. Items: 5,154 (2,726 with 8 settings, 2,428 of the older functions); 23,258,880 names in 960 locales, 36 different (sr-Cyrl-ME, currencies). Golden: 45,795 lines, 5 locales. Tests: 237 + 19. Open in D4: (2) port the tests of `locnmtst.cpp`, `loctest.cpp`, `cloctst.c`; (3) the full `Scripts/verify-icu4c.sh` run.
- 2026-11-17. D4 (2) done: `Tests/ICU4STests/ICU4CLocaleDisplayNamesTests.swift` has all 16 tests of `locnmtst.cpp`, `TestDisplayNames` and `TestSimpleDisplayNames` of `loctest.cpp`, and 9 tests of `cloctst.c`; `Verification/locale_display_test_cases.py` takes 432 cases out of the C and C++ files (`Tests/Golden/locale-display-tests.tsv`). All pass. Next: the full `Scripts/verify-icu4c.sh` run, then converters (the last component of the user's order).
- 2026-11-17. Display names are 2 products now (decision 53): `ICU4SDisplayNames` (`Sources/ICU4SDisplayNames/CodeNames.swift`: `ICUCodeNames`, the package type `CodeNameLookup`) and `ICU4SLocaleNames` (`Sources/ICU4SLocaleNames`: `ICULocaleNames`, `LocaleParts`, the older functions). The full run of `Scripts/verify-icu4c.sh` is in `Verification/results.txt`; `Verification/example.txt` has case 11. Tests: 263 + 19. Display names D1–D4 are done. Next: converters (the last component of the user's order): start with a plan in this file.

## Converters (plan of 2026-11-17)

What ICU4C has (`common/ucnv*.cpp`, 32,500 lines): conversion between Unicode and other charsets. (1) Converters with no data: UTF-8, UTF-16 and UTF-32 (BE, LE, with a BOM, of the platform), UTF-7, IMAP-mailbox-name, CESU-8, SCSU, BOCU-1, ISO-8859-1, US-ASCII. (2) Converters with a mapping table (`data/mappings/*.ucm`, 190 tables, 5.1 MB as ICU4C builds them; the smallest 1.3 KB, most single-byte ones 3 KB, euc-tw 546 KB): single-byte, double-byte, multi-byte (EUC), EBCDIC with shift states, GB 18030, each with fallbacks and an extension table. (3) Converters that are built on tables and have states: ISO-2022 (JP, JP-1, JP-2, KR, CN, CN-EXT), HZ, LMBCS (12), ISCII (9), compound text. (4) The names: `convrtrs.txt` (1,269 lines: the aliases of each converter and the standards that have them: IANA, MIME, Java, Windows). API: a converter by name, conversion in pieces with offsets, callbacks for what cannot be converted (stop, skip, substitute, escape), substitution characters, the set of characters of a converter. Charset detection (`i18n/csdet.cpp`) is another component of ICU4C and not in this plan.

The data model: a kind `converters`, not locale dependent, with the converter as the key (as time zones and currencies): the code names a converter (a symbol for each, so code that names a converter that the data does not have does not link) or takes a name at run time (then the list of the configuration). A kind for the aliases, which only an app with run-time names needs. The source is ICU4C's `data/mappings` and not CLDR: the data build gets a second input.

ICU4C's tests: `intltest/convtest.cpp` with `testdata/conversion.txt` (data-driven: 306 cases for toUnicode, fromUnicode, getUnicodeSet); `cintltst/nucnvtst.c` (5,638 lines: each converter), `ccapitst.c` (3,892: the API), `ncnvtst.c` (2,094: errors, pieces), `nccbtst.c` (3,388: callbacks), `ncnvfbts.c` (754: fallbacks), `bocu1tst.c` (1,042), `stdnmtst.c` (309: names), `ucnvseltst.c` (541: selectors).

- [ ] C1. The product `ICU4SConverters` and the converters with no data: UTF-8, UTF-16, UTF-32, CESU-8, ISO-8859-1, US-ASCII, then UTF-7, IMAP, BOCU-1, SCSU. The engine works on UTF-16 with offsets and the callbacks of ICU4C, so that ICU4C's cases can run; the public functions take and give `String` and bytes. Oracle: ICU4C for the same input, both directions, with each callback.
- [ ] C2. Data: a reader of `.ucm` in the data build, the kind `converters` (a table for each converter: bytes to Unicode, Unicode to bytes, fallbacks, the extension part), the kind of aliases from `convrtrs.txt`. Compared with ICU4C: every line of every `.ucm` file through ICU4C's converter and through ours.
- [ ] C3. The table converters in the library: single-byte, double-byte, multi-byte, EBCDIC with shift states, GB 18030, extensions. The symbols and the tool (`keys.converter` in the configuration).
- [ ] C4. The names: canonical name, aliases, the name in a standard.
- [ ] C5. The converters with states: ISO-2022, HZ, LMBCS, ISCII, compound text.
- [ ] C6. ICU4C's tests: `convtest.cpp` with `conversion.txt` first (it runs as soon as a converter is there), then the C tests in the order above.
- 2026-11-17. C1 started: product `ICU4SConverters` (`Sources/ICU4SConverters`: `Conversion.swift` the engine with ICU4C's callbacks and offsets, `Converter.swift` the public `ICUConverter`, `UTF8.swift` UTF-8, CESU-8, ISO-8859-1, US-ASCII). Oracle `Verification/oracle/icu_convert.cpp`, `icu4s-verify convert`, cases by `Verification/converter_cases.py <converter>...` (fixed seed). 34,596 cases for the 4 converters: all the same as ICU4C (result, offsets, error, the input of the error). Next in C1: UTF-16 and UTF-32 (`ucnv_u16.cpp`, `ucnv_u32.cpp`: BE, LE, with BOM, the platform's), then UTF-7, IMAP, BOCU-1, SCSU; add each to `ICUConverter.algorithmic` and to the cases; then the script section, golden file, tests, decision record.

