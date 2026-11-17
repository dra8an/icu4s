# Decisions made without the user

Each entry: the date, the decision, the reason, and how to change it. The user was away; these are for review.

## 2026-11-16

1. **The repository is the folder `icu4s`, with the experiments inside it.** The package is at the root, so an app depends on the repository itself. The experiments stay as the record of how each decision was reached; their `work` folders (builds of ICU4C, copies of CLDR) are not in git. *To change:* move `experiments` to its own repository; nothing in the package reads it, except the two scripts that use the ICU4C build of experiment 02 by default.

2. **The app-side tool is a port of the Python tool, line by line, and it writes the same bytes.** I checked this with `diff` on the manifest and all data files of the example app before the next decision changed the data. The Python tool stays in `experiments/08-locale-list` and is no longer used. The data build stays in Python: only the maintainers of the data run it.

3. **Tests have 2 levels.** `swift test` needs nothing but the repository. It holds samples of ICU4C output for 30 locales (`Tests/Golden`, 1.5 MB). The comparison for every locale needs a build of ICU4C, so it is a script (`Scripts/verify-icu4c.sh`); its last result is in `Verification/results.txt`. *Reason:* the full output of ICU4C is 50 MB for the date names alone.

4. **A locale identifier has one form everywhere: BCP 47 with a variant in small letters** (`en-US-posix`, not `en-US-POSIX`). This is the form that the manifest format already specifies. The data used the form of the CLDR file names, so a lookup of `en-US-posix` found no locale and fell back to `en-US`. A test found it. The symbol is `icu4s_locale_en_US_posix`.

5. **The library can read a data set that is loaded at run time** (`Sources/ICU4STestSupport`). Tests and the comparison need the full data and many cuts in one program. This is not a product for apps yet; the design names "a data file" as the third form, and this is its start.

6. **"Cover ALL tests in ICU4C".** The test suites of ICU4C for the 5 components are tens of thousands of lines of C and C++. I do it in this order for each component: first the comparison of every locale with ICU4C itself (this covers the data), then the data-driven test files of ICU (they need only a reader), then the test functions of the C++ suites, ported one file at a time. `Verification/icu4c-tests.md` lists each test file of ICU4C with its state: ported, not applicable, or open.

7. **Date formatting: the API.** `ICUDateFormat.tables.formatter(date: .full, time: .short, calendar: .gregorian, in: .de)`, in the same style as the names. `ICUDateFormat.tables` is one value that refers to 3 tables (date names, date patterns, numbers), so one expression in the app pulls in all the data of date formatting. A point in time is `secondsSince1970` with an offset from UTC; the library does not use Foundation. A layer for `Foundation.Date` can come on top. *To change:* the names are in `DataBuild/build.py` (`VALUES`) and `Sources/ICU4S/DateFormat.swift`.

8. **The Gregorian calendar is the one of ICU4C: the Julian calendar before 15 October 1582.** So the dates are the same as ICU4C for every year.

9. **Two new kinds: `dates/patterns` (code 4) and `numbers` (code 3).** The names are from the list of the manifest format. `numbers` has only its first part: the numbering system of each locale and the digits of each system.

10. **A cut keeps the digits of a numbering system only when something uses the system:** a kept locale has it as its default, or a kept pattern names it, or the manifest names it (key `numbering-system`). Without this, every app with a date would ship the digits of all 78 systems (3.5 KB); with it, the numbers of German are 98 bytes.

11. **The rules of the day periods ("3 in the afternoon") are in the table of date names,** under the calendar 0, which means "no calendar". They are found as ICU4C finds them, by the identifier without its last part, not by the parents of CLDR.

12. **The pattern that joins a date and a time is always the "at time" form,** as in ICU4C (`5. Januar 2024 um 09:07`). CLDR also has a plain form and a "relative" form; they are in the data and not used yet.

13. **Differences from ICU4C that have a known cause are listed in `Verification/known-differences.md`,** and the tests expect exactly them. A new difference fails a test.

