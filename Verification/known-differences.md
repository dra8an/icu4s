# Known differences from ICU4C

The comparison of every locale (`Scripts/verify-icu4c.sh`, results in `results.txt`) finds these differences. Each has a cause that is understood. The user said on 2026-11-16 that the first group is not important and easy to change later.

## 1. ICU does not follow the lookup rule of CLDR item by item

The tables follow CLDR: a value is looked up in the locale and its parents, and then through the "same as" rules of root, starting again from the first locale. ICU differs in 2 ways.

**A list in a resource file of ICU is always whole.** One value of a child locale brings along values that were resolved for another locale.

| Locales | What | Count |
|---|---|---|
| `es-PY`, `es-VE` | stand-alone short months: ICU `ene`, the table `ene.` | 110 names |
| `ckb-IR` | Persian months: ICU has names that CLDR marks as not confirmed | 36 names |
| `fr-ML` | the pattern that joins a short date and a time: ICU `{1} {0}`, the table `{1}, {0}` | 32 of the formatted dates |

**The reader of ICU4C applies "same as another set" after it collected what the calendar has in the locale.**

| Locales | What | Count |
|---|---|---|
| `cs`, `cs-CZ` | short months of the Dangi calendar: ICU the long Dangi name, the table `M01` | 48 names |
| `id`, `id-ID` | Sunday, stand-alone, in the Islamic calendars: ICU `Ahad`, the table `Minggu` | 10 names |

**In other calendars than the Gregorian one, ICU takes the patterns of a parent locale.** The patterns of a calendar are one list in ICU (4 time patterns, 4 date patterns, the patterns that join them). When a parent locale has that list for a calendar, ICU uses all of it, also where the child locale has other patterns. CLDR says: the time patterns of the Buddhist calendar are the time patterns of the Gregorian calendar of the same locale.

| Locales | What | Count |
|---|---|---|
| 345 locales, for example `af-NA`, `en-GB` | time and date-time styles in the calendars other than Gregorian: ICU `00:00:00` from the parent, the table the 12-hour pattern of the locale itself | not compared: the script compares only the date styles of these calendars |
| `es-HN`, `nl-BE`, `sv-AX`, `ms-ID`, `ms-BN`, `zh-Hans-HK`, `zh-Hans-MO`, `zh-Hans-SG` | a date style of a calendar other than Gregorian: ICU the pattern of the parent locale | 30 to 64 dates for each calendar |
| `ckb-IR` | the Persian calendar: the month names of the first group | 72 dates |

The same cause shows in the best pattern for a skeleton with a time, in a calendar other than Gregorian (about 680 of 79,816 patterns for each calendar, in about 250 locales; the skeletons with only a date are all the same):

- the time patterns that the generator starts from are those of the parent list (`af-NA`: ICU has `HH:mm` from `af`, the table `h:mm a` of `af-NA` itself, so `hhmm` gives `hh:mm a` in ICU and `h:mm a` here);
- the pattern that joins a date and a time: ICU's root has no "same as" rule for the "at time" patterns of a calendar, so its generator takes the Gregorian ones. The table follows CLDR, where the patterns of these calendars are those of the generic calendar (`ca`, Hebrew calendar, `yMdjm`: ICU `d/M/y G H:mm`, the table `d/M/y G, H:mm`).

In the Gregorian calendar one pattern of 79,816 differs: `fr-ML`, `yMdjm` (the "whole list" of `fr-ML` above).

**ICU ships no zone names for `sr-Cyrl-ME`** (in the comparison of all zones, ICU4C shows the names of Serbian in Latin script for it: `Darvin`, not `Дарвин`). Its folder of zone names has no file for this locale (the other folders have one), so ICU4C gives the names of root: `Berlin`, `GMT+1`. The table gives the Serbian names: `Берлин`. 168 of the compared lines.

**The full and long time of `iw` and `iw-IL`** (ICU's alias locales for Hebrew): ICU4C `01:00:00 GMT+1`, the table `1:00:00 GMT+1`. When the data of a locale comes from a locale of another language or region (ICU4C's "valid locale" `he` for `iw`), ICU4C's `SimpleDateFormat` makes the time pattern of a style with the pattern generator, without the standard patterns of the locale (`createInstanceNoStdPat`). For "jmmsszzzz" and "jmmssz" that generator then takes root's skeleton pattern `Hmsv` ("HH:mm:ss v"), which `he` does not change. 420 of the 460,800 lines of the full and long time styles (12 zones, 4 points in time, 960 identifiers). The same rule applies to an identifier that falls back to a locale of another region or language at run time (`en-RO`, `en-XZ`): the library does that since decision 81. For the alias records, the list of locales must tell an alias record (`iw`) from a locale whose parent is another language (`nb` with the parent `no`): decision 64.

