# The overnight run of 2026-12-01 to 2026-12-02: measured details

The morning summary is in `OVERNIGHT.md`; this file has the numbers behind it. Sizes are the content of a release app
(`Scripts/app-size.py`, bytes of code and data, the data tool's cut); speed is `Tests/Benchmark/run.sh` (nanoseconds
for one operation, the best of 7 rounds). Speed against before: ▲ faster / ▼ slower.

## T6: the dictionaries of words

| App | Content (bytes) | Of it data | Note |
|---|---:|---:|---|
| words (en) | 85,678 | 26,034 | the same before and after T6 step 2 (a word app without a dictionary) |
| words-thai | 237,000 | 164,387 | Thai dictionary 126 KB; +1,172 bytes over step 1 (the code that finds Chinese and Japanese runs) |
| words-japanese | 2,219,894 | 2,106,197 | cjdict 2.0 MB, the NFKC tables |

The engine inline in Segmentation cost +15.3 KB in every word app; behind the hook, +2.1 KB (the hand-off).
Comparison: 749 texts in 8 locales (en th lo km my ja zh zh-Hant), 23,968 of 23,968 boundaries as ICU4C.

## T7: no sentence break after abbreviations

| App | Content (bytes) |
|---|---:|
| sentences before T7 | 89,030 |
| sentences after T7 (the hand-off) | 89,968 to 89,980 |
| sentences with abbreviations (en) | 97,716 |
| words before / after | 85,678 / 86,628 |

The first form (all in Segmentation) cost +7.5 KB in every segmentation app; a product, a tuple and the shared boundary
loop brought it to about +950 bytes. Comparison: 4,545 texts in 13 locales with ss=standard and en without: 63,630 of
63,630 sentence lines as ICU4C.

## T8: title case of a whole text

| App | Content | Code |
|---|---:|---:|
| titlecase-segment (CaseMapping) | 116,894 | 65,918 |
| words (Segmentation) | 86,628 | 60,594 |
| titlecase-text (Titlecasing) | 162,340 | 86,367 = case mapping + words, 0 of its own |

## T9: person names

| App | Content | Of it data |
|---|---:|---:|
| person-names with UnicodeProperties for the Script | 309,996 | 105,667 |
| person-names with PropertyTables | 259,307 | 105,667 |
| script-only (UnicodeProperties) before / after | 107,106 / 106,859 | 13,010 |

The Script reader in Core cost every app +1.8 KB (words 86,628 → 88,424); in the module PropertyTables, 0.
Property lookups after the move (`property.*`): gc.trie 22.2 → 8.4 ns (▲ 2.6× faster), sc.ranges 25.8 → 13.0
(▲ 2.0×), blk.ranges 23.7 → 10.7 (▲ 2.2×), bc.ranges 25.2 → 12.6 (▲ 2.0×), the other ranges ▲ 1.7–2.6×.
CLDR 49's personNameTest: 37,295 of 37,296.

## T10: durations

| App | Content | Of it data |
|---|---:|---:|
| units-hours (UnitsFormatter) | 459,687 | 13,921 |
| durations (DurationFormatter, 2 styles) | 471,213 | 17,635 |

Comparison: 36 durations × 4 widths × 1,000 locales: 142,964 of 144,000 as ICU4C; the rest in the 8 locales whose
measures already differ.

## T11: the converters in 3 products

| App | Content before | Content after | Code before | Code after |
|---|---:|---:|---:|---:|
| converter-utf8 (Converters) | 380,993 | 145,570 | 375,007 | 139,584 |
| converter-1252 (TableConverters, by name) | 5,505,201 | 5,441,649 | 375,231 | 247,621 |
| converter-iso2022jp (TableConverters, StatefulConverters) | 5,504,933 | 5,571,697 | 374,963 | 377,669 |

(The data of the two apps by name grew by the names table, 64 KB, since they now open by name through the names; it
is the same data any app that opens by name had.)