14. **The calendar code is a copy of 5 modules of `icu-swift`** (`Sources/Calendars`, with a README that names the commit). `icu-swift` is frozen and has no license file; it is your repository. *Reason:* the package must build on its own, and the calendars there are verified. *To change:* replace `Sources/Calendars` with a dependency (swift-foundation, when its calendars are public), and adapt the one file that uses it, `Sources/ICU4S/CalendarSystem.swift`.

15. **The Gregorian, ISO 8601, Buddhist, ROC and Japanese calendars are not from those modules.** ICU4C builds these 5 on its Gregorian calendar with the Julian calendar before 1582; the modules use the Gregorian calendar for all time. To give the dates of ICU4C, `ICU4S` has its own small Gregorian calendar and builds the other 4 on it.

16. **The code of a calendar is in an app only when the app asks for it.** First every app with a date linked the code of all calendars: the example app grew from 237 KB to 791 KB, with 43 KB of data. Now:
    - A calendar value (`.hebrew`) refers to 2 symbols: the anchor of the calendar in the data, and the function of the library that computes its fields (`icu4s_fields_hebrew`).
    - The library `ICU4S` has the functions of the calendars that are built on the Gregorian calendar (Gregorian, ISO 8601, Buddhist, ROC, Japanese). The functions of the other calendars are in a second product, `ICU4SCalendars`. An app that names `.hebrew` and does not add that product does not link, and the linker names `_icu4s_fields_hebrew`.
    - A calendar that is known only at run time is chosen from calendars that the code names: `formatter(date:calendarIdentifier:among: [.gregorian, .japanese], ...)`. So no code of the library refers to all calendars.
    - The example app is 265 KB again (194 KB without symbols).
    
    I first tried to rely on the linker to remove the calendars that an app does not name. That does not work for Swift code: the app kept all of it. Two products are coarser, but they work in every build. *This is one answer to the open question "identifier values or calendar types"; it keeps identifier values.* Inside `ICU4SCalendars` an app still gets all 9 calendars (about 530 KB with symbols).

17. **The eras of the Japanese calendar are a table in the code** (5 eras with their first days, `CalendarSystem.japaneseEras`). They are data of CLDR (`supplementalData.xml`) and should come from the data, so that a new era needs no new code. Not done yet.

18. **The rules of the time zones come from the ICU source**, the file `icu4c/source/data/misc/zoneinfo64.txt` (a copy is in `DataBuild/input`). CLDR has no rules of time zones. The file is the tz database (2026f) as the tool tz2icu of ICU compiled it. *Reason:* the comparison with ICU4C then has the same tz version on both sides. *To change:* write a compiler from the tz database itself; the layout of a zone in the table (`DataBuild/kind_zone_rules.py`) does not depend on where the numbers come from.

19. **The values of the kind `zones/rules` are bytes, not text.** A table can now hold either. The rules of a zone are read in place, as ICU4C reads them: a binary search in the transitions, and after the last one a rule that repeats each year.

20. **1582 has 365 days for the week of the year.** It had 355 (10 days were skipped), but ICU4C counts 365 there, and the week numbers at the end of 1582 follow from it. The code does what ICU4C does.

21. **A time zone is a value that carries its rules and the table of zone names.** `ICUTimeZones.table.zone(identifier:)` gives an `ICUTimeZone`; `formatter.format(secondsSince1970:in: zone)` formats in it. `ICUTimeZones.table` refers to 2 tables (`zones/rules`, `zones/names`), so an app that formats dates with no zone (a date alone, or a fixed offset) ships neither. With no zone, a zone field of a pattern is the offset in the words of root (`GMT+05:30`).

22. **The offset 0 is written `GMT+0` and `GMT+00:00`,** as ICU4C 80 writes it. CLDR 49 has no format for the offset 0 any more; when a locale has one, the code uses it.