**The week rule of a locale outside the data** (`dv`, `und-Thaa`, `und-Hira`): ICU4C finds the region of a locale through its likely subtags at run time (`dv` → `dv-Thaa-MV`: the week starts on Friday; `und-Hira` → `ja-Hira-JP`: Sunday). The library has the week rule of each locale of its data, so such a locale falls back to root (Monday). Found by `TestFirstDayOfWeek` of `caltest.cpp`. The same need as the hour cycle of a region that is not a locale of the data (item 4 of "Open" in `PROGRESS.md`): likely subtags in the data.

**The day period letter B in ICU's alias locales** (`in`, `iw`, `mo`, `sh`, `tl`, `ars` and their regions): ICU4C finds the day period rules of a locale by its own identifier and its parents, with no alias (`DayPeriodRules::getInstance`), so for `in` it has none and writes "AM"; the library takes the rules of the language whose data the locale has (`id`: "pagi"). Found by the date interval comparison: 264 of its 549,120 lines (skeletons `Bhm`, `hB`). The same in single dates with B. As decision 64: to do it as ICU4C, the list of locales must mark the alias records.

**Date intervals** (`ICUDateIntervalFormat`): besides the line above, the differences of the Gregorian comparison (430 of 549,120) are those of the pattern generator and the names above: `fr-ML` 128 (the pattern that joins a short date and a time), `es-PY`/`es-VE` 16 (short months), `sr-Cyrl-ME` 22 (zone names). In the other calendars, every difference is in a skeleton with a time (about 3,400 of 211,200 lines in the Japanese and Hebrew calendars, 11,500 in the Chinese one, where the times of more locales differ): the pattern generator's time patterns and joining patterns of these calendars, as described above. The skeletons with only a date are all the same.

**An identifier outside the data whose language data ICU4C does not use** (`az-IR`, `kk-AF`, `ku-IR`, `zh-GB`, `es-JP`): ICU4C maximizes the identifier with likely subtags at run time (`az-IR` is `az-Arab-IR`), finds no data for that script, and falls back to root, or to another parent; the library takes the data of the language (`az`). The region of such an identifier is the same in both (decision 80): the calendar, the week and the hour cycle are those of the region. In `Scripts/verify-icu4c.sh dates` (each language with 9 regions, 2,202 identifiers): 864 of 475,632 week lines (only the names of the days, from root in ICU4C) and 305 of 193,776 best patterns.

**An unknown language** (`xz`, `xz-RO`, `wuu`): ICU4C falls back to the default locale of the process (en-US for the oracle), the library to root. The result of ICU4C depends on the machine; the library does not copy it.

**Root with a keyword** (`und-u-hc-h11`): ICU4C reads the identifier as an empty language, and its pattern generator then finds the hour formats of a region through likely subtags (`en-US`: "h"), so "C" gives "K a"; plain root has the hour formats of the world ("H"), and so has the library for both. 12 of the 337,568 best patterns with `hc`; with `rg`, 20 styles and 21 best patterns for each value, and for `rg=zzzzzz` (a value that ICU4C does not accept) the week fields too, 216 lines (ICU4C infers en-US: Sunday). The same need as above: likely subtags at run time.

**11 texts of relative dates** (the kind `dates/relative`) in `ckb`, `fr-CA`, `ur-IN`: CLDR's file marks an approved item as inherited (↑↑↑) where the value that it inherits is unconfirmed (`ckb` "this year" in the short width; `fr` "ce trim." for `fr-CA`). CLDR's production data, and so ICU4C, keeps that value; the data build leaves unconfirmed values out, so the library takes the next one ("this year" of root). 11 of 195,624 values.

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

Number patterns and the styles of a locale (`DecimalFormat` of ICU4C): 71 patterns and styles × 88 numbers × 960 identifiers (5,998,080 texts). The same 3 cases: 4,112 texts with an exponent in digits outside of the first plane; 1,920 with the largest double to an increment (the patterns `#,##0.25`, where ICU4C loses digits, and `#,##0.015`, where ICU4C gives an error and no text; the library writes every digit); 88 with the name of a currency in `sr-Cyrl-ME`.

## Units: the data

