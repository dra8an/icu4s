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

## 2. Eras that the calendar code of ICU4C adds

They are not in the data of CLDR for these calendars.

| Calendar | ICU4C | The table |
|---|---|---|
| Chinese, Dangi | one era, with the Gregorian name of era 0 | no eras |
| `ethiopic-amete-alem` | one era | 2 eras, because root says "the same as `ethiopic`" |

The 2 Gregorian eras of the Japanese calendar are not in this list any more: CLDR says that the Japanese calendar inherits them, and the table now has that rule.

## 3. Not yet done

| Locales | What |
|---|---|
| Arabic, Persian, Hebrew and 90 more locales | a year below 1 (15 March 44 BC in the Indian, Persian and Islamic calendars): ICU4C writes the minus sign of the locale, which is in the number symbols (number formatting). 4 dates for each locale and calendar. |
| `he`, `yi` | a Hebrew year outside 5001 to 5999 in Hebrew letters (the letters for thousands). 16 dates. |
| all | the calendars `islamic` and `islamic-rgsa`: ICU4C finds the start of a month from the age of the moon. The astronomical calendar of the calendar modules gives a day that is 1 or 2 days off, so these 2 calendars have no formatter yet. |
| all | the calendars `chinese` and `dangi`: they need the cyclic names of years and the patterns for leap months in the data. |
| `gl`, `gl-ES` | the full date of the generic calendar has the letter Y (the year of the week), which needs the week rules (step B7). Its place is empty: 23 dates for each of the Buddhist, ROC and Japanese calendars. |

## 4. Not compared

| What | Why |
|---|---|
| The calendar `generic` | ICU4C has no such calendar |
| Stand-alone am/pm and the other day periods as names | ICU4C has no function that gives them. The pattern letter B is compared through the time formats of `zh-Hant`. |
| Full and long time styles | they need time zones (step B6) |