23. **CLDR's "no value" marker (∅∅∅) is an empty text in the table.** English of the world has it for `EST`, so that the name of the United States is not inherited. A lookup stops at the empty text and finds no name; the formatter then writes the offset.

24. **Before 1970 a zone has no metazone, unless CLDR gives a start for it.** This is what ICU4C does, and it follows from how ICU stores the metazones. So `Europe/Berlin` in 1960 is `GMT+01:00`, not "Central European Standard Time".

25. **The best pattern for a skeleton is a port of ICU4C's generator, function by function** (`Sources/ICU4S/Skeleton.swift` from `dtptngen.cpp`), with its odd parts, because the result must be the same pattern:
    - a pattern is read up to 50 tokens (the long date of Toki Pona has 57, so ICU does not use it for `yMMMMd`);
    - a skeleton that CLDR has only with plural forms (`yw`, `MMMMW`) gives an empty pattern;
    - a field that CLDR has no pattern to add (a day of the year) is added as `├'day of year': D┤`;
    - `Jm` gives `hh:mm` in English.
    
    The generator is built for each formatter with a skeleton (about 0.07 ms on this machine: 79,816 formatters in 5.4 seconds); nothing is kept between calls.

26. **The hour cycle of a locale and the names of the date fields are in the table of date names,** under "no calendar" (`DataBuild/tables.py`): the preferred hour letter and the allowed forms of the region of the locale (`h|h hb H hB`), 15 field names for each locale that has them. The table grew from 440 KB to 507 KB (the field names: 66 KB for 907 locales). *Not done:* the hour cycle of a region that is not in a locale of the data (`en-BN`, `und-IN`), and the keywords `hours` and `rg` of a locale. ICU4C reads all regions at run time; that table is 3 KB and would be in every app. To decide with you.

27. **The generic name of a zone ("Pacific Time", "Germany Time", "Mountain Time (Canada)") follows ICU4C's rules** (`tzgnames.cpp`), and the data for it is in the table of zone names:
    - the region of each zone and whether the zone stands for the whole region (root, set 18);
    - the names of the regions of the zones, in each locale (set 19). These names are also in the kind `names/regions`. They are copied so that an app with 3 zones ships 3 region names, and not the region names of a locale (about 5 KB). The full table grew from 2.9 MB to 3.9 MB; a cut to some zones grew by some bytes for each zone and locale.
    - the region of a locale with no region in its identifier (`US` for `en`), because the name depends on it.

28. **A cut to some zones also keeps the rules of the zones that their names are compared with.** "Central Time" is the name of `America/Indiana/Knox` only while its offset is that of `America/Chicago`, the zone of the metazone for the United States; otherwise the name is "Central Time (Knox, Indiana)". So the rules of `America/Chicago` must be in the app. The tool adds these zones: for each metazone of a kept zone, the zone for the region of each kept locale, and the zone for the world. When such a zone is not in the data, the library takes the offsets as the same.

29. **To decide with you: one module for each feature.** The Swift compiler marks every public function "do not remove", so the linker keeps all public functions of the library and what they call, also those that an app never calls. This is the cause of decision 16 too. Measured in the example app, which formats one date with a zone: 150 KB of code, of it 25 KB for skeletons (not used by the app), 29 KB for the names and rules of zones, 10 KB for calendars. The way that works in every build is the one of decision 16: a product for each feature, and an app lists the products that it uses. My proposal, not done yet:
    - `ICU4S`: tables, locales, digits, date formatting with patterns and styles;
    - `ICU4SSkeletons`: `formatter(skeleton:)`;
    - `ICU4SZones`: the rules and the names of zones (the date formatter would take a zone through a protocol);
    - `ICU4SCalendars`: as now;
    - then one product for each of numbers, units, display names, converters.
    
    The code is prepared for it (the formatter gets the pattern of a skeleton through a function value), but all of it is still in `ICU4S`.

