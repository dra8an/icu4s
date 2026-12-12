# The Hebrew calendar on benjoffe/fast-world-calendars (overnight T33, 2026-12-11)

The user, 2026-12-11: "there is a faster implementation for hebrew calendar ... evaluate if this algirithm works for our
Swift implementation. If so, just go, implement, test and benchmark our old implementation vs this new vs ICU". The
license is MIT (usable; the user asked first). Where: "In icu4s directly" (decision 241, an exception to decision 104).

## 1. The algorithm, and whether it fits Swift

`benjoffe/fast-world-calendars` at `2b64c3b3` (2026-12-11), `hebrew/algorithms/benjoffe.hpp` (MIT, Copyright (c) 2026
Ben Joffe; the reasoning at https://www.benjoffe.com/fast-hebrew-date). The other files of `hebrew/algorithms/` are the
implementations it is compared with (ICU's, hdate's, libhdate's, Reingold and Dershowitz's, Shapir's), some under the GPL:
none of them was taken.

- **What it does.** The start of a Hebrew year from the months since a shifted epoch (235 months in 19 years), the parts
  (chalakim) of the molad in fixed point, the weekday by a multiply-and-shift `% 7`, and the 4 postponements (dehiyot) as
  branch-free selects. A day becomes a year by a fixed-point estimate that is never too large and at most one year too
  small (two year starts, computed side by side, decide it), and the month and day come from the day of the year and the
  year's length by one multiply. Back, the same year starts and one multiply for the month. No loop, no table, no cache.
- **Integer widths.** 32-bit unsigned arithmetic that wraps on purpose, and 64-bit products in two places. No 128-bit
  arithmetic. In Swift: `UInt32` with `&+`, `&-`, `&*`, and `Int64` for the products. The constants are literals in the
  Swift file (a computed `static let` would cost a lazy-initialization check on every access).
- **Range.** Exact for every day whose R.D. fits an `Int32`: about ±5.88 million years. icu4s's valid range
  (`RataDie.validRange`, ±365,000,000 days, about ±1 million years) is well inside it.
- **Months.** Civil order (Tishri 1 ... Elul 12; in a leap year Adar I 6, Adar II 7, Elul 13). icu4s keeps ICU's slots in
  `HebrewDateInner` (Adar I is slot 6, only in a leap year); `Hebrew` maps between them.

It fits Swift as it is: `Sources/CalendarEngines/CalendarComplex/HebrewFast.swift` (the MIT notice in its header), an
internal enum that `Hebrew` uses for everything (the date of a day, the day of a date, the day of the year, the lengths
of the year and the month, the leap year). Every other Hebrew conversion of icu4s already went through `Hebrew`: date
formatting's fields (`Sources/Calendars/Calendars.swift`), the date parsers, the arithmetic of `PlainDate`. The old
arithmetic (`Upstream/HebrewArithmetic.swift`, the user's swift-foundation code that `Scripts/sync-calendars.py` writes)
stays, unedited, as the oracle of the tests; nothing in the library calls it, so an app does not ship it. A year beyond
±5,000,000 is refused (`DateNewError.invalidYear`) so that no date wraps around (decided alone, in QUESTIONS.md).

## 2. Correctness

| Check | Inputs | Result |
|---|---|---|
| New against old (the user's swift-foundation code) | every day of `RataDie.validRange`: 730,000,001 days, both directions (release, 17.9 s) | the same, every round trip exact |
| New against old, in `swift test` | every day of the first 3,000 years and of 5000–6100; every 997th day of the valid range; the length and leap of every year from −1,000,000 to 1,010,000, the months of every 97th | the same |
| New against ICU4C 80.0.1 | 28.2 million days: every day of the years about −3,000 to 12,000; every 997th day of the valid range; 2 million random R.D. in ±2.1 × 10⁹; 1 Tishri and the day before it of every year from −5,000,000 to 5,000,000 | the same, up to ICU's own year limit (ICU clamps the year field at ±5,000,000) |
| `Scripts/verify-icu4c.sh dates calendararithmetic icu4x dateparse` | ICU4C's and ICU4X's comparisons that reach Hebrew (formatting in 18 calendars, the calendar monkey, extreme points in time, arithmetic, parsing) | all as committed |

**The two ICU bugs of the author's blog** ("The bugs manifest only for dates over 80,000 years in the future, and for
negative years ... fixed in ICU ... 79.1"). They are ICU-23007 (commit `5267bb57783`, 2026-07-08, in `release-79.1`): C++'s
truncating `/` and `%` on negative values (the parts, the weekday, `isLeapYear` before the year 1), and `>` where the
postponements Gatarad and Betutakpat need `>=` (the molad exactly at the threshold). The same inputs through the ICU of
macOS 27.2 (`libicucore`, ICU 78.1):

| | year ≤ 0 | years 1 to 79,999 | years ≥ 80,000 | errors |
|---|---:|---:|---:|---:|
| year starts (20,000,002 days) | 74 wrong | 0 | 72 wrong (first: 1 Tishri 88370 a day late) | 43 (far negative) |
| every 997th day of the valid range | 7 wrong | 0 | 0 | 0 |
| 2 million random days | 9 wrong | 0 | 10 wrong | 0 |

ICU4C 80 (icu4s's bar) has the fix: no difference. **icu4s never had either bug**: the old arithmetic (the user's
swift-foundation code, in 64-bit integers with floor division) is the same as the new one on every day of the valid
range. The other Hebrew code of icu4s has no arithmetic of its own: `Hebrew.swift` (the calendar's API, shaped after
ICU4X's port) called the old arithmetic and now calls the new one, and date formatting (`Sources/Calendars`), the parsers
and `PlainDate` go through `Hebrew`. ICU4X itself is not in icu4s; the `icu4x` component compares within ICU4X's range
and is as committed.

## 3. Speed

Release builds of `Tests/Benchmark` (Tests/Benchmark/method.md), the old code from a worktree of `f8e13704` with the same
rows; best of 3 runs; ns per conversion; the hashes of all three sides are the same (the dates are the same).
`fromRataDie`: `PlainDate.fromRataDie` and the year, month and day; ICU4C: `Calendar::setTime` and `get` of the extended
year, month and date. `toRataDie`: `PlainDate(year:month:day:calendar:)` and `rataDie`; ICU4C: `clear`, `set` of the 3
fields and `getTime`. 10,000 days every 37th from R.D. 700,000 (1917–2930), and 10,000 random days of the valid range
("far").

| Row | Old (swift-foundation) | New | New vs old | ICU4C 80 | New vs ICU4C |
|---|---:|---:|---|---:|---|
| `calendar.hebrew.fromRataDie` | 31.1 | 23.0 | ▲ 1.35× faster | 119.0 | ▲ 5.2× faster |
| `calendar.hebrew.toRataDie` | 52.2 | 48.5 | ▲ 1.08× faster | 90.8 | ▲ 1.9× faster |
| `calendar.hebrew.far.fromRataDie` | 51.8 | 28.8 | ▲ 1.80× faster | 130.3 | ▲ 4.5× faster |
| `calendar.hebrew.far.toRataDie` | 68.1 | 48.7 | ▲ 1.40× faster | 93.5 | ▲ 1.9× faster |
| `date.calendar.hebrew.en` (a long date in the Hebrew calendar) | 328.2 | 281.0 | ▲ 1.17× faster | | |
| `date.calendar.hebrew.ja` | 359.4 | 312.7 | ▲ 1.15× faster | | |

The old code was already fast for days of the same year one after the other (its one-slot cache of a year's data); the
gain is largest where each day is in another year (the far rows). `toRataDie` is mostly `PlainDate`'s checks (the month
code, the day against the month's length), which are the same in both.

## 4. Size

`Scripts/app-size.py` (clean builds, stripped; content is the sum of the sections), the old code from the worktree of
`f8e13704` (`app-size-hebrew-fast-before.txt`) and the new (`app-size-hebrew-fast-after.txt`):

| App | Content before | After | Change |
|---|---:|---:|---:|
| `plaindate` (a Gregorian `PlainDate`; links the calendar engines, so `Hebrew` too: its code is public) | 203,096 | 201,304 | −1,792 |
| `plaindate-hebrew` (a Hebrew `PlainDate`) | 202,984 | 201,176 | −1,808 |
| `date-hebrew` (a long date in the Hebrew calendar, `DatePatterns` and `Calendars`) | 422,089 | 420,245 | −1,844 |
| `datepattern-format` (a Gregorian date; no calendar engines) | 277,757 | 277,757 | 0 |

Smaller and faster: the old arithmetic (its year cache with a `Mutex`, its 64-bit divisions, its biblical-to-civil month
tables) is no longer in an app. Decision 190 is met with room to spare.

## 5. The rest of the repository

Each of the repository's other algorithms against the code icu4s runs for the same thing, on the same inputs (release,
`swiftc -O`, best of many rounds; the programs are in /tmp/overnight-2026-12-11/greg and timewd, not kept). Results are the
same on every input checked.

| Algorithm (licence) | icu4s's place | icu4s | The repo's | ICU4C 80 | Kept? |
|---|---|---:|---:|---:|---|
| Hebrew, `hebrew/algorithms/benjoffe.hpp` (MIT) | `Hebrew` (every Hebrew date) | 31.1 / 52.2 ns (day → date / back, through `PlainDate`) | 23.0 / 48.5 ns | 119.0 / 90.8 ns | **yes** (sections 1–4) |
| Gregorian day → date, `gregorian/algorithms/benjoffe_fast32_v2.hpp` (Boost, BSL-1.0) | date formatting (`DatePatterns/Gregorian.swift`, Hinnant's `civil_from_days`) | 3.17 ns | 1.49 ns | | **no**: 1.7 ns of a date format's 180–440 ns (under 1%), and exact only within ±1.5 million years (option C; option A ±284,449), so the formatter, which takes any moment ICU4C takes (±5.8 million years), would keep the old code beside it |
| the same | `PlainDate`'s Gregorian family (`Upstream/Gregorian.swift`, the user's swift-foundation `_CalendarGregorian`, the Explanatory Supplement's algorithm) | 3.25 ns of `PlainDate.fromRataDie`'s 20.8 (`toRataDie` 36.5) | 1.50 ns | 39.0 / 55.1 ns (`calendar.gregorian.*` rows) | **no**: ▲ about 1.09× for `fromRataDie`, and Foundation's code stays for the Julian days before 1582, so it would add a second Gregorian algorithm under another licence to icu4s's copy of the user's code. Better done in swift-foundation itself (for the user: Foundation's `Calendar` would gain the same ~1.75 ns per conversion; the Boost licence there is the project's call) |
| Time of day and weekday, `time/algorithms/benjoffe.hpp`, `weekday/algorithms/benjoffe.hpp` (MIT) | date formatting's fields (4 divisions and a floor modulo) | 2.35 ns | 1.6–1.7 ns | | **no**: about 0.7 ns of a date format |
| Easter, `easter/` (MIT) | none: icu4s has no Easter | | | | — |

`PlainDate`'s Gregorian conversions are already ▲ 1.9× (day → date) and ▲ 1.5× (back) faster than ICU4C's
`Calendar` (the rows `calendar.gregorian.fromRataDie` and `toRataDie`, added to `Tests/Benchmark` with the Hebrew rows).
