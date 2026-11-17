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

## 2. Eras that the calendar code of ICU4C adds

They are not in the data of CLDR for these calendars. They belong to the calendar code, which comes with the other calendars.

| Calendar | ICU4C | The table |
|---|---|---|
| Japanese | the eras 0 and 1 are the 2 Gregorian eras | only the eras 232 to 236 (Meiji to Reiwa) |
| Chinese, Dangi | one era, with the Gregorian name of era 0 | no eras |
| `ethiopic-amete-alem` | one era | 2 eras, because root says "the same as `ethiopic`" |

## 3. Not compared

| What | Why |
|---|---|
| The calendar `generic` | ICU4C has no such calendar |
| Stand-alone am/pm and the other day periods as names | ICU4C has no function that gives them. The pattern letter B is compared through the time formats of `zh-Hant`. |
| Full and long time styles | they need time zones (step B6) |
| Calendars other than Gregorian in date formatting | step B5 |