30. **The calendars `islamic` and `islamic-rgsa` are a port of ICU4C's code** (`Sources/ICU4SCalendars/IslamicAstronomical.swift` from `islamcal.cpp` and `astro.cpp`): the start of a month from the age of the moon, with ICU's formulas for the sun and the moon. The module of `icu-swift` for this calendar computes the moon in another way and is 1 or 2 days off ICU4C in some months, so it is not used here. Compared with ICU4C for 63,961 days from the year 601 to 3010: all the same. Nothing is kept between calls (ICU4C keeps the starts of the months); one date takes 6 month starts.

31. **The calendars `chinese` and `dangi` are a port of ICU4C's code too** (`Sources/ICU4SCalendars/ChineseByMoon.swift` from `chnsecal.cpp` and `dangical.cpp`; the sun and the moon are in `Astronomer.swift`, which the Islamic calendar now shares). The module of `icu-swift` for the Chinese calendar is not used: only ICU's own formulas give ICU's days in every year. Compared with ICU4C for 96,832 days from the year 601 to 3010 in each calendar (every day from 1900 to 2099): all the same, also the leap months. The date styles of both calendars are the same as ICU4C in all 907 locales.
    - The fields are those of ICU4C 80: the era is the cycle of 60 years, the year is the year of the cycle, the extended year and the related year are the Gregorian year in which the year starts. The struct of the fields has a new member `leapMonth`.
    - New data in the table of date names: the names of the 60 years (one set; ICU4C has one width) and the pattern of a leap month (7 sets: in a date and alone in 3 widths, and for a number). The table grew by 15 KB.
    - `U` is the name of the year. In a calendar with no such names it is the year as a number, as in ICU4C. `G` is the number of the cycle.
    - The numbering system `hanidays` (初七, 廿四, 三十) is code in the library, for 0 to 99, from the rules of CLDR for Chinese. ICU4C reads these rules at run time with its rule-based number format, which the library does not have.
    - Nothing is kept between calls. ICU4C keeps the solstices and new years that it found. One date takes about 13 microseconds on this machine (6,000 dates: 0.08 seconds more than in the Gregorian calendar).

32. **ICU's 53 alias locales are in the list of locales.** `zh-TW` is another name for `zh-Hant-TW`, `iw` for `he`, `sr-CS` for `sr-Cyrl-RS`. Before, `zh-TW` went to `zh` (Chinese in simplified script); ICU4C's own test (`format.txt`) found it. An alias is a record of the list with its locale as the parent, and has no entries; the list grew from 907 to 960 records (9.6 KB). The aliases are in `DataBuild/icu-locale-aliases.txt`, from the alias files of the ICU source (`DataBuild/icu_locales.py`).
    - A cut keeps the aliases of the locales that it keeps (12 bytes each), through the helper records that it already had. An app can also name the alias itself (`.zh_TW`).
    - 2 aliases have one entry of their own, because ICU4C takes the region of the identifier that the caller gave: the week rule of `en-RH` (CLDR has none for RH: the rule of the world, not that of `en-ZW`), and the region of `ars` for the generic names of zones (SA).
    - All comparisons with ICU4C now run over the 960 identifiers. The aliases bring no new difference.

33. **The data-driven date test of ICU4C (`dadrfmt.cpp`, `format.txt`) runs with ICU4C's help for one step.** A case of `format.txt` gives its date as fields of a calendar (`YEAR=2007,MONTH=AUGUST,DATE=8`). The library has no way from fields to a point in time, so ICU4C turns the date of each case into milliseconds (`Verification/oracle/icu_resolve.cpp`), and the test of the library formats that. The expected text is the one of `format.txt`. 35 of the 53 cases run and pass. The other 18 need relative dates ("tomorrow"), which the library does not have yet.

34. **After the year 9999 a zone has no metazone,** as in ICU4C (a period of a metazone with no end ends there). So a date in the year 103217 has the zone as `GMT-08:00`; a case of `format.txt` expects it.

