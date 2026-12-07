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

## T18: the forms of Unicode, Latin-1 and ASCII in a product of their own

Sizes (content in bytes, clean builds of 26c65b0 before and of each step after):

| App | Before | Step 1 (the move) | Step 2 (ConverterInfo, MBCSPaths as classes) |
|---|---:|---:|---:|
| converter-utf8 (now with UnicodeConverters) | 139,890 | 134,266 | 133,659 |
| converter-1252 | 259,513 | 229,187 | 229,059 |
| converter-iso2022jp | 477,801 | 447,483 | 446,979 |
| converter-listed | 251,153 | 220,835 | — |
| converter-utf7-names (AllConverters) | 442,073 | 436,467 | — |
| converter-loop | 5,569,915 | 5,539,589 | — |

Tried and not kept: ConverterSelector and ConverterNamePieces as final classes too (converter-1252 230,249, +1,062 over
step 1). The copy code left in a windows-1252 app (3,412 bytes before step 2): Converter 1,284 (T24), MBCSToUnicode 460 and
MBCSFromUnicode 436 (per conversion), ConverterSelector 244, ConverterNamePieces 212, UnicodeOutput 184, ConverterUnicodeSet
168, BytesOutput 16, UnicodeSetBuilder 16.

Speed (ns, Tests/Benchmark rows converter.*): all rows within 1–5% of the committed numbers but windows-1252 decode (34.8
committed, 38.9–39.7 now); the commit before T18, measured in the same session: 43.3–48.2 for that row, ISO-8859-1 29.0–30.9
(now 29.3–30.7): no slowdown by T18. All outputs the same as ICU4C's.

## T20: the machine forms of the date values

Sizes (content in bytes; before: a58cacd, after: the commit of T20):

| App | Before | After |
|---|---:|---:|
| plaindate (`PlainDate`, no reader) | 187,854 | 187,858 |
| plaindate-iso (with `PlainDate(iso8601:)`) | — | 198,908 (first try: 202,433) |
| zoned (`ZonedDateTime`, no reader) | 483,471 | 483,475 |
| zoned-rfc9557 (with `ZonedDateTime(rfc9557:)`) | — | 495,624 (first try: 499,273) |

The +4 bytes is the fix of the Gregorian day numbers before 4717 BCE. The first try had a package record with two
raw-value enums (their conformances, witness tables and metadata, which an app keeps); as an internal record of plain
numbers, −3,525 bytes. Of the 11,050 bytes left, the reader's own functions are about 6.5 KB; the rest is the class of
the result, its strings and the code of the standard library they use.

## T21: the number parsers

Sizes (content in bytes; before: 29a97d9; `Scripts/app-size.py`):

| App | Before | After |
|---|---:|---:|
| decimal-format (DecimalFormatter in de) | 154,159 | 154,183 |
| decimal-parse (DecimalParser in de) | — | 195,483 (first try 215,396; with the currency search moved out 194,200; with the speed work 195,483) |
| percent-parse | — | 195,483 |
| currency-format (CurrencyFormatter, EUR in de) | 203,828 | 203,852 (first try 204,404: CurrencyData made package, undone) |
| currency-parse (CurrencyParser) | — | 275,690 |

