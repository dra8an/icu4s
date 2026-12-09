# The run of 2026-12-07 17:03: what was measured

The tasks T25–T28 of `OVERNIGHT.md`. Sizes are the content of clean release builds (`Scripts/app-size.py`, the sum of
the sections of the stripped app); speed in ns per item (`Tests/Benchmark/run.sh`), ▲ faster / ▼ slower than ICU4C 80.

## T25: the spell-out data cut by style (decision 232)

`Verification/benchmarks/app-size-t25.txt`. The same code; the data tool ships only the rule sets that the styles of
the code reach ("*": all of them, as before).

| App | Content, all sets | Content, cut | Data, all sets | Data, cut |
|---|---:|---:|---:|---:|
| German, cardinal | 211,019 | 204,891 | 15,268 | 9,135 |
| Russian, cardinal | 273,307 | 209,739 | 77,564 | 13,998 |
| Spanish, feminine ordinal | – | 205,499 | – | 9,757 |

Checked: `SpelloutCutTests` (every style, gender and case that CLDR's set names have, in the 99 locales with rules
and 6 children: 37 Doubles and 10 Ints as with all the rules; a cut without the references fails it), 6 new cuts in
`Tests/Golden/cuts.json` (Python and Swift byte-identical), `verify-icu4c.sh spellout`: 3,145,340 lines the same.

## T26: the spell-out's syntax out of RuleNumbers (decision 233)

`Verification/benchmarks/app-size-t26.txt`, `speed-t26.txt`.

| App | Before T23 | After T23 | After T26 |
|---|---:|---:|---:|
| numbering systems (zh-u-nu-hant) | 372,796 | 403,928 | 393,167 |
| German spell-out | – | 204,891 (T25) | 205,598 |

The engine's code (its object file): 46,832 bytes before T23, 75,012 after, 64,464 after T26. Tried and not kept: the
same move without `@inline(never)` on `assemble` (−2,377 / +9,091: the plain path copied into both `apply`), the
reader's errors as an enum (+751 / +2,375).

| Row | T23 | T26, run 1 | T26, run 2 |
|---|---|---|---|
| number.spellout.en | 554.9 (▼ 1.25×) | 587.9 (▼ 1.39×) | 563.4 (▼ 1.29×) |
| number.spellout.de | 908.7 (▼ 1.27×) | 982.0 (▼ 1.35×) | 937.7 (▼ 1.28×) |
| number.spellout.ru | 1,194.4 (▼ 1.24×) | 1,264.2 (▼ 1.28×) | 1,260.9 (▼ 1.30×) |
| number.spellout.ja | 504.1 (▼ 1.34×) | 496.3 (▼ 1.30×) | 503.2 (▼ 1.34×) |
| number.rule.zh-hant | 1,146.0 (▼ 1.54×) | 1,229.9 (▼ 1.61×) | 1,216.4 (▼ 1.60×) |
| number.rule.en-armn | 545.4 (▼ 1.50×) | 561.9 (▼ 1.50×) | 565.5 (▼ 1.55×) |
| number.rule.ja-jpan | 1,045.6 (▼ 1.54×) | 1,097.5 (▼ 1.59×) | 1,078.3 (▼ 1.60×) |

Checked: `verify-icu4c.sh numbers spellout` as committed.

## T27: calendar arithmetic against ICU4C's add (decision 234)

`verify-icu4c.sh calendararithmetic` (new): 40,000 cases, 16 calendars, 1950–2050.

| | Cases |
|---|---:|
| the same as ICU4C | 39,850 |
| the day constrained once (adds) | 11 |
| a month counted at a month's end (until) | 19 |
| leap months (Chinese, Korean, Hebrew) | 120 |
| new | 0 |

6 other seeds (240,000 cases): none new. incaltst.cpp TestJapanese3860 ported (its strict part).

## T28: the ICU4X oracle (decision 235)

`verify-icu4c.sh icu4x` (new, 18 s with the oracle built).

| Comparison | Compared | The same | Other |
|---|---:|---:|---|
| date arithmetic (decision 102) | 40,000 | 40,000 | – |
| Chinese and Korean days, 1645–2100 | 333,100 | 269,766 | 63,334 before 1921, known |
| DecimalNumber (decision 109), random | 50,000 | 50,000 | after 2 fixes (6 of 2,000 different before the first, 13 of 50,000 before the second) |
| field sets' patterns, every locale, Gregorian | 87,912 | 47,899 same pattern + 31,916 same skeleton | 8,097 data (widths, hour cycles, era width) |

The Chinese and Korean extrema: icu4s traps on single days far out (decision 107), at both ends of ECMAScript's range
and as near as 10,000,000 days inside; none in the years −5000 to 10000 (782,664 days, one in 7).

## After the review (2026-12-09)

The user's answers: T26 kept (A); both next steps of T28 done in the day.

- The far days of the Chinese and Korean calendars (decision 107, amended): a release build trapped too, on a day
  between one year's end and the next New Year (`fromRataDie`'s force unwrap; 93 of 400 days near the year 248,000).
  Such a day now gets the previous year's last day. 8,004 far days of both calendars at both ends: none traps.
- The 13 field sets with a zone against ICU4X (decision 235, added), every locale, Gregorian:

| Zoned texts | Count |
|---|---:|
| the same | 9,790 |
| only the zone's text: the names of the data | 1,185 |
| only the zone's text: the form of an offset (hour format, marks) | 510 |
| only the zone's text: ICU4X's fallback "Berlin (+0)" where ICU4C writes "GMT+01:00" | 455 |
| the date's or time's pattern (as without a zone) | 937 |
| other data (no month names in ICU4X's ce) | 110 |

  The patterns of the zone alone: all 9,990 the same.