35. **Number formatting is a port of ICU4C's number formatter** (`number_formatimpl.cpp`, `number_decimalquantity.cpp`, `number_rounding.cpp`, `number_grouping.cpp`, `number_patternstring.cpp`, `number_scientific.cpp`, `number_skeletons.cpp`), step by step, so that the text is the same. The first part is done: precision (fraction digits, significant digits, both, increments), the 10 rounding modes, grouping, the width of the whole part, the sign, percent and per mille, a scale by a power of 10, scientific and engineering notation, numbering systems.
    - The API has the settings of ICU's `NumberFormatter` (`ICUNumberOptions`), and reads ICU's number skeletons (`ICUNumberOptions(skeleton: "percent scale/100 .00")`). The defaults are ICU's: at most 6 digits after the decimal point, the half to the even digit. `ICUNumberFormat.tables.formatter(options, in: .de).format(1234.5)`.
    - A number is rounded as decimal digits: a `Double` gives its shortest digits (0.15 is 0.15, and rounds to 0.2), a decimal text gives every digit of it (`format(decimal:)`), so a number has no limit of 15 digits.
    - The data is in the kind `numbers`, which the date formatter already has: the patterns of each numbering system, and the fewest digits for group separators. The table grew from 14 KB to 40 KB. The "same as" rules of root for the patterns are entries of root, so the library has no list of numbering systems that are "like latn".
    - Not done yet: currencies, compact notation ("1.2K"), the plural rules, a scale by another factor than a power of 10, units of measure, the styles and patterns of `DecimalFormat` (a decimal style with 3 digits after the decimal point, as `NumberFormatter` of Foundation has it), parsing.

