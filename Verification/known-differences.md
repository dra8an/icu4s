# Known differences from ICU4C

The comparison of every locale (`Scripts/verify-icu4c.sh`, results in `results.txt`) finds these differences. Each has a cause that is understood. The user said on 2026-11-16 that the first group is not important and easy to change later.

## 1. ICU does not follow the lookup rule of CLDR item by item

The tables follow CLDR: a value is looked up in the locale and its parents, and then through the "same as" rules of root, starting again from the first locale. ICU differs in 2 ways.

**A list in a resource file of ICU is always whole.** One value of a child locale brings along values that were resolved for another locale. **Resolved 2026-12-01 by decision 197** (the data build reads CLDR's production form, as ICU does): the cases were `es-PY`/`es-VE` (stand-alone short months, 110 names) and `ckb-IR` (Persian months, 36 names and 72 dates); CLDR's production form has these values written out (its logical groups), and the data build reads it now.

| Locales | What | Count |
|---|---|---|

**The reader of ICU4C applies "same as another set" after it collected what the calendar has in the locale.**

| Locales | What | Count |
|---|---|---|
| `cs`, `cs-CZ` | short months of the Dangi calendar: ICU the long Dangi name, the table `M01` | 48 names |
| `id`, `id-ID` | Sunday, stand-alone, in the Islamic calendars: ICU `Ahad`, the table `Minggu` | 10 names |

**In other calendars than the Gregorian one, ICU takes the patterns of a parent locale.** The patterns of a calendar are one list in ICU (4 time patterns, 4 date patterns, the patterns that join them). When a parent locale has that list for a calendar, ICU uses all of it, also where the child locale has other patterns. Since decision 98 the library finds them in the same way, so `af-NA` has `HH:mm` from `af` in the Buddhist calendar, as in ICU. What is left:

| Locales | What | Count |
|---|---|---|
| `es-419` and its 13 child locales, `kn`, `ks-Deva` (and their regions) | the time patterns in the calendars other than Gregorian: ICU has a generic list in these locales, with their own Gregorian times (`es-419` `h:mm a`, `kn` `hh:mm a`); the library takes the list of the parent (`es` `H:mm`, root `HH:mm`). In CLDR's files the generic list of these locales is only ↑↑↑ marks, as in `en-GB`, where ICU has no list, so no rule of CLDR's files tells them apart (decision 98) | best patterns with a time: 4 to 6 of 88 skeletons for each locale and calendar |

In the Gregorian calendar the patterns that join a date and a time are found as ICU4C finds them since decision 96 (the case of `fr-ML` is done).

**ICU ships no zone names for `sr-Cyrl-ME`** (in the comparison of all zones, ICU4C shows the names of Serbian in Latin script for it: `Darvin`, not `Дарвин`). Its folder of zone names has no file for this locale (the other folders have one), so ICU4C gives the names of root: `Berlin`, `GMT+1`. The table gives the Serbian names: `Берлин`. 168 of the compared lines.


**Resolved 2026-12-01 by overnight T5 (decision 202), with the likely regions in the data** (the full pack; an app asks for them with `{"keys": {"likely-subtags": ["on"]}}` and the product LikelySubtags; without them, as before): the week and the hour cycle are those of the likely region, as ICU4C (`dv`, `und-Thaa` MV, `und-Hira` JP, `en-Shaw` GB, `und-Latn` US; ICU4C's names of such an identifier, from the process's default locale, stay a difference). The history: **The week rule of a locale outside the data** (`dv`, `und-Thaa`, `und-Hira`): ICU4C finds the region of a locale through its likely subtags at run time (`dv` → `dv-Thaa-MV`: the week starts on Friday; `und-Hira` → `ja-Hira-JP`: Sunday). The library has the week rule of each locale of its data, so such a locale falls back to root (Monday). Found by `TestFirstDayOfWeek` of `caltest.cpp`. The same need as the hour cycle of a region that is not a locale of the data (item 4 of "Open" in `PROGRESS.md`): likely subtags in the data.

**Date intervals** (`DateIntervalFormat`): besides the line above, the differences of the Gregorian comparison are those of the names above: `sr-Cyrl-ME` 22 (zone names), and the 7 records of decision 93. In the other calendars, every difference is in a skeleton with a time (about 1,000 to 1,400 of 220,000 lines in the Japanese, Hebrew and Chinese calendars, of which about 900 are the 7 records): the time patterns of these calendars, as described above. Since decision 96 the joining patterns are ICU4C's. The skeletons with only a date are all the same.

**The fallback of 7 identifiers that the data has as records of ICU4C's run-time fallback** (decision 93): `sr-RO`, `sr-TR`, `ky-TR` have a likely script in CLDR 49 (Latin) that ICU 80's generated table of default scripts (`localefallback_data.h`) does not have, so ICU4C truncates them (`sr`, `ky`) (the cause, found 2026-12-01: ICU's generator of that table leaves out every `language_REGION → Latn` entry to save room, and `getDefaultScript()` then answers the language's own script, Cyrillic; an ICU bug, `~/Projects/dra8an/Docs/ICU4C-bugs/data/Default-script-table-older-than-CLDR-49.md`; decision 202 keeps CLDR); the library follows CLDR (`sr-Latn`, root). `ku-AM`, `ku-AZ`, `ku-GE`, `ku-TM` (Kurdish in Cyrillic, which has no data and no parent in CLDR): ICU4C falls back to the default locale of the process, the library to root, as for an unknown language. In `Scripts/verify-icu4c.sh dates` and `zones`, these 7 are the new lines of difference of every comparison that has all identifiers. In `lists`, they are the only differences (1,258 of 324,000 lines): e.g. `ku-AM` gets root's "x, i" where ICU4C gets English "x and i" from the default locale.

**Thai, Lao, Burmese, Khmer, Chinese, Japanese: resolved 2026-12-01 by overnight T6 (decision 204)**: ICU4C's dictionaries and engines are ported (the product SegmentationDictionaries; the data ships a language's dictionary when the app's locales have it): 306 texts of these scripts (`Verification/segment_dictionary_texts.py`) in 5 locales, all 6,120 boundaries as ICU4C; the rbbitst cases in these scripts (28 word, 30 line) pass. An app without the language's dictionary keeps a run of the script as one word. **Chinese and Japanese: resolved the same night by T6 step 2**: ICU4C's cjdict and CjkBreakEngine (with its NFKC step) in the product SegmentationDictionariesCJ: 749 texts in 8 locales (en th lo km my ja zh zh-Hant), all 23,968 boundaries as ICU4C; rbbitst's 43 word and 26 line cases in Han and kana pass. **Still differs: Japanese phrases** (lw=phrase, 33 rbbitst line cases): ICU4C uses its MlBreakEngine (a model of its own), not ported. The history: **Words and lines in Thai, Lao, Khmer, Burmese, Chinese and Japanese** (decision 126: no dictionaries): ICU4C splits a run of these scripts into words with its dictionaries ("日本語|の|テキスト|です"; a run of kana with no dictionary word, one character at a time); the library segments them by the rules alone, so a run of them is one word ("日本語のテキストです"). The segmentation component's texts have none of these scripts; ICU4X's random tests made by ICU4C 78.2's monkey (`components/segmenter/tests/testdata/*RandomTest_17.txt`, checked 2026-11-25) show it: of their 3,200 texts, every grapheme, sentence and line boundary is ICU4C 80's, and the word boundaries differ in 841 texts, all at kana, Han iteration marks and U+16FF0–U+16FF2.

**A mixed unit with a number beyond 64 bits** (found 2026-11-25 by the usage monkey: `unit/earth-mass usage/person` in `en-GB`, which writes a person's mass in stones and pounds): ICU4C's ComplexUnitsConverter keeps the whole numbers as int64, which overflows: "-2 st, 13,166,188,967,788,226,000,000,000 lb" for one earth mass. The library keeps them as Doubles (the same as int64 below 2^53): "940,460,515,871,804,400,000,000 st, 0 lb". Before, the library trapped there (an Int conversion of the clamped number). 90 lines of the usage monkey (earth and solar masses). Also lengths in feet and inches (found 2026-12-02 with MONKEY_SEED=20261202: `unit/parsec usage/vehicle` in `de-DE-u-ms-ussystem`, `en-US` and root: ICU4C "-8.323.129.961.205.065.473 ft, 4.096 in" for 100 parsecs).

~~The wide and narrow night of `ar-LY` and `ar-SA`~~ **Resolved 2026-12-01 by decision 197** (the data build reads CLDR's production form, as ICU does): 0 differences in the day periods of every identifier. The history: **The wide and narrow night of `ar-LY` and `ar-SA`** (B, BBBB, BBBBB at night; found 2026-11-25 by the interval monkey in every identifier, then compared at every hour in every identifier: the only day periods that differ but the 7 identifiers of decision 93): ar-LY and ar-SA have an abbreviated night2 of their own ("ل") and no wide one; ar's wide night2 is CLDR's "inherit" mark. ICU4C's data has ar's wide night2 written out ("ليلاً"), so these locales get it; the library's data keeps the mark as no value, so the wide night falls back to the abbreviated set and finds "ل". Writing out the marks of the day periods (and of other names) by a rule was tried and dropped: ICU4C's data writes out only some of them (not es's stand-alone months, nor most day periods), and the rule broke 1,312 names and 1,596 day periods that agreed. 8 texts of the 72,000 of that check. **The cause, found 2026-12-01:** ICU4C's data is built from CLDR's production form, which CLDR's `GenerateProductionData` writes with the options `logicalGroups` and `constrainedRestoration` (both on by default): when a locale has a real value for any path of a logical group (for day periods: every period of one context and width), every `↑↑↑` of that group in the file is written out with its resolved value. ar's format wide has real morning1 and morning2, so its night1 and night2 are written out ("في المساء", "ليلاً", by root's alias to abbreviated); ar_SA's wide is all `↑↑↑`, so nothing is written there and ICU4C falls back to ar's written-out "ليلاً". The same rule writes ar_SA's abbreviated night1 out ("في المساء"), because its night2 "ل" is real. CLDR's own resolution of the vetting form gives "ل" (the library's text): the production step changes what the child locales inherit. Question 48.

**A letter in a date pattern that is no field** ("i", "n", "N", "p", "T", …; found 2026-11-25 with 400 malformed patterns): ICU4C's format stops at it with an error (U_INVALID_FORMAT_ERROR) and gives the text up to there; the library writes nothing for the letter, goes on, and names it in `unsupportedFields` when the formatter is made. With such letters left out (and the zone letters, which the comparison's tool writes without a zone), the 756 texts of those patterns are the same: quotes that are not closed, doubled quotes, long runs of a letter, signs and characters outside ASCII.

**Adar II with six or more letters M** (found 2026-11-25 by the date pattern monkey with the seed 3): in a Hebrew leap year, ICU4C writes Adar II as 14 with `MMMMMM` or more (the index of its name, for 3 to 5 letters, written as a number), and 7 with `MM`; the library writes 7 for both. ICU4C's bug (`~/Projects/dra8an/Docs/ICU4C-bugs/calendars/Hebrew-Adar-II-as-month-14-with-six-letters.md`), not copied, as the others. **Decided alone.**

**Weeks at the end of negative Persian and Islamic years** (w and Y; found 2026-11-25 by the calendar monkey on 10,000 random days from year −2000 to 6000): ICU4C's leap years of negative Persian and Islamic (civil, tabular, Umm al-Qura) years use C's `%`, so its week fields put the last days of some such years in week 53 while the next day, in the same week, is week 1 of the next year; its dates are right. The library gives week 1 of the next year (`~/Projects/dra8an/Docs/ICU4C-bugs/calendars/Leap-years-of-negative-Persian-and-Islamic-years.md`). 17 of 180,000 lines; none in the years from 1600 that `Scripts/verify-icu4c.sh dates` checks.

**The related year of the Amete Alem calendar** (pattern letter r in `ethiopic-amete-alem`; found 2026-11-25 by a calendar monkey: 10,000 random days from 1600 to 2400 in 18 calendars): ICU4C writes the Amete Alem year + 8 ("7373" for a day of 1873), its own bug (`~/Projects/dra8an/Docs/ICU4C-bugs/calendars/Amete-Alem-related-year-off-by-5500.md`); the library writes the Gregorian year (1873), as for `ethiopic`. **Decided alone** (as D50b: ICU4C's bugs are not copied). Every other field of the 18 calendars agrees after the Hebrew fix of the same day (a year that began a day late, from the engine of swift-foundation).

**Points in time far outside history** (found 2026-11-25 by formatting extreme values, ±infinity, ±1e300, ±9.3e18, ±8.64e15 milliseconds' worth of seconds and more, in every calendar): both pin the time to the same limits and agree in every calendar but two. In the Hebrew calendar ICU4C writes the year 5000000 where the year is above that (its limit of the year field: 5,832,655 at the end of time), the library the year itself; in the Chinese and dangi calendars ICU4C writes nothing at all before about 180,000 years ago (its astronomy gives up), the library the date. 72 of 810 lines of that check, all beyond ±180,000 years (2 more, the minus sign of a negative Chinese cycle in Arabic, are fixed).

**The generic zone names of `sh`** (found 2026-11-25 by the zone monkey, `Verification/zone_monkey_instants.py`): ICU4C's `addLikelySubtags` leaves the legacy code `sh` as it is (no region), so its zone names take the region 001 to choose the golden zone of a metazone (Europe/Paris for Central European time); the library follows CLDR (`sh` is `sr-Latn`, region RS, Europe/Belgrade). Where the two golden zones had other offsets (May 1977: Paris in summer time, Belgrade not), the generic names differ: ICU4C "CET" for Africa/Tunis, the library "CET (Tunis)", as ICU4C gives for `sr-Latn` itself. 38 of 6,390 lines of `sh` in the zone monkey.

**An unknown language** (`xz`, `xz-RO`, `wuu`): ICU4C falls back to the default locale of the process (en-US for the oracle), the library to root. The result of ICU4C depends on the machine; the library does not copy it.

**Resolved 2026-12-01 by overnight T5 (decision 202), with the likely regions in the data** (the full pack; an app asks for them with `{"keys": {"likely-subtags": ["on"]}}` and the product LikelySubtags; without them, as before): root with keywords has the week and hour cycle of en-Latn-US, as ICU4C (the `rg` week check: 9,288 → 9,072, only the 7 identifiers of decision 93 left; 4 more `rg` checks better). The history: **Root with a keyword** (`und-u-hc-h11`): ICU4C reads the identifier as an empty language, and its pattern generator then finds the hour formats of a region through likely subtags (`en-US`: "h"), so "C" gives "K a"; plain root has the hour formats of the world ("H"), and so has the library for both. 12 of the 337,568 best patterns with `hc`; with `rg`, 20 styles and 21 best patterns for each value, and for `rg=zzzzzz` (a value that ICU4C does not accept) the week fields too, 216 lines (ICU4C infers en-US: Sunday). The same need as above: likely subtags at run time.

~~3 texts of relative dates in `ur-IN`~~ **Resolved 2026-12-01 by decision 197** (the data build reads CLDR's production form, as ICU does): 0 of 199,987. The history: **3 texts of relative dates** (the kind `dates/relative`) in `ur-IN`: a weekday in the narrow width, and the future of a week in 2 widths, where CLDR's file marks plural forms and items of `ur` as inherited (↑↑↑) and ICU4C's converter writes resolved texts that the library's reading of the marks does not give. 3 of 200,117 values. (The cases of `ckb` and `fr-CA`, an approved ↑↑↑ that resolves to an unconfirmed text, are done: decision 95.)

One thing where the code follows ICU4C and not the calendar: 1582 has 355 days, but for the week of the year ICU4C counts 365, and so does this code.

## 2. Eras that the calendar code of ICU4C adds

They are not in the data of CLDR for these calendars.

| Calendar | ICU4C | The table |
|---|---|---|
| Chinese, Dangi | one era, with the Gregorian name of era 0 | no eras |
| `ethiopic-amete-alem` | one era | 2 eras, because root says "the same as `ethiopic`" |

The 2 Gregorian eras of the Japanese calendar are not in this list any more: CLDR says that the Japanese calendar inherits them, and the table now has that rule.

**The far ends of the Chinese calendar.** ICU4C's Chinese calendar fails (an error, and no fields: the oracle prints only the literal text) from 2,147,578,099,200 seconds after 1970 (the first day of the Chinese year 70024) on, and before -54,996,148,022,400 seconds (about 1.74 million years BC), where its astronomical computations leave the range of 32-bit numbers. The library gives a date there (`70024 正月 1`). `dtfmttst.cpp` TestChineseCalendar23043 expects that error. The calendar functions have no way to report an error; one would change the C form of the calendars for dates that no app shows.

## Number formatting

Compared with ICU4C: 133 skeletons × 88 numbers × 960 identifiers (11,235,840 texts), and the symbols and names of 308 currency codes (3,252,480 texts). ICU4C ships no currency names for `sr-Cyrl-ME` and gives those of Serbian in Latin script (2,006 names, and 528 amounts with a currency name). 2 more differences, both where the library is right and ICU4C 80 is not:

| What | ICU4C | The library | Count |
|---|---|---|---|
| An exponent of 2 or more digits, in a numbering system with digits outside of the first plane of Unicode (`adlm` in `ff-Adlm`, `cakm` in `ccp`) | puts each next digit one UTF-16 unit before the last, which cuts a digit in 2 halves: the text is not valid | the digits in their order | 5,712 texts in 16 locales |
| A number above 10 to the power 34, rounded to an increment that is not 1 or 5 of a power of 10 (`precision-increment/0.25` with the largest double) | divides with 34 digits and loses the digits after the 16th: `179,769,313,486,231,600,…` | every digit: `179,769,313,486,231,570,…` | 2,880 texts |
| A Double scaled by a factor (`scale/-1`, `scale/1E3`) and then rounded at a digit beyond its shortest form (found 2026-11-25 by the range monkey: `unit/kilogram rounding-mode-floor scale/-1` with 4196.484) | multiplies the approximate digits of the double (DecimalQuantity::multiplyBy calls toDecNum without convertToAccurateDouble; the same cause as the line above, in the Jira draft `numbers/Digits-lost-rounding-a-large-number-to-an-increment-jira.md`): `-4,196.484001 kg` | the shortest form of the double, scaled exactly: `-4,196.484 kg` | 24 of 691,200 range lines; with `scale/100 … rounding-mode-unnecessary` also whether the scaled double is exact (4.5001999999999995: ICU4C `450.02`, icu4s an error; 4196.484: ICU4C an error, icu4s `419,648.4`), 288 lines. With the monkeys' other seeds (2026-11-25): up to 864 range lines of the same skeletons; and in a usage with significant digits, a converted double just below a power of ten (0.001 `cup-jp` in cm³ is 0.09999999999999999): ICU4C takes the magnitude of its approximate digits (0.1) and floors at the hundredth, `0.09 cm³`, icu4s at 2 significant digits of the double, `0.099 cm³` (12 lines of 115,200) |
| Floor or down rounding to significant digits of a Double just below a power of ten (found 2026-11-25 by the unit-usage monkey with `MONKEY_SEED=13`: `unit/cup-jp usage/default rounding-mode-floor` with 0.001, converted to 0.09999999999999999 cm³) | takes the magnitude from the Double's approximate digits (0.1) and floors the exact Double there: "0.09 cm³"; `fixedSignificantDigits(2)` floors 99.99999999999999 to 90 | rounds the exact value at its own magnitude: "0.099 cm³", 99 (as ICU4C with the same digits as a decimal string). An ICU4C bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/numbers/Significant-digits-floor-of-a-double-below-a-power-of-ten.md`, Jira draft #25) | 13 of 115,200 lines of that seed |
| `rounding-mode-unnecessary` with a Double (found 2026-11-26 by the range monkey, seeds 80–99, where the numbers are Doubles; with the same numbers as decimal strings ICU4C and the library agree on all 462 ends) | takes a Double's digits from its approximate form: an error for 4418.6 with `.##` (no rounding needed; 10.6 and 4418.5 are fine), and no error for 7.560099999999999 with the default 6 fraction digits (its digits past the 15th taken as noise, so as 7.5601) | rounds the Double's shortest digits: "4,418.6", and an error for 7.560099999999999. The first is an ICU4C bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/numbers/Unnecessary-rounding-error-for-a-double-that-needs-none.md`, Jira draft #27); the second is ICU4C's heuristic for Doubles, which the library does not have (a Double is its shortest digits everywhere) | 2,032 and 1,664 range lines in 20 seeds |
| The long name of a currency with its own pattern and an empty symbol: the Portuguese escudo in `pt-PT` (CLDR: the symbol U+200B, the cifrão "$" as decimal separator), `unit-width-full-name` (found 2026-11-24 with ICU4X's tests, `CurrencyFormatterICU4XTests`) | keeps the currency's own pattern, with its space and empty symbol, inside the long-name pattern: `12,345$67\u{A0}\u{200B} escudos portugueses` | writes the number with the currency's separators in the long-name pattern, as ICU4X: `12,345$67 escudos portugueses` (an ICU4C bug, not copied; the user, 2026-11-24: "keep it") | 1 case seen; the currency monkey (2026-11-25) finds the same in `pt-CV` (the escudo of Cape Verde, CVE) and `pt-MO` (PTE), 5 lines each. (ICU4C's data gives these currencies the locale's currency pattern as their own; a data change that copied it was tried and dropped, as it brought this text back. The same cause in every identifier, 2026-11-25: EEK in `et` with accounting signs, ICU4C "−2.50 kr" with that own pattern, the library "(2.50 kr)" with the locale's accounting pattern; 1 line of 4,650,000. With the monkey's other seed: the Luxembourg franc LUF in `de-LU` (its own pattern "#,##0.00 ¤" with the symbol "F"): ICU4C "0 F Luxemburgische Franc" with the symbol inside the long name, the library "0 Luxemburgische Franc"; and the escudo PTE in `pt-MO` with accounting signs, as EEK above.) |

Number patterns and the styles of a locale (`DecimalFormat` of ICU4C): 71 patterns and styles × 88 numbers × 960 identifiers (5,998,080 texts). The same 3 cases: 4,112 texts with an exponent in digits outside of the first plane; 1,920 with the largest double to an increment (the patterns `#,##0.25`, where ICU4C loses digits, and `#,##0.015`, where ICU4C gives an error and no text; the library writes every digit); 88 with the name of a currency in `sr-Cyrl-ME`.

## Units: the data

The kind `units` of the pack, compared value by value with ICU4C's unit data files (`icu4c/source/data/unit`): 1,373,271 values the same for the 960 identifiers. **Resolved 2026-12-01 by decision 197** (the data build reads CLDR's production form, as ICU does): all 1,405,792 values of the comparison are the same (it said 28 before). The history: 24 values are in ICU4C's data and not in the pack: the short pattern for a minute in Serbian in Latin script (`sr-Latn` and its 11 children), for the plural forms "one" and "few". Their text is the text of the pattern for "other", which the library takes when a form has none, so no number is written differently.

## Units: the texts

Every unit of CLDR (238) in 3 widths with 14 numbers, and the names of the units, for the 960 identifiers: 10,281,600 texts. The same but 3,995 in `sr-Cyrl-ME`: ICU4C ships no unit data for it and writes the texts of Serbian in Latin script (as for its currency names and zone names).

Compound units that CLDR does not have as one unit ("square-kilometer-per-hour"), old names of units and texts that are no units: 40 identifiers in 3 widths with 14 numbers for the 960 identifiers, 1,612,800 texts. The same but 980 in `sr-Cyrl-ME` (as above). Not compared: the name of a compound unit (ICU4C gives an empty name, the library gives none).

Mixed units and the unit of a region for a usage: 38 number skeletons with 13 numbers for the 960 identifiers, 474,240 texts. The same but 143 in `sr-Cyrl-ME` (as above).

**A unit that does not exist in a skeleton** (`unit/foobar`, `numbertest_api.cpp` unitUsageErrorCodes): ICU4C rejects the skeleton when it reads it (U_NUMBER_SKELETON_SYNTAX_ERROR). icu4s reads skeletons in `Numbers`, which does not know the units of the data, so the skeleton is read, and the error comes when the formatter is made (it has no unit of that name). Same result for an app, one step later.

**A negative rounding increment in a skeleton** (`precision-increment/-5`, found 2026-11-25 by malformed skeletons, `Verification/number_malformed_skeletons.py`): ICU4C takes it and writes "-0" for 1 (and "-0E0", "-0%" with other settings); the library rejects the skeleton, as an increment is a positive number. 315 of 44,985 lines of that comparison.

**A per unit whose second part's name keeps a "{0}"** (found 2026-11-25 by the unit monkey in every identifier): `unit/fortnight-per-hectoacre-foot unit-width-narrow` in `ha` and its 3 children. Both read "hectoacre-foot" as hecto-acre × foot, and ha's narrow foot has no letters ("{0}′"), so the name of the second part is "hek⋅{0}" in both (the same text in both for `unit/hectoacre-foot`). In the per pattern ICU4C drops that "{0}" ("1 fw/hek⋅"), and the library fills it ("1 fw/hek⋅1 fw"). Neither is a real name; not changed. 28 lines of 7,000,000.

**`unit/generic` in a skeleton** (found 2026-11-25 by the unit monkey, `Verification/units_monkey_skeletons.py`): CLDR's unit temperature-generic ("°") is the one unit with names that is not in the conversion table of units.xml, so ICU4C's identifier parser (MeasureUnit::forIdentifier) does not know "generic" and rejects `unit/generic` (`measure-unit/temperature-generic` works). The library finds a unit by its names as well, so `unit/generic` writes "1°". The unit monkey's other 62,916 of 63,000 lines are the same; these 84 (14 per locale) are the only difference. Not changed: rejecting it would take a path that knows where a unit came from, for no gain to an app.

**A unit's suffix inside the next subtag** (found 2026-11-29 by the unit skeleton monkey with the seed 98:
`unit/petajo-jp-kilocalorie-item-per-millibar`, 42 lines): ICU4C refuses `calorie-item`, `kilocalorie-item` and
`british-thermal-unit-item` (a syntax error): its tokenizer takes the longest unit by characters, `calorie-it`, and then
fails on "em". UTS #35 makes a suffix component (`it`) a whole subtag, so these are calorie × item; ICU4C's own
normalized identifier of `item-calorie` is `calorie-item`, which it then refuses. The library parses them by subtags:
not copied (ICU4C bug #32, `~/Projects/dra8an/Docs/ICU4C-bugs/numbers/Unit-identifier-suffix-matched-inside-a-subtag.md`).

## Display names: the data

The kinds `names/languages`, `names/scripts`, `names/regions` and `names/locales`, compared value by value with ICU4C's data files (`lang/*.txt`, `region/*.txt`, the context transforms of `locales/*.txt`): 897,566 values the same for the 960 identifiers. 2 values are in ICU4C's data and not in the pack: the short name of Hong Kong in `oc-ES` and of the United States in `sw-KE`. Both are the same as the plain name of the region there, so a text is the same with or without them.

## Display names: the texts

`Scripts/verify-icu4c.sh` compares 2,726 items (the name of each of the 960 locales and of 200 identifiers with special parts or unusual forms, of each language, script, region, variant, key and key value that English has a name for, and codes with no name) with 8 settings, and 2,428 items of the older functions (`uloc_getDisplayName` and its parts), in the 960 locales: 23,258,880 names. 36 differ, all in `sr-Cyrl-ME`: the name of a currency in the name of a locale ("en-u-cu-usd") is Latin in ICU4C and Cyrillic here, the difference of the currency data that section "Number formatting" describes.

**Dialect names of a locale with a script and a region** (from 2026-11-24, group D point 50b; the user: "yes, fix it in
icu4s overnight"): with `dialectNames`, icu4s gives the name of language and script when there is none of all 3 parts,
as CLDR and ICU4J ("zh-Hant-TW": "Traditional Chinese (Taiwan)"); ICU4C 80 looks only for the name of all 3 parts
("Chinese (Traditional, Taiwan)"), because `LocaleDisplayNamesImpl::localeDisplayName` does not empty its buffer
between the lookups (Docs/ICU4C-bugs/display-names/Dialect-names-buffer-not-cleared.md). 30,236 names of the comparison
differ only in this (26 identifiers, the 2 dialect settings, in 765 locales; 44 of them in sr-Cyrl-ME).

A code of 3 letters in an identifier ("eng-USA") becomes the code of 2 letters by CLDR's aliases; ICU4C has 2 older lists in its code. 2 languages and 52 regions differ (decision 51); `Verification/three_letter_codes.py` prints them. These codes are not in the comparison above.

One thing is the same as ICU4C 80 and not as CLDR describes it: with dialect names, a locale with a script and a region gets a dialect name only for all 3 parts (decision 50).

## Converters

- **`ucnv_getNextUChar` on bad input of converters with states.** ICU4C converts one character at a time with an output buffer of one code unit, which stops a converter in the middle of its work: after it backed out of a bad escape sequence, or between the units of a callback's output. The library converts the shortest piece of input that gives a code point and keeps the rest of the output, as ICU4C's overflow buffer does; it gives the same code points, but where a converter read back over bytes, it can report a different place in the input. In the comparison (`Scripts/verify-icu4c.sh converters`): 793 of 357,552 sequences, in ISO-2022, UTF-7 and IMAP, CESU-8, LMBCS, compound text, BOCU-1, SCSU and gsm-03.38 (its illegal byte, which has no input). Conversion with `convert`, `decode` and `encode` has no such difference. The getNextUChar tests of ICU4C's `nucnvtst.c` all pass.

## Dates (PlainDate)

What PlainDate matches (decisions 102 to 105): the day of each date is the user's swift-foundation calendar code, and so ICU; the arithmetic (added, until) is ICU4X's rules. ICU4X's tests differ where the days differ:

- **The Chinese and Korean years before 1645**, which ICU4X approximates (its "simple" years by mean lengths): 226 `until` cases of ICU4X's snapshots between days before year 72. Counted in `ICU4XDateArithmeticTests`.
- **The Gregorian-based calendars before 15 October 1582** are Julian, as in Foundation and ICU; ICU4X's are proleptic Gregorian. No case of ICU4X's snapshots differs; `GregorianChangeTests` pin the change.
- **Accepted by the user (2026-11-19, decision 107):** at the ends of the range of ECMAScript dates (100,000,000 days from 1970, about the years -271,821 and 275,760) the astronomy of the Chinese calendar code gives a month that is not 29 or 30 days long, and the `assert` in `_CalendarChinese.year(relatedISOYear:)` stops a debug build. A release build went on with that month, but there the years do not meet: a day can fall between one year's end and the next New Year, and `fromRataDie` trapped on it (found 2026-12-09 in the review of overnight T28: 93 of 400 days near the year 248,000). Since then such a day gets the previous year's last day, an approximation, and no release build traps (8,004 far days of both calendars at both ends checked; the comparison of 1645–2100 as before). ICU4X uses its approximation there. `ICU4XExtremaTests.check_ecma_extrema` leaves the Chinese and Korean calendars out. Years within ±10,000 work (`ICU4XContinuityTests`).

## Calendar arithmetic against ICU4C's add (overnight T27, decision 102)

PlainDate's `added` and `until` follow Temporal's rules (decision 102: a date is a value; ICU4X's arithmetic), not
ICU4C's Calendar::add and fieldDifference. `Scripts/verify-icu4c.sh calendararithmetic` compares them on 40,000 seeded
cases in the 16 calendars that both have (1950–2050; durations of one field and of all four, both signs): 39,850 are the
same, and each of the other 150 is of one of 3 kinds, all by design (`Verification/calendar_arithmetic_known.py` sorts
them and prints any other as new; 6 other seeds, 240,000 cases: none new).

- **The day constrained once (adds; 11 of the 150).** ICU4C adds one field at a time and constrains the day after each;
  Temporal adds the years and months together and constrains once. 1988-02-29 minus 1 year 4 months 2 weeks 11 days:
  ICU4C goes to 1987-02-28 after the year, then ends at 1986-10-03; icu4s ends at 1986-10-04. Only from a day 29 or
  later (or the last days of the 13th month of the Coptic and Ethiopic calendars), 1 or 2 days apart.
- **A month counted at a month's end (differences; 19).** ICU4C's fieldDifference counts a month whose day is
  constrained onto the target; Temporal counts it only when the start's day fits. 1952-03-29 to 1963-02-28: ICU4C
  10 years 11 months, icu4s 10 years 10 months 30 days. The same at the 13th month of the Coptic and Ethiopic
  calendars (5 or 6 days), and a day apart where ICU4C constrained the years before the months.
- **Leap months (the Chinese, Korean and Hebrew calendars; 120).** Adding years, ICU4C keeps a month's place in the
  year and Temporal its month code: Korean 1984-M10L-16 plus 5 years is 1989-M11-16 in ICU4C, 1989-M10-16 in icu4s (a
  leap month becomes the month of its number in a year without it; ICU4X does the same). The months between then
  differ by one, and the days by the 29 or 30 days of the months between. In the Hebrew calendar, across a year of 13
  months, ICU4C counts 2 years where Temporal counts 1 year 12 months (5760-M05L-17 to 5758-M06-14: −2 years −3 days,
  and −1 year −12 months −3 days).

## Against ICU4X itself (overnight T28, decision 235)

`Scripts/verify-icu4c.sh icu4x` compares icu4s with ICU4X 2.4.0 where ICU4X is the bar.

- **The Chinese and Korean days before 1921** (63,334 of the 333,100 days of 1645–2100): icu4s has ICU's days, computed
  for every year (decision 105: the day of a date matches ICU); ICU4X has published tables from 1900 (the Qing years,
  `qing_data.rs`) and 1912 (`china_data.rs`, `korea_data.rs`) and another computation before. From 1921 all the same.
- **The patterns of the field sets** (decision 108): icu4s gives ICU4C's pattern generator the skeleton of ICU4X's rules
  and takes ICU4C's patterns, so the patterns are the data of each side: of the 87,912 patterns without a zone in every
  locale (Gregorian, 2025-01-05 14:07), 54.5% the same, 36.3% the same skeleton (the same fields and widths in another
  order or with other literal text), 9.2% other: the numeric widths of short patterns (3,794: "d/M" and "MM-dd"),
  hour cycles and day periods (3,542: "h a" and "HH"), the width of the era with `withEra` (about 400: ICU4C's generator
  keeps the locale's "GGGGG", ICU4X's data generation sets the abbreviated "GGG" for every length), the minutes of
  ICU4X's "EEEE H:m" (288), and patterns with the week year "Y" that ICU4C's data gives (de, gd, ki, ksh, pt, sc: 40).
  None differs in the skeleton that the rules of the field set give.

## The building blocks of decisions 108 and 109

Each is compared with ICU4C in every identifier (`Scripts/verify-icu4c.sh numbers` and `dates`); the differences are the ones above, and no new one:

- **The small number formatters** (858 cases and 72 ranges × 1,000 identifiers, against ICU4C's NumberFormatter with the skeleton that writes the same digits): the 7 identifiers of decision 93, the currency and unit names of `sr-Cyrl-ME`, an exponent in digits outside the first plane.
- **Field sets** (101 field sets × 7 instants × 18 calendars × 1,000 identifiers, against ICU4C's pattern generator and SimpleDateFormat with the skeleton of each field set): the 7 identifiers, `es-PY`/`es-VE` short months, `sr-Cyrl-ME` zone names, `ckb-IR` Persian months, `cs` short Dangi months, and, with a time in the calendars other than Gregorian, the time patterns of `es-419` and its children, `kn` and `ks-Deva` (section 1).
- **Ranges of field sets** (DateIntervalFormat with the skeleton of each field set) and **relative time** (RelativeDateTimeFormatter with a NumberFormat of the same digits): the 7 identifiers, the names above, and the relative texts of `ur-IN`.

What ICU4C cannot show, because it has no such API, is ICU4X's own choice of a pattern: the library takes ICU4X's rules for the skeleton of a field set, and ICU4C's pattern generator for its pattern, so a text can differ from ICU4X's where ICU4X's matcher picks another pattern (decision 111). The examples of ICU4X's documentation of field sets and of its decimal number pass (`DateTimeFormatterTests`, `DecimalNumberTests`).

## Bidi (decision 131)

The comparison with ICU4C's ubidi (`Scripts/verify-icu4c.sh bidi`, 60,000 lines): 84 lines differ, in 2 ways. In both, icu4s does what UAX #9 says, and passes Unicode's BidiTest.txt and BidiCharacterTest.txt.

- **Several paragraphs with the direction `auto` (79 lines).** ICU4C's ubidi with UBIDI_DEFAULT_LTR resolves a paragraph without a strong letter, after a right-to-left paragraph, partly as if it went on in that direction: for "\u05D0\n:.2" it says the second paragraph has level 0, but gives the digit level 2 (UAX #9 resolves each paragraph by itself: rule W7 makes the digit L, level 0). icu4s gives each paragraph its own resolution.
- **A mark after a paired bracket that N0 resolved (5 lines).** UAX #9's note on N0: the characters that were NSM before W1 and immediately follow a paired bracket that N0 changed to L or R take its type. ICU4C does not do it in these texts: "\u05D0 b\u4E2D \u4E2D1%{$\t21\u05B0}\u0300" (right to left): U+0300 after "}" is level 2 in icu4s (like the bracket), 1 in ICU4C; the same with "\u3008...\u232A\u0300" and "[1]\u05B0". The same shows in spoof checking's bidi skeleton (found 2026-11-27 with `MONKEY_SEED=28`, 1 of 80,000 lines): in "ج[אس⃝⃞»⃝]҈" from left to right, U+0488 after "]" stays with its base in the library and goes to the end in ICU4C.
  The same in the bidi skeleton of the spoof checker (uspoof_getBidiSkeleton, which reorders with ubidi): with
  `MONKEY_SEED=20261214`, 1 of 80,000 lines, U+0488 j U+0628 ( U+05E8 ) U+0488 U+20DD in direction L: the marks after
  ")" go with the bracket in icu4s ("... 28 488 20DD 5E8 29 628"), ICU4C keeps them at the end ("... 29 628 488 20DD").

- **A trailing explicit embedding in the bidi skeleton's "mixed" test** (found 2026-12-12 by the spoof monkey with
  `MONKEY_SEED=64`, 1 of 80,000 lines). ICU4C's ubidi_writeReordered writes a line whose levels all have one parity as
  one run unless its direction is UBIDI_MIXED, which it decides from flags recalculated in resolveExplicitLevels: there
  an LRE, RLE, LRO, RLO or PDF adds only a BN flag, and the side of an embedding counts only through the E (or O) flag
  of the next normal character whose explicit level differs; an N0-resolved bracket counts as its resolved direction.
  icu4s's `Bidi.isMixedDirection` counts LRE/LRO as left-to-right (and RLE/RLO as right-to-left) on their own. In
  PDF U+05BA RLI U+05C2 U+0637 U+0300 LRE (right to left) the LRE is last, with nothing after it: ICU4C calls the line
  not mixed and writes it as one run, so RLI stays between U+0300 and U+05C2 and the skeleton is 637 300 307 307;
  icu4s calls it mixed, writes the isolate as its own run, and the skeleton's NFD puts U+05C2 (class 25) before U+0300:
  637 307 300 307. The levels and the visual order of both are the same (the bidi comparison agrees). Not fixed: a
  faithful port of ICU4C's flags needs the explicit levels and the N0 results of the resolver, which are not kept (for
  the user: an overnight task).

- **An FSI whose isolate a paragraph separator ends** (found 2026-11-26 with other seeds: 7 lines in 20 seeds, direction `rtl`; with `MONKEY_SEED=20261203` also one text with `ltr`): ICU4C decides the FSI's direction from text after the separator: "FSI , PS a" gives the comma level 2 and "FSI , PS alef" level 1; UAX #9 (P2 on the text up to the end of the paragraph) gives level 2 for both, with no strong letter before the separator, as icu4s does. An ICU4C bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/bidi/FSI-direction-read-past-the-paragraph-end.md`, Jira draft #28).

- **An angle bracket paired a second time with its synonym** (found 2026-12-02 with `MONKEY_SEED=20261203`: 4 lines, 2 texts, `ltr` and `auto`). U+3009 and U+232A are canonically equivalent closing brackets of U+3008 and U+2329. In "U+3008 U+3009 alef U+232A bet" (left to right), U+3008 is closed by U+3009 at once; U+232A has no opening left and is a neutral between two R, level 1 (BD16 pairs an opening bracket once). ICU4C pairs U+232A with U+3008 a second time and gives it level 0: for an opening angle bracket it stacks an entry for each closing synonym, and removes the other entry when N0b or N0c resolves the pair, but not when the pair has no strong type (N0d). An ICU4C bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/bidi/Angle-bracket-synonym-paired-twice-after-an-empty-pair.md`, Jira draft #33); the test `BidiTests.angleBracketSynonymAfterAnEmptyPair`.

Not differences: ICU4C's ubidi_getLevels gives the paragraph level for every character when all the levels of the text have the same parity (it sets the direction to LTR or RTL), and a line object does it too; the order is the same. The comparison applies that to both sides (`Verification/compare_bidi.py`).

## Collation: numeric comparison after an equal prefix (found 2026-11-27)

The collation monkey with `MONKEY_SEED=46` (1 string in 44 locales, the option numeric): "٦१x" (Arabic-Indic 6, Devanagari 1) against "٦S". ICU4C's ucol_strcoll says before in tailored locales (ar, da, ja, ...) although its own sort keys say after (root and en: after both ways). After the equal prefix U+0666 it backs up into a number only when the next character is a digit by `CollationData::isDigit`, which asks the tailoring's CE32: for an untailored digit that is a fallback, not DIGIT_TAG, so the comparison starts again inside the number. The library's comparison agrees with the sort keys. An ICU4C bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/collation/Numeric-strcoll-disagrees-with-sort-keys-after-an-equal-prefix.md`, Jira draft #30).

## Collation: the option keywords of an identifier (decision 164)

`Collator(locale:)` reads `-u-ks-`, `-u-ka-`, `-u-kv-`, `-u-kf-`, `-u-kc-`, `-u-kn-`, `-u-kb-` and ICU4C's legacy `@colStrength=...` forms, as ICU4C does (the comparison: 30 identifiers with keywords, 14,640 lines, the same). Where icu4s differs by design: a value that ICU4C refuses (`-u-ks-bogus`, `-u-kv-digit`) and the deprecated `@colHiraganaQuaternary=...` and `@variableTop=...` make ICU4C's `ucol_open` fail; icu4s has no failure there and ignores them. `-u-kr-` (script reordering) is read by ICU4C and not built in icu4s (decision 129), so it is ignored. `-u-kk-` (normalization check) is ignored: icu4s always normalizes, which gives the same order.

## Collation: contractions before a precomposed Hangul syllable (found 2026-11-21, decision 136)

The engine of the module Collation (the user's branch) decomposes its input to NFD before it matches contractions, so a
contraction whose next character is a precomposed Hangul syllable does not match: "\uFDD1\uAC00" gets another sort key
than in ICU4C (root: ICU4C 7C 04 02 ..., icu4s FE 12 37 E2 ...). ICU4C matches it on its FCD text. In ICU4C's data such
contractions are the U+FDD1 script boundaries of the alphabetic index (and U+FDD0 ones of some tailorings), which do not
occur in ordinary text; ICU4C gives the decomposed form the same key as icu4s. The alphabetic index works around it
with ICU4C's keys of its boundaries. Not fixed: the run did not change existing modules (Docs/Swift-Foundation-bugs/port-collation/
Contractions-before-a-Hangul-syllable-2026-11-21.md).

## Collation: Vietnamese strings with a horn, a dot below and a circumflex (found 2026-11-25 by the collation monkey with the seed 5)

O with a horn, a dot below and a circumflex in `vi`: ICU4C gives the precomposed forms (U+1EE2 U+0302, U+01A0 U+0323 U+0302) the primary weight of Ô and the decomposed forms (O U+031B U+0323 U+0302, U+1ECC U+031B U+0302) that of Ơ, though the four are the same text. The library gives all four Ơ, as the UCA's longest match (O + horn) does. ICU4C's bug, not copied (`~/Projects/dra8an/Docs/ICU4C-bugs/collation/Vietnamese-canonical-equivalents-sort-apart.md`). **Decided alone.** 8 lines of 720,000. The same in `lt` (seed 6): U+1E57 U+0301 (ṗ + acute) keeps the dot above's secondary weight in ICU4C, p U+0307 U+0301 drops it, as the lt tailoring wants; the library drops it in both, 7 lines.

## Collation: text that is not FCD (found 2026-11-25 by the collation monkey)

ICU4C's collators work with normalization off by default (UCOL_NORMALIZATION_MODE): they give canonically equivalent texts
the same key only when the text is FCD, and its documentation leaves the result for other text open. A text whose marks
need canonical reordering across characters ("\uFF71\u0304\u0338": U+0338, class 1, after U+0304, class 230) gets
another sort key in ICU4C than its NFD; icu4s works on NFD and gives both the NFD's key, as ICU4C does with
normalization on. 29 of 1,500 random strings were such texts; the comparison writes its random strings as FCD
(`Verification/collation_monkey_strings.py`), and then all 720,000 lines are the same.
The alphabetic index (found 2026-12-02 by the alphaindex monkey with a new seed): its collator has normalization off
too, so a name that is not FCD ("Ḡ़", U+1E20 U+093C) can land under another label in ICU4C than its NFD; icu4s works on
NFD. `Verification/alphaindex_monkey_names.py` writes such names as NFD, as the collation monkey does (4 of 400 committed
names changed); then all 831,216 lines are the same.

## Collation search (decision 169)

- The last match (`lastRange(of:in:)`, ICU4C's usearch_last) at the very end of the text ends after a contraction there;
  ICU4C ends it inside (cs "ch" in "... Ch": 10-12, ICU4C 10-11). 266 of 532,535 lines of the comparison; ICU4C's bug:
  Docs/ICU4C-bugs/collation/Last-search-match-cuts-a-contraction-at-the-end.md.
- A text that is not FCD (a + U+0301 + U+0328) in a locale with a contraction of its marks (pl "ą"): the engine works
  on NFD, ICU4C with normalization off (its default) on the text as it is, and ICU4C's result is then not defined by its
  documentation. Not in the cases of the comparison.

## MessageFormat (decision 139)

- A pattern with a named argument (`{e}`) formatted with positional arguments (`format(_ arguments:)`): icu4s writes the
  argument as `{e}`, as for any missing argument; ICU4C's `format(const Formattable*, int32_t, ...)` gives every named
  argument the first argument's value, with U_USING_DEFAULT_WARNING ("x{e}y" with 1 is "x1y"). Found 2026-11-25 by the
  message monkey's minimizer; not in the comparison's cases (they name named arguments).

`Scripts/verify-icu4c.sh messageformat` (103 cases in every locale; 106 since decision 157, the 3 new ones at a moment of summer time): 75 lines differ, 98 since decision 157, 84 since 2026-11-25 (a date skeleton takes the patterns of ICU4C's pattern generator's calendar: the az-IR and kk-AF lines and zh-TH's era are now the same; left: the 7 identifiers, zh-TH's "4:26", ckb-IR's month name, and 2 lines of `und`: its "j" is "H", ICU4C's "h a") (the 23 new lines are of the same kinds; the passes in the time zones Europe/Berlin and America/Los_Angeles have the same lines, no other). The count before was 67 in the 7 identifiers, 7 in the date code below, and 1 in `zh-TH` (from the date code too: its Buddhist calendar's patterns, icu4s "佛曆2566年11月14日" with the era, ICU4C "2566年11月14日"; and in the time of the new cases "4:26" against ICU4C's "04:26"; see the patterns of other calendars above). Earlier this paragraph said: 68 are in the 7 identifiers of decision 93 (the date and compact number data of those identifiers). 7 come from the existing date code, which the run did not change: the skeleton yMMMd in the Persian calendar (az-IR, kk-AF, kk-IR, ku-IR, uz-AF, uz-Arab-AF: icu4s's pattern has the era, "AP 1402 Aban 23"; ICU4C's "1402 Aban 23"), and the skeleton jmm in root (icu4s 24 hours "22:13", ICU4C "10:13 PM"). **Since decision 209 (2026-12-01), 156 lines more in each check (239 and 237):** the number arguments (`{0,number}`, `{0,number,currency}`) of the 12 locale families with `minimumGroupingDigits` 2 write a 4-digit number without its separator ("1234,5" in be; ICU4C's MessageFormat, which formats with DecimalFormat, "1 234,5"), as the library's style formatter now does; every one of the 156 is exactly that (checked by removing the one separator).

## Transliteration rules (found 2026-11-25 by the rule monkey, `Verification/translit_rule_monkey.py`)

`Scripts/verify-icu4c.sh translit` compares 3,000 random rule sets (Transliterator(rules:) and ICU4C's createFromRules) on 9 texts. Fixed on the way: `\pL` is an error as in ICU4C; a quantifier that collapses the pattern behind a context mark is an error as in ICU4C, not a trap; the guard against rules that never end counts UTF-16 code units. Left, about 12 of 3,000, **decided alone**, not copied: **Since overnight T6 (2026-12-01): 0 of 46,996** (the 56 were Thai: the break transliterator now has ICU4C's Thai dictionary).

- **A quantifier after a character above U+FFFF** (`😀+ > x;`): ICU4C quantifies the trailing surrogate, so the rule never matches; the library quantifies the character (`~/Projects/dra8an/Docs/ICU4C-bugs/transliteration/Quantifier-after-a-supplementary-character.md`).
- **Hex-Any after a surrogate pair written as two escapes** (`\uD83D\uDE00\u0061\u0062`; so `:: Any-Hex ; ... :: Hex-Any ;` on a text above U+FFFF): ICU4C skips the escape right after the pair ("😀\u0061b"; a lone surrogate when that escape starts another pair), because it moves its cursor by the length of the code point at the trailing surrogate, which its `char32At` reads as the whole pair. The library reads every escape ("😀ab"). An ICU4C bug, not copied (found with `MONKEY_SEED=9`; `~/Projects/dra8an/Docs/ICU4C-bugs/transliteration/Hex-Any-skips-the-escape-after-a-surrogate-pair.md`, Jira draft #24).
- **An ante context with a character above U+FFFF right before the key, a set, or an item that matched nothing** (`😀 { a > x;` on "😀a", `😀 [abc] { b > x;` on "😀ab"): ICU4C never matches it (its reverse match stands on the text's leading surrogate and compares the pattern's trailing one); the library matches ("😀x", "😀ax"); 17 of 123,000 random rule sets. An ICU4C bug, not copied (found with `MONKEY_SEED=13`; `~/Projects/dra8an/Docs/ICU4C-bugs/transliteration/Ante-context-ending-above-the-BMP-never-matches.md`, Jira draft #26).
- **A cursor before the replaced text at the start of the text** (`a → @ | ǅ;`, `(a) → @ | ǅ $1;`): ICU4C's results depend on which of its two replacer paths runs (with `$1` or without, they differ from each other) and on positions below 0 in its arithmetic; the library places the cursor at the start of the text in both. Rules that move the cursor before the text are not of any real use.
- **A cursor inside a rule's output, on the first replacement of each rule** (`[^y] > x|y;` on "abc": ICU4C "xyyxyxy" on a new transliterator's first call, "xyxyxy" on every later one; found 2026-11-28 with `MONKEY_SEED=74`): ICU4C's StringReplacer takes its complex path on its first call, which records the cursor before the straight text it has not inserted yet, so the text before the cursor is replaced once more when the key matches it; the library always does what ICU4C's later calls do, as UTS #35 says (`~/Projects/dra8an/Docs/ICU4C-bugs/transliteration/Cursor-inside-the-output-on-the-first-replacement.md`, ICU4C bug #31, with a patch and a test). `Verification/compare_translit_rules.py` counts a rule set with a cursor that differs only on its first text as this class.

## UnicodeSet (decisions 133, 162)

`Scripts/verify-icu4c.sh unicodeset` (5,012 patterns since decision 162: the list, every property and value, and the 496 patterns of ICU4C's usettest.cpp): 29 lines differ, by design. 28 have character names (`\N{LATIN CAPITAL LETTER A}`, `[ \N{20: :SPACE} ]`, ...): ICU4C reads them, icu4s refuses them because character names are not built (question 4); the ill-formed ones are errors in both. 1 has lone surrogates in strings (`[a\U00020001\U00020400{ab}{b\uD840}{\uDC00a}]`): ICU4C's strings are UTF-16 and hold them, a Swift `String` cannot, so icu4s refuses the pattern (a lone surrogate as a code point of the set, `[\uD840]`, is the same in both).

## Transliteration (decision 142)

`Scripts/verify-icu4c.sh translit` (every transliterator of ICU4C, both directions, on 30 texts): 56 of 46,996 lines differ (266 before FCD and FCC, decision 171, and the character names, decision 177): only the Thai text below. 56 are the Thai text: Thai-Latin puts a space between Thai words with ICU4C's dictionary of word breaks (Any-BreakInternal); icu4s's word breaks have no dictionaries (decision 125), so its Thai words are not separated ("p̣hās̄ʹāthịy" for ICU4C's "p̣hās̄ʹā thịy"). **Since overnight T6 (2026-12-01): 0 of 46,996** (the 56 were Thai: the break transliterator now has ICU4C's Thai dictionary).

The likely scripts in the data have the languages of the Latin script only when CLDR has their locale or an identifier names them; ICU4C knows all of CLDR's likely subtags. A spec of another such language ("xx-Latin") then has no script in icu4s, and the Latin script in ICU4C.

## The simple formatter in the core (found 2026-11-29 by the code review)

- **A doubled apostrophe inside quoted text** (`'{''}'`): ICU4C's SimpleFormatter reads `''` as one apostrophe inside
  a quote too ("{'}"); `icuSimpleFormat` ends the quote there ("{}"). Not changed: no pattern of CLDR 49 with a place
  has a doubled apostrophe, and no public API gives the function a pattern of the app's own (its 32 callers format the
  data's patterns), so no output can differ; the change was +208 bytes in every app (`app-size-review-simpleformat-*.txt`).

## Character names (decision 177; found 2026-11-29 by the code review)

- **A label "<category-HHHH>" of a code point that has a name** (`CharacterNames.scalar(named:)`, `\N{<...>}` in a
  pattern made at run time, Name-Any): ICU4C's u_charFromName takes it when the category is the code point's general
  category ("<uppercase letter-0041>" is "A"); the library refuses every label of a named code point, as the names data
  has the categories of the code points with no name only (a general category for all would be about 40 KB more names
  data, or the general category's data in every app with names). ICU4C writes labels only for code points with no name,
  and those are read as in ICU4C ("<unassigned-0378>", "<control-0009>"), so a name written by `extendedName(of:)` is
  always read back. Before the review, a wrong label of a named code point was taken ("<unassigned-0041>" was "A").

## Locale identifiers: BCP 47 only (decision 214, 2026-12-06)

ICU4C reads an identifier in BCP 47 or in ICU's form ("de_AT", "th_TH@calendar=buddhist", "en__POSIX", "root"). icu4s
reads BCP 47 only, as ICU4X: an identifier in ICU's form is one subtag that no data has, so a formatter gets the data
of the root (the data tool notes such an identifier in an app's code or configuration). The tests and comparisons that
take ICU4C's identifiers convert them first (`LocaleForm.bcp47` in DataKit, as ICU4C's uloc_toLanguageTag). Not
applicable by design: what only ICU's form can say, in BCP 47 nothing or something else: a keyword whose key is not one of
2 characters or whose value is not one of BCP 47 ("de@foo=bar", "en@=b", "fr_TH@rg=SA"), an empty region ("en__US"),
a POSIX charset ("en_US.UTF-8"), a variant of the wrong length ("en_US_Q"): 715 of the 3,160 identifiers in ICU's form
of `Tests/Golden/locale-names-icu4c.txt`, and in the full comparison of display names 145,451 names of 75 such identifiers (`x_private`, `i_klingon`, `en@a=b;c`, ...; 2026-12-06, overnight T19); and in ICU4C's display-name test TestUntranslatedKeywords. Where BCP 47 can
say it, ICU4C gives the same for both forms (checked with ICU4C 80: "de-u-cu-xyz" is "German (Currency: xyz)", the
value in small letters as BCP 47 writes it, where "de@currency=XYZ" keeps its capitals). One difference within BCP 47:
ICU4C leaves out a keyword's value "yes" ("de-u-co-yes" gives "de-u-co"), its legacy word for true; `Locale` leaves out
only "true", as UTS #35 and ICU4X (loctest.cpp TestToLanguageTagOmitTrue). And RFC 5646's extended language subtags and grandfathered tags ("zh-min-nan",
"zh-yue", "en-GB-oed"), which ICU4C reads and canonicalizes ("nan", "yue", "en-GB-oxendict"), are not UTS #35 locale
identifiers: `Locale` rejects them, as ICU4X (loctest.cpp TestBug20900, 4 of its 8 cases).

## Number parsing (overnight T21, decision 228)

`Scripts/verify-icu4c.sh numberparse`: 448,101 texts (what DecimalFormatter, PercentFormatter and CurrencyFormatter
write in every locale, seeded changes of them, fixed texts), parsed by `DecimalParser`, `PercentParser`,
`CurrencyParser` and by ICU4C's DecimalFormat with `setLenient(false)` (`parse`, `parseCurrency`). 442,169 the same
(success, parse position or error index, value, currency). The 5,932 others, each explained:

| Texts | Why |
|---:|---|
| 3,168 | ICU4C bug: the currency names that its parser reads fall back by truncation, not CLDR's parents, so it does not read what its own formatter writes (en-GG cannot read "US$5"; nn, zh-HK, az-Cyrl, en-001's and en-150's children). Not copied. `Docs/ICU4C-bugs/numbers/Currency-names-fall-back-by-truncation.md` |
| 1,990 | ICU4C bug: a one-character currency that ends the text after the currency spacing ("5 €") is not read: a `\|\|` short-circuits the match. Not copied. `Docs/ICU4C-bugs/numbers/Currency-after-spacing-at-the-end-not-read.md` |
| 382 | ku-AM, ku-AZ, ku-GE, ku-TM: their number symbols differ already in formatting (Number formatting, above). |
| 264 | ky-TR: its number symbols (decisions 93, 202). |
| 122 | ICU4C's DecimalFormat (the oracle) disagrees with its own NumberFormatter, which icu4s's formatter and parser follow: en-150's currency pattern ("1,234.50 €" against "€1,234.50"), and kea-CV and pt-CV, where `setCurrency(EUR)` keeps the Cape Verde escudo's "$" separator ("1 234$50 €"). |
| 6 | Ties: a symbol of 2 currencies ("₹" is INR's, and equivalent to PKR's "Rs" in ur); ICU4C's `qsort` is not stable, icu4s takes the first currency in code order. |

Not read by design (decision 228): NaN and the infinities, which ICU4C reads and `DecimalNumber` does not have (the
parsers give nil; the comparison compares the internal result, which reads them as ICU4C).

## Date parsing (overnight T22, decision 229)

`Scripts/verify-icu4c.sh dateparse`: 385,056 texts (what DatePatternFormatter writes of 6 instants with 8 style pairs and
4 patterns, in every locale in the Gregorian calendar and in 20 locales in the 17 other calendars, and 3 seeded changes
of each), parsed by `DatePatternParser` and by ICU4C's SimpleDateFormat with `setLenient(false)` and the 4 leniencies
off (`setLenient` turns off only 2: the oracle also turns off partial literals and multiple name widths), in UTC, with
the window of 2-digit years from 1950-01-01 (none in the Japanese calendar, as ICU4C). 382,902 the same (success, parse
position or error index, milliseconds). The 2,154 others:

| Texts | Why |
|---:|---|
| 1,220 | ky-TR, ku-AM, ku-AZ, ku-GE, ku-TM, sr-RO, sr-TR: their names and patterns differ already in formatting (decisions 93, 202; Number formatting). |
| 821 | ICU4C bug: a Chinese or Dangi date with the related year and the cyclic year name ("2023(gui-mao)") is read in the first 60-year cycle: ICU4C cannot read back what it writes. Not copied. `Docs/ICU4C-bugs/calendars/Chinese-related-year-and-cyclic-name-parse-to-the-first-cycle.md` |
| 113 | ICU4C bug: a Hebrew numeric month after the year calls `get()` during the parse, and a weekday after it then decides the date ("AM5784年4月24日金曜日" is read as 2023-09-15). Not copied. `Docs/ICU4C-bugs/calendars/Hebrew-numeric-month-parse-calls-get-and-the-weekday-wins.md` |

Not read by design (decision 229): patterns with zone names (z, zzzz, v, V and the long GMT of the locale: offsets only),
week fields (Y, w, W, F, g), and numbers by rules or by code (hebr, hanidays, roman, jpanyear); the parser gives nil
for them, and the comparison leaves them out.

## Spelled-out numbers (overnight T23, decision 230)

`Scripts/verify-icu4c.sh spellout`: every public rule set of the spell-out and ordinal rules (URBNF_SPELLOUT,
URBNF_ORDINAL) of the 1000 locales of `work/verify/locales.txt` on the 335 numbers of `Verification/spellout-numbers.txt`
(0–200, round and large numbers, negatives, fractions, the ends of Int64, 100 seeded random numbers), against
RuleBasedNumberFormat with root as ICU4C's default locale: 3,089,834 lines the same, none different. The lines left out
as known (`Verification/spellout_known.py`):

| Lines | Why |
|---:|---|
| about 400 | The smallest Int64, -9223372036854775808: ICU4C's RuleBasedNumberFormat cannot negate it and writes it with the locale's decimal format (groups of 2 in hi, bn, ...). icu4s's `RuleNumbers` writes it with "#,##0" in the locale's digits; `SpelledOutNumberFormatter.format(_: DecimalNumber)` (SpelledOutDecimalNumbers) writes numbers beyond Int64 with the locale's decimal format, as ICU4C. |
| about 65,000 | Locales whose rules ICU4C's rbnf tree finds otherwise than CLDR's inheritance: sr-ME, sr-RO, sr-TR (icu4s: sr-Latn by the likely subtags, as ICU4C's main data; ICU4C's rbnf: sr), mo and tl (icu4s: the aliases ro and fil; ICU4C: root), ky-TR (icu4s: root; ICU4C: ky), no-NO-NY (icu4s: nn; ICU4C: no), zh-HK and zh-Hant-HK (an alias to yue in ICU4C's own rbnf data, not in CLDR). |

Also: a locale without rules of its own falls back to root (CLDR); ICU4C falls back to the process's default locale
(`ures_open`), English on most machines, unless the default is set (the oracle sets root). Polish numbers whose fraction's
numerator rounds to 0 (1.000000000001) hang ICU4C (an endless loop, `Docs/ICU4C-bugs/numbers/
Spellout-numerator-of-zero-loops-forever.md`); icu4s writes no leading zeros for a numerator of 0 ("jeden przecinek
zero"). Not built (decision 220): parsing of spelled-out numbers, lenient parsing (`%%lenient-parse` is dropped from the
data), durations (`%duration`, decision 208).

## 3. Not yet done

| What | Why |
|---|---|
| The 5 numbering systems that the library writes by hand (`roman`, `romanlow`, `hebr`, `jpanyear`, `hanidays`) in a number style (`-u-nu-hebr` with `formatter(style:)`): numbers that dates do not have | ICU4C's NumberFormat writes them with its rules; the library's functions cover what dates need: `hebr` 1 to 999,999 without the words for exact thousands ("אלף", "אלפיים", "ד׳ אלפים"; with the reordered 298, 304, 344, 698, 744 since 2026-12-02), `hanidays` 1 to 30, whole numbers only. The other 14 systems written by rules are done with the rules of CLDR (decisions 90, 91), the same as ICU4C. CLDR 49's test data of these rules (`RuleNumbersTests.cldrTestData`): all as CLDR but the 23 cases of numbers that dates do not have. These 5 have no rules in the data, so that an app with Hawaiian dates (its months are `roman`) does not need the engine. |

## 4. Not compared

| What | Why |
|---|---|
| The calendar `generic` | ICU4C has no such calendar |
| Stand-alone am/pm and the other day periods as names | ICU4C has no function that gives them. The pattern letters B and b are compared at every hour in every identifier (since 2026-11-25, `Scripts/verify-icu4c.sh dates`). |

**The keywords `-u-lb-` and `-u-lw-` of a locale identifier are not read by line breaking** (decision 206): ICU4C's `BreakIterator::createLineInstance` takes the style from them (`ja-u-lb-strict`, `ko-u-lw-phrase`); `LineSegmenter(locale:)` gives the locale's default style, and a style is asked for with `LineSegmenter(strictness:phrases:locale:)`, as ICU4X does (its options take no keywords). Reading them would put the styles (75 KB, 183 KB more for ja and ko phrases) into every line-breaking app that takes identifiers at run time. With the style given as a parameter the breaks are ICU4C's.

**A style follows the locale's rule for numbers with 4 digits** (decision 209, 2026-12-01): 12 locales of CLDR 49 and their children (be, bg, es, et, hu, hy, it, lv, pl, pt-PT, sl, sq) set `minimumGroupingDigits` to 2: a number with 4 digits has no separator of the thousands ("1234", "12.345"). ICU4C's `NumberFormatter`, ICU4X and the library's `DecimalFormatter` and skeleton formatter follow it; ICU4C's `NumberFormat::createInstance` (DecimalFormat) does not, for compatibility, and writes "1.234". The library's style formatter (`NumberOptionsFormatter(style:locale:)`, the currency styles too) follows the locale, so that both decimal formatters of the library agree; a pattern the caller gives (`NumberOptionsFormatter(pattern:locale:)`) keeps DecimalFormat's rule. In `Scripts/verify-icu4c.sh numbers` (patterns and styles): 4,020 lines, counted as known by `Verification/known_number_differences.py`; 75 lines of es in `Tests/Golden/patterns-icu4c.txt`. ICU4C's own tests that pin "1.150" (TestJB3832, TestExplicitParents, TestCurrency, Test4070798) are ported with the locale's rule and a note.

**Person names, 1 case of CLDR's tests (overnight T9, 2026-12-01)**: `my`, the short informal given-first name of a test name whose surname core is "ဝူစ်တာ ဘရူ": CLDR's file expects the initials "ဘ. ရူ.", icu4s writes "ဘ." — the word breaks of "ဘရူ" are the same in icu4s and ICU4C 80 (one word, by the Burmese dictionary); CLDR's expectation comes from another segmentation. 37,295 of 37,296 cases as CLDR. (ICU4C has no person names; ICU4J lists 3 files of its own as known issues: bal_Latn, kk_Arab, shn, which pass here.)

**Durations (overnight T10, 2026-12-01)**: `Scripts/verify-icu4c.sh units`, durations: 142,964 of 144,000 lines as ICU4C; the 1,036 others are in the 8 locales whose measures already differ (ky-TR, sr-RO, sr-TR: decision 93's records; ku-AM, ku-AZ, ku-GE, ku-TM; sr-Cyrl-ME: no unit data in ICU4C), the same cause as in "several measures in one text".