Speed of the converter rows, before → after (ns): windows-1252 encode 47.1 → 46.8, decode 36.8 → 38.5; Shift_JIS
47.2 → 47.6, 52.3 → 54.5; EUC-KR 40.6 → 44.8, 49.5 → 53.1; GB18030 38.1 → 41.3, 44.3 → 47.0; Big5 encode 88.7 →
114.1 (▼ 1.29×), decode 41.1 → 45.9; ISO-2022-JP encode 244.0 → 269.8 (▼ 1.11×), decode 253.4 → 293.8 (▼ 1.16×);
UTF-16LE and ISO-8859-1 within noise. Runs vary by about 5%.

On the way: the split first made the table rows +10–80% slower. Samples showed `swift_beginAccess` in
`MBCSTable.result`: the stored `var`s of the table, once `package`, kept their dynamic exclusivity checks; internal
again (with package getters for the two that the stateful converters read), windows-1252 encode went from +76% to
−1%. ISO-2022's constants (`CS`), cross-module, cost ISO-2022-JP encode +46%; moved back into StatefulConverters,
+11%.

## After the queue: speed (fallback item 4)

The benchmark's rows of Thai, Japanese and Chinese words now link the dictionary products (before, they were rules-only
and their outputs differed from ICU4C). Speed against the first run with the products, ns for one line:

| Row | Before | After | | ICU4C | Against ICU4C | Commits |
|---|---:|---:|---|---:|---|---|
| segmentation.word.th | 812.7 | 484.5 | ▲ 1.68× faster | 357.8 | ▼ 1.35× slower | 0faacee, 0d60907 |
| segmentation.word.ja | 1416 | 733.8 | ▲ 1.93× faster | 601.4 | ▼ 1.22× slower | 0faacee, 3533133, ac8531e |
| segmentation.word.zh | 1283 | 645.3 | ▲ 1.99× faster | 452.9 | ▼ 1.42× slower | 0faacee, 3533133, ac8531e |
| date.zone.short.en | 530.9 | 387.6 | ▲ 1.37× faster | 303.7 | ▼ 1.28× slower | 8a5a056 |
| date.zone.short.de | 572.1 | 403.1 | ▲ 1.42× faster | 310.2 | ▼ 1.30× slower | 8a5a056 |
| date.zone.short.ja | 628.9 | 430.9 | ▲ 1.46× faster | 318.8 | ▼ 1.35× slower | 8a5a056 |
| date.zone.location.en | 394.5 | 338.6 | ▲ 1.17× faster | 217.3 | ▼ 1.56× slower | 8a5a056 |

"After" is the whole benchmark of c23852f; "ICU4C" is its time with the conversion to and from UTF-16 (the base of
the ratio, `Tests/Benchmark/method.md`).

What changed: the dictionary engine read the text in place and looks up a dictionary only for the script of a run (it
copied the text and looked up all 9 every call); the NFKC normalizer of Chinese and Japanese is made once per data,
under a Mutex (+1.7 KB in a Japanese app); the arrays of a run sit in one buffer on the stack (Thai app −1.8 KB); the
names of zones (the locale resolved, the GMT format, the parsed offset patterns) are made once per formatter and table
(+3.6 KB in every date app; as a struct the cache cost +7.9 KB, as a final class +3.6 KB).

Size of the zone-name change (content of a release app, bytes): interval 476,033 → 479,666 (+3,633); message with a
zone 577,673 → 581,435 (+3,762); zone loop 318,920 → 322,563 (+3,643); words 86,628 → 86,636 (+8, a getter in Core).

Reverted in the review (2026-12-02, the user's choice C): the zone-name change (8a5a056), for its +3.6 KB in date apps
without zones (decision 190's second part); the zone loop and interval apps are 318,920 and 476,033 bytes again. T12 in
`OVERNIGHT.md` looks for a form without that cost. The `date.zone.*` rows above are back at their "Before" times.

Tried and reverted: the decomposition of NFC written into the array's own buffer (the normalization rows 5–17% slower,
+1.7 KB); MessageFormat's plural keywords compared by ASCII bytes (1–3% faster, inside the noise of about 5%).

The whole benchmark after this work (c23852f): 271 rows, all with ICU4C's outputs; 38 rows over 1.5× ICU4C's time
(40 before), 134 at most its time.