36. **2 places where the library does not do what ICU4C 80 does, because ICU4C is wrong there** (`Verification/known-differences.md`): an exponent of 2 digits in a numbering system with digits outside of the first plane of Unicode (ICU4C's text is not valid Unicode), and a number above 10 to the power 34 rounded to an increment like 0.25 (ICU4C loses digits). The comparison counts them as known. Tell me if you want ICU's result there.

37. **Number formatting is its own module and product, `ICU4SNumbers`.** With the code in `ICU4S`, the example app, which formats only a date, grew from 428 KB to 533 KB: 105 KB of number code that it never calls (the cause is in decision 29). Now the app is 433 KB. An app that formats numbers adds the product `ICU4SNumbers` and writes `import ICU4SNumbers`. The module uses the table reader of `ICU4S` through Swift's `package` access, so these parts are not public API. This is the proposal of decision 29 for the new code only. The code that was there before (skeletons, time zones) is still in `ICU4S`; that part of decision 29 is still yours to decide.

38. **The plural rules are a new kind, `plurals`** (cardinal and ordinal; 7 KB for all locales), with the API `ICUPluralRules.table.rules(.ordinal, in: .en).category(for: 2)`. The code is in `ICU4S`, not in `ICU4SNumbers`: dates need it too (the day of the month as "1st").
    - The rules of a locale are what ICU4C finds: by the identifier without its last part, again and again, and not by the parent of the locale (`zh-Hant` has the rules of `zh`). The table has an entry where that differs from the parent.
    - The rules are text, as in CLDR without the samples (`one:i = 1 and v = 0`); the library reads the text when a formatter is made.
    - The manifest format has a new kind name, `plurals`. The document "Data manifest format" does not have it yet.
    - Against ICU4C: 255 numbers × 2 types × 960 identifiers = 489,600 categories, all the same.

39. **Compact notation ("1.2K", "1.2 thousand") is a new kind, `numbers/compact`** (158 KB for all locales), and a value of its own: `ICUCompactNumberFormat.tables.formatter(in: .en).format(1234)`. An app that does not write compact numbers does not ship these patterns. A formatter of `ICUNumberFormat` with a compact notation in its settings writes simple notation and says so (`formatter.missing`).
    - The value also names the kind `plurals`: the pattern depends on the plural category ("1 millier", "2 mille").
    - CLDR's "inherit" mark in a compact pattern is not the same as no pattern, because of the rule "with no pattern for *one*, take the pattern for *other*". The data build finds the pattern that the mark stands for, as CLDR defines it (parents, then "the long patterns are the short patterns", then "other"), and the table has it as an entry, as the data of ICU4C has it. One thing follows the data of ICU4C 80 and not the mark: above the largest magnitude that a locale has a long pattern for, ICU has no entry, so 10 to the power 21 in the long form of Asturian is "… millones".
    - A percentage in compact notation is not done: ICU4C writes it as a unit of measure, with the unit patterns. It comes with the units.
    - Against ICU4C: 96 skeletons × 88 numbers × 960 identifiers = 8,110,080 texts; the same but the 2 known cases of decision 36.

40. **Amounts of money are a new kind, `currencies`** (2.2 MB for all locales: the symbols, the names and the plural names of 307 currencies; and how each currency is rounded), with 2 values: `ICUCurrencyFormat.tables.formatter(currency: "EUR", in: .de).format(1234.5)` and `ICUCompactCurrencyFormat` ("$1.2K"). Done: the symbol in 4 forms, the 3 letters, the name with its plural form ("1.00 US dollars"), no symbol; the digits and the cash rounding of the currency; the accounting form; the space between a currency of letters and a number; compact notation; a pattern or separators that a currency has of its own.
    - **The cut by currency.** A currency is a value that the code names (`formatter(currency: .eur, in: .de)`), as a calendar and a time zone are: the tool sees the value in the object files, writes the manifest key `currency`, and the data has only these currencies. An app with the euro in German ships 330 bytes of currency data (all currencies of a locale: about 24 KB). A currency that is known only at run time is 3 letters (`formatter(currencyCode: "EUR", …)`); then the configuration of the app lists the currencies to ship, or the tool stops. An amount in a currency that the data does not have is written with the 3 letters.
    - The data follows what the data of ICU4C has, where that is not what a plain reading of CLDR gives. All 4 cases are in the header of `DataBuild/kind_currencies.py`: a name for a plural form with CLDR's "inherit" mark; a currency with a pattern of its own (English of Europe for the euro); a locale with a symbol for a currency and no separators of its own (the escudo in Cape Verde); the pattern that joins a number and a name, from the default numbering system (Burmese).
    - The rule for the space between a currency and a number is code, not data: CLDR has it only in root. The data build stops when a locale gets a rule of its own.
    - The currency of a region (`USD` for the United States): see decision 44.
    - Against ICU4C: the symbols and names of 308 codes × 960 identifiers = 3,252,480 texts, the same but `sr-Cyrl-ME` (ICU4C ships no currency names for it, as for its zone names); 37 skeletons with a currency × 91 numbers × 960 identifiers, the same but the full names in `sr-Cyrl-ME`.

41. **Sizes of the example apps now** (release, arm64; "stripped" is without the symbol table, which is what ships): the app with one date and a time zone 482 KB, stripped 333 KB; the app that also writes a number and an amount of money (`ICU4SNumbers`) 693 KB, stripped 469 KB. Of the 172 KB of code in the first app, 25 KB are the skeletons and 16 KB the plural rules, which it does not call (decision 29).

42. **A number formatter from a pattern or from a style of the locale** (what `DecimalFormat` of ICU4C does): `ICUNumberFormat.tables.formatter(style: .percent, in: .de)`, `formatter(pattern: "#,##0.00", in: .de)`, `ICUCurrencyFormat.tables.formatter(style: .accounting, currency: .usd, in: .en)`, and `ICUNumberOptions(pattern:)`. Styles: decimal, percent, scientific; standard and accounting for money. A pattern gives the digits, the groups, the increment, scientific notation, padding to a width (`*x#,##0.00`) and the text around the number. No new data: the patterns of the styles were already in the kind `numbers`. The code is in `ICU4SNumbers` (`NumberStyle.swift`).
    - The texts are those of `DecimalFormat`, also where it differs from the newer number formatter of ICU4C. **To check with you:** a style does not follow the locale's rule for a number with 4 digits. `formatter(style: .decimal, …)` in Spanish writes 1234 as `1.234`, as `NumberFormat::createInstance` of ICU4C does; `formatter(inLocaleIdentifier: "es")` (the settings) writes `1234`, as `NumberFormatter` of ICU4C does. If you want one behaviour for both, it is one line in `NumberFormat.swift`.
    - A pattern with a currency sign takes the digits of the currency, not those of the pattern (as ICU4C: `¤0.05` with Swiss francs rounds to 2 digits). The name of a currency in a pattern (`¤¤¤`) is in the plural form of the rounded number.
    - The width of padding does not count the space that goes between a currency and a digit (as ICU4C).
    - Not done: the settings of `DecimalFormat` that are not in a pattern (a multiplier, "parse" settings, the plural currency style `UNUM_CURRENCY_PLURAL`, the ISO and cash styles: these 3 are the settings `currencyWidth` and `precision` of the formatter).
    - Against ICU4C: 71 patterns and styles × 88 numbers × 960 identifiers = 5,998,080 texts, the same but the 3 known cases.
    - **A bug of the library found by this comparison and fixed:** a number above 10 to the power 40, rounded to an increment that does not divide it (the largest double to 0.015), had wrong digits. The division stopped after 40 digits. Now it goes to the decimal point; the test checks the text against exact arithmetic. (With such a number and this pattern ICU4C gives an error and no text; it is a known difference.)
    - The list of numbers of the comparisons had 3 lines twice: it has 88 numbers, not 91. The counts in the documents are corrected (the comparisons were always by distinct lines).

43. **The properties and setters of `DecimalFormat` are in the library, but not public yet.** ICU4C's data-driven test (`numberformattestspecification.txt`) changes a `DecimalFormat` after its pattern: `setMinimumFractionDigits`, `setRoundingMode`, `setPositivePrefix`, `setMultiplier`, `setFormatWidth` and 25 more. To run these cases the library has the same model as ICU4C: `DecimalFormatProperties` (what the pattern says and what the setters change, with the rules of the setters) and one function that turns the properties into the settings of the formatter (`oldToNew` of ICU4C). `ICUNumberOptions(pattern:)` and the styles use it. 378 formatting cases of ICU4C's file pass with it, with no case wrong.
    - **To decide with you:** whether the setters become public API (a type like `ICUDecimalFormat` with the properties of ICU4C), or the public way stays "a pattern, a style, or the settings of `ICUNumberOptions`". Now the type is internal and the tests reach it with `@testable`. My view: the settings of `ICUNumberOptions` say all of it in a clearer way, so a public `DecimalFormat` is only worth it for code that is moved from ICU4C or Foundation.

44. **The currency of a region is data of the kind `currencies`** (in root, 266 regions, 2.7 KB in the full data): `ICUCurrencyFormat.tables.currencyCode(ofRegion: "DE")` is `EUR`, and `localCurrencyCode(inLocaleIdentifier: "en-US")` is `USD`. It is the first currency of the region in CLDR's `currencyData`, as `ucurr_forLocale` of ICU4C takes it; a locale with no region (`en`) has no currency, as in ICU4C. The same as ICU4C for the 960 identifiers and for all 676 pairs of letters as a region.
    - **The cut:** an app ships the currency of the regions of its locales only (13 bytes for a region). An app with the locales `de` and `fr` ships none.
    - To format in the currency of the locale, the code takes the 3 letters and makes a formatter with `currencyCode:`. That is a currency at run time, so the configuration lists the currencies to ship. **To decide with you:** the tool could do this itself (a function `localCurrencyFormatter(in:)`, and a cut that adds the currencies of the regions of the locales of the app). I did not build it: it changes the manifest format, and that is yours to decide.
    - Not done: the keywords of a locale (`@currency=EUR`, `-u-cu-eur`, `-u-rg-`), as for dates.