Speed (ns per text, best of 7; the texts that the formatters write of 2,000 numbers, read back; all outputs as ICU4C's):

| Row | First | Final | ICU4C | |
|---|---:|---:|---:|---|
| decimal.en | 1,736.8 | 367.4 | 316.3 | ▼ 1.16× |
| decimal.de | 1,723.9 | 374.6 | 312.8 | ▼ 1.20× |
| decimal.ar | 1,796.8 | 429.0 | 324.9 | ▼ 1.32× |
| decimal.hi | 1,743.3 | 393.9 | 328.3 | ▼ 1.20× |
| decimal.ja | 1,715.6 | 385.2 | 314.9 | ▼ 1.22× |
| percent.en | 1,794.5 | 419.5 | 362.4 | ▼ 1.16× |
| percent.de | 1,884.1 | 503.3 | 374.6 | ▼ 1.34× |
| percent.ar | 1,939.6 | 559.6 | 387.7 | ▼ 1.44× |
| currency.en (CHF) | 1,842.9 (EUR) | 444.2 | 446.2 | ▲ 1.00× |
| currency.de (CHF) | 2,455.6 (EUR) | 577.7 | 539.2 | ▼ 1.07× |
| currency.ar (CHF) | 2,549.0 (EUR) | 669.7 | 557.2 | ▼ 1.20× |
| currency.hi (CHF) | 1,865.8 (EUR) | 460.1 | 459.8 | ▲ 1.00× |
| currency.ja (CHF) | 1,883.9 (EUR) | 454.4 | 445.3 | ▼ 1.02× |

Comparison (`Scripts/verify-icu4c.sh numberparse`): 448,101 texts, 442,169 the same; the others in
`Verification/known-differences.md`, Number parsing. Two ICU4C bugs found (Docs/ICU4C-bugs/numbers/): the currency
spacing's `||` skips the currency at the end of the text; the currency names fall back by truncation.

## T22: the date parsers

Sizes (content in bytes; before: 37f8987):

| App | Before | After |
|---|---:|---:|
| datepattern-format (DatePatternFormatter, medium date and time, de) | 260,807 | 260,627 (first try 261,169) |
| datepattern-parse (DatePatternParser) | — | 307,675 |
| datetime-format (DateTimeFormatter, yearMonthDay long, de) | 466,571 | 466,411 (first try 466,953) |
| datetime-parse (DateTimeParser) | — | 517,881 |

Speed (ns per text; the long date and medium time of 1,000 moments in UTC, read back; all outputs as ICU4C's):

| Row | First | Final | ICU4C | |
|---|---:|---:|---:|---|
| en | 2,508.6 | 1,365.4 | 1,368.1 | ▲ 1.00× |
| de | 2,318.8 | 1,181.6 | 1,242.0 | ▲ 1.05× faster |
| ar | 2,862.0 | 1,312.9 | 1,298.3 | ▼ 1.01× |
| hi | 2,866.3 | 1,389.3 | 1,303.5 | ▼ 1.07× |
| ja | 2,354.9 | 1,216.1 | 1,230.0 | ▲ 1.01× |

Comparison (`Scripts/verify-icu4c.sh dateparse`): 385,056 texts, 382,902 the same; the others in
`Verification/known-differences.md`, Date parsing. Two ICU4C bugs found (Docs/ICU4C-bugs/calendars/).

## T23: spelled-out numbers

Sizes (content, clean builds; `app-size-t23-before.txt`, `app-size-t23-final.txt`):

| App | Code | Data |
|---|---:|---:|
| German decimal app (reference) | 154,183 | 6,505 |
| German spell-out app, first version (with Numbers) | 298,032 | 15,268 |
| German spell-out app, final (SpelledOutNumbers only) | 211,035 | 15,268 |
| Numbering-system app (RuleNumbers), before T23 | 372,796 | 6,505 |
| Numbering-system app, after T23 | 403,928 | 6,505 |

The engine's growth in the numbering-system app: 54,662 -> 89,692 bytes first, cut to 81,048 (drafts as a class, a flag
instead of a Set, the spell-out's questions moved out), 85,256 with the rest of ICU4C's caller-rule syntax.

Speed (ns per number, `number.spellout.*`, the numbering style; `speed-spellout-t23.txt`):

| Row | First | Final | ICU4C | |
|---|---:|---:|---:|---|
| en | 2,768.4 | 554.9 | 445.0 | ▼ 1.25× slower |
| de | 3,394.8 | 908.7 | 717.8 | ▼ 1.27× slower |
| ru | 3,377.2 | 1,194.4 | 959.4 | ▼ 1.24× slower |
| ar | 2,590.7 | 661.5 | 515.8 | ▼ 1.28× slower |
| hi | 1,962.5 | 579.4 | 458.7 | ▼ 1.26× slower |
| ja | 1,162.1 | 504.1 | 374.9 | ▼ 1.34× slower |

The first version turned its scalars into a String by the standard library's generic path (78% of the time); then the
rule search went through the rules' references (18%).

Comparison (`Scripts/verify-icu4c.sh spellout`): 3,145,340 lines, all the same; the known lines left out are in
`Verification/known-differences.md`, Spelled-out numbers. A cut by style would keep (bytes of rules): ru 4,165 of 68,628,
de 2,373 of 8,407, en 641 of 4,136, pl 5,447 of 31,561 (T25, proposed).

## T24: the converters' API

Sizes (content, clean builds; `app-size-t24-before.txt`, `app-size-t24-after2.txt`):

| App | Before | After | |
|---|---:|---:|---:|
| UTF-8 decode | 133,659 | 134,213 | +554 (the streaming types) |
| windows-1252 | 229,059 | 229,720 | +661 |
| ISO-2022-JP | 446,979 | 446,382 | −597 |
| UTF-7 by a name made at run time (data) | 435,499 (70,044) | 378,300 (14,576) | with {"converter": ["UTF-7"]} |

In the UTF-8 app: the copy code of the struct gone (−1,084 bytes), the streaming types about +2 KB, `nextCodePoint`
(832) and the checked setters (1,340) moved to TestSupport. Comparisons (converters, charsetdetection): as committed.

