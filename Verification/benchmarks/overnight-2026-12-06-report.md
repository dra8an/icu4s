# The overnight run from 2026-12-06 15:54: measured details

The morning summary is in `OVERNIGHT.md`; here are the numbers behind it.

## T19: the full comparison with ICU4C after question 25

All 22 components of `Scripts/verify-icu4c.sh`, one at a time (15:54–16:44; dates 1,731 s, numbers 294, converters 254, names
161, translit 138, units 128, zones 91, the rest under a minute each). Every result file as committed, except:

| Component | Committed | Now | Why |
|---|---|---|---|
| dates: date formatting with the keyword nu | 140,168 compared (5,006 identifiers), 720 different | 140,140 (5,005), 720 different | `de@numbers=arab` of Verification/keyword-identifiers.txt is now `de-u-nu-arab` (decision 214), which the list already had |
| numbers: units with a usage | 179,790 compared (5,993 identifiers), 265 different | 179,640 (5,988), 265 different | the 5 identifiers in ICU's form are now BCP 47 ones the list already had |
| names: display names, 2,726 items × 8 settings | 166,751 different | 312,202 different | icu4s-verify passed ICU4C's items in ICU's form to the library (709,271); fixed: read through `LocaleForm.bcp47`. The 145,451 more are 75 identifiers that exist only in ICU's form (`x_private`, `i_klingon`, `en@a=b;c`, `en_US.UTF-8`, `en__US`, ...), not applicable by decision 214; the items in BCP 47 as before |

## T17: the names of time zones in a product of their own

Sizes (`Scripts/app-size.py`, content in bytes, clean builds of 6fbf5e5 before and of each step after):

| App | Before | Step 1 (the move) | Step 2 (no dead code, no copy code) | Step 3 (the cache, one slot) |
|---|---:|---:|---:|---:|
| date-plain (no zone) | 281,170 | 261,678 | 260,863 | 260,863 |
| date-zone (a zone, no TimeZoneNames) | 309,334 | 289,538 | 288,571 | 288,571 |
| interval | 469,805 | 450,153 | 449,333 | — |
| date-zone-names (with TimeZoneNames) | 309,334 (the same app) | 314,296 | 310,365 | 311,662 |

A 4-entry cache (least recently used out) was tried first: 313,476 (+3,111 over step 2) for the same speed as one slot
(+1,297); one slot kept. `nm`: no `assignWithCopy` for `ZoneNames`, `ZoneContext` or `TimeZoneRules` after step 2 (a private
enum of the GMT parts, `OffsetPart`, still has it, as before T17).

Speed (`Tests/Benchmark` rows date.zone, ns per operation, best of 7; the outputs the same as ICU4C's in every row):

| Row | No cache | One-slot cache | | ICU4C |
|---|---:|---:|---|---:|
| short.en | 535.5 | 384.9 | ▲ 1.39× | 312.2 |
| short.de | 560.1 | 399.4 | ▲ 1.40× | 313.0 |
| short.ja | 620.2 | 421.8 | ▲ 1.47× | 324.1 |
| long.en | 393.6 | 352.4 | ▲ 1.12× | 332.3 |
| long.de | 408.7 | 364.9 | ▲ 1.12× | 349.3 |
| long.ja | 411.2 | 369.3 | ▲ 1.11× | 317.9 |
| generic.en | 2,586.2 | 2,559.8 | ▲ 1.01× | 3,064.1 |
| location.en | 379.5 | 341.1 | ▲ 1.11× | 226.4 |
| location.de | 417.2 | 371.8 | ▲ 1.12× | 235.8 |
| location.ja | 375.6 | 329.2 | ▲ 1.14× | 231.7 |

Decision 190: the cache adds 1,297 bytes, only in apps with TimeZoneNames; short names gain 31–37% per KB, long names and
locations 9–11% per KB. The "no cache" column is the same speed as before T17 (short.en 531 then): the move costs no speed.