The kind `units` of the pack, compared value by value with ICU4C's unit data files (`icu4c/source/data/unit`): 1,373,271 values the same for the 960 identifiers. 24 values are in ICU4C's data and not in the pack: the short pattern for a minute in Serbian in Latin script (`sr-Latn` and its 11 children), for the plural forms "one" and "few". Their text is the text of the pattern for "other", which the library takes when a form has none, so no number is written differently.

## Units: the texts

Every unit of CLDR (238) in 3 widths with 14 numbers, and the names of the units, for the 960 identifiers: 10,281,600 texts. The same but 3,995 in `sr-Cyrl-ME`: ICU4C ships no unit data for it and writes the texts of Serbian in Latin script (as for its currency names and zone names).

Compound units that CLDR does not have as one unit ("square-kilometer-per-hour"), old names of units and texts that are no units: 40 identifiers in 3 widths with 14 numbers for the 960 identifiers, 1,612,800 texts. The same but 980 in `sr-Cyrl-ME` (as above). Not compared: the name of a compound unit (ICU4C gives an empty name, the library gives none).

Mixed units and the unit of a region for a usage: 38 number skeletons with 13 numbers for the 960 identifiers, 474,240 texts. The same but 143 in `sr-Cyrl-ME` (as above).

## Display names: the data

The kinds `names/languages`, `names/scripts`, `names/regions` and `names/locales`, compared value by value with ICU4C's data files (`lang/*.txt`, `region/*.txt`, the context transforms of `locales/*.txt`): 897,566 values the same for the 960 identifiers. 2 values are in ICU4C's data and not in the pack: the short name of Hong Kong in `oc-ES` and of the United States in `sw-KE`. Both are the same as the plain name of the region there, so a text is the same with or without them.

## Display names: the texts

`Scripts/verify-icu4c.sh` compares 2,726 items (the name of each of the 960 locales and of 200 identifiers with special parts or unusual forms, of each language, script, region, variant, key and key value that English has a name for, and codes with no name) with 8 settings, and 2,428 items of the older functions (`uloc_getDisplayName` and its parts), in the 960 locales: 23,258,880 names. 36 differ, all in `sr-Cyrl-ME`: the name of a currency in the name of a locale ("en-u-cu-usd") is Latin in ICU4C and Cyrillic here, the difference of the currency data that section "Number formatting" describes.

A code of 3 letters in an identifier ("eng-USA") becomes the code of 2 letters by CLDR's aliases; ICU4C has 2 older lists in its code. 2 languages and 52 regions differ (decision 51); `Verification/three_letter_codes.py` prints them. These codes are not in the comparison above.

One thing is the same as ICU4C 80 and not as CLDR describes it: with dialect names, a locale with a script and a region gets a dialect name only for all 3 parts (decision 50).

## Converters

- **`ucnv_getNextUChar` on bad input of converters with states.** ICU4C converts one character at a time with an output buffer of one code unit, which stops a converter in the middle of its work: after it backed out of a bad escape sequence, or between the units of a callback's output. The library converts the shortest piece of input that gives a code point and keeps the rest of the output, as ICU4C's overflow buffer does; it gives the same code points, but where a converter read back over bytes, it can report a different place in the input. In the comparison (`Scripts/verify-icu4c.sh converters`): 793 of 357,552 sequences, in ISO-2022, UTF-7 and IMAP, CESU-8, LMBCS, compound text, BOCU-1, SCSU and gsm-03.38 (its illegal byte, which has no input). Conversion with `convert`, `decode` and `encode` has no such difference. The getNextUChar tests of ICU4C's `nucnvtst.c` all pass.

## 3. Not yet done

| What | Why |
|---|---|
| The 5 numbering systems that the library writes by hand (`roman`, `romanlow`, `hebr`, `jpanyear`, `hanidays`) in a number style (`-u-nu-hebr` with `formatter(style:)`): numbers that dates do not have | ICU4C's NumberFormat writes them with its rules; the library's functions cover what dates need: `hebr` 1 to 999,999 without the word for exact thousands from 4,000 ("ד׳ אלפים"), `hanidays` 1 to 30, whole numbers only. The other 14 systems written by rules are done with the rules of CLDR (decisions 90, 91), the same as ICU4C. These 5 have no rules in the data, so that an app with Hawaiian dates (its months are `roman`) does not need the engine. |

## 4. Not compared

| What | Why |
|---|---|
| The calendar `generic` | ICU4C has no such calendar |
| Stand-alone am/pm and the other day periods as names | ICU4C has no function that gives them. The pattern letter B is compared through the time formats of `zh-Hant`. |
| The generic names of a zone (the letters v and VVVV) | not yet done (step B6c) |
