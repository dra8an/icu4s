# Overnight

The queue of work for unattended runs, read by the `/overnight` skill,
which holds the rules of a run. Each task was decided by the user (its decision number is in "From"); work that needs a
user's decision of an hour or more is added here, not done while the user watches (CLAUDE.md). Tasks run top to bottom
unless a task says otherwise. Before 2026-12-01 this list was the "Overnight list" of `QUESTIONS.md`.

Statuses: **to do**, **running** (since when, expected end), **done** (commit), **parked** (why, and where it stopped).

## Now

The run of 2026-12-11: started 17:02 (the user's /overnight, no end time), planned end about 10:00 on 2026-12-12 (the queue
T33, T31, T32, then the final checks, the morning summary, the fallback list). caffeinate: task beq048j56 (until about
12:00). Retry job: b3733da1 (7,37 * * * *). Temporary files: /tmp/overnight-2026-12-11/.
Now: **No run in progress.** The run of 2026-12-11 ended 2026-12-12 09:44; the morning summary below.

### Run log, 2026-12-11

- 09:44 seed 66 (08:55-09:44): no new kind (collation lt dot above; bidi: FSI ended by a paragraph separator 1, angle bracket
  synonym 1). End of the run: morning summary current, retry job b3733da1 and caffeinate beq048j56 stopped.
- 08:55 seed 65 (08:03-08:53): no new kind (bidi: FSI ended by a paragraph separator 2, the mark after a bracket 1). Seed 66
  started (the last; until about 09:45), then the end of the run.
- 08:07 seed 64 (07:13-08:03): **one new kind**: the spoof bidi skeleton of PDF U+05BA RLI U+05C2 U+0637 U+0300 LRE (right to
  left), 1 of 80,000 lines: a trailing LRE counted as left-to-right by `Bidi.isMixedDirection` (ICU4C counts an embedding
  only through the next character's level), so the isolate is written as its own run and NFD reorders the marks.
  Recorded in known-differences.md (59857304), not fixed (needs the resolver's explicit levels and N0 results). The rest
  known (bidi: angle bracket synonym 1, the mark after a bracket 3, FSI ended by a paragraph separator 1). The seed loop
  stopped at 08:06 (seed 65 runs on, done by hand).
- 07:15 seed 63 (06:23-07:13): no new kind (bidi: angle bracket synonym 3, the mark after a bracket 4, FSI ended by a paragraph
  separator 2).
- 06:25 seed 62 (05:33-06:23): no new kind (collation lt dot above; bidi: angle bracket synonym 3, FSI ended by a paragraph
  separator 3, the mark after a bracket 1).
- 05:36 seed 61 (04:42-05:33): no new kind (collation vi: ợ + circumflex, the Vietnamese canonical-equivalence bug; bidi: FSI
  ended by a paragraph separator 3, the mark after a bracket 1, angle bracket synonym 1).
- 04:44 seed 60 (03:52-04:42): no new kind (bidi: angle bracket synonym 4, FSI ended by a paragraph separator 1).
- 03:54 seed 59 (03:02-03:52): no new kind (collation lt dot above, 3 strings; usage cup-jp floor below a power of ten; bidi: FSI
  ended by a paragraph separator 1, angle bracket synonym 1, the mark after a bracket 3).
- 03:04 seed 58 (02:12-03:02): no new kind (collation lt dot above; bidi: the mark after a bracket 4, FSI ended by a paragraph
  separator 1).
- 02:14 seed 57 (01:21-02:12): no new kind (collation lt dot above; bidi: angle bracket synonym 2).
- 01:23 seed 56 (00:31-01:21): no new kind (usage: kosaji floor below a power of ten; bidi: the mark after a bracket 4, FSI ended
  by a paragraph separator 1).
- 00:33 seed 55 (23:41-00:31): no new kind (collation lt dot above, 2 strings; bidi: angle bracket synonym 2, the mark after a
  bracket 4, FSI ended by a paragraph separator 2).
- 23:43 seed 54 (22:51-23:41): no new kind (bidi: angle bracket synonym 1, the mark after a bracket 1, FSI ended by a paragraph
  separator 2; usage, ranges, units, translit known).
- 22:53 seed 53 (22:00-22:51): no new kind (collation lt dot above, 2 strings; bidi: angle bracket synonym 1, the mark after a
  bracket 2, FSI ended by a paragraph separator 2).
- 22:03 seed 52 (21:10-22:00): no new kind (usage: ar-EG parsec beyond 64 bits, ICU4C's "two metres" in the dual; bidi: angle
  bracket synonym 5, the mark after a bracket 2, FSI ended by a paragraph separator 2).
- 21:12 seed 51 (20:20-21:10): no new kind (collation lt dot above; bidi angle bracket synonym, FSI ended by a paragraph
  separator; usage, ranges, units known).
- 20:20 fallback item 4: the benchmark refreshed (all 303 rows the same as ICU4C; the names.locale row fixed: it used "en_US",
  which the library refuses since decision 214, and looked 16x faster: 77fde054). Case lowering: CaseLocale per call (4 ns of
  29; a mapper made for a locale would be new API, for the user). ISO-2022-JP encoding: the kind compared once and more room
  reserved gave ▲ 1.03× only (reverted); its cost is the converter state made for every call and retains in characterJP:
  a redesign, not a fallback item. Then item 2: seeds 51 on.
- 20:15 final checks: swift test passes (1,069 + 242 + 34), the full verify-icu4c.sh as committed. The fallback list: item 4.
- 19:20 T32 done (42 min): the survey of 110 rows; 3 fixes kept (ranges ▲ 1.15×, Greek ▲ 1.62×, transliteration ▲ 1.08×),
  icuSimpleFormat not kept (+1.2 KB in every app, for the user), dates and the affixes not faster. Queue empty: final checks.
- 18:38 T31 done (47 min of its 4–6 h): number formatting ▲ 1.13–2.36×, faster than the PR on all its cases; number
  apps +3.6 KB (currency near the line).
- 17:50 T33 done (46 min of its 4–9 h): Hebrew ▲ 1.35–1.80× (▲ 5.2× vs ICU4C), apps −1.8 KB, equal on every day; the
  other algorithms of the repo not worth it (numbers in the report).
- 17:02 started; pre-flight: git clean, main not behind origin/main (243 ahead), 1.6 TB free, ICU4C oracle, work/cldr,
  work/cldr-production and icu4s-verify present.

### Run log, 2026-12-10

- 17:17 started; pre-flight: git clean, not behind origin/main, 1.6 TB free, ICU4C oracle, work/cldr, work/cldr-production
  and the release icu4s-verify present.
- 17:40 T29 done (25 min of its 1–2 h): the list of who named each public name, `Verification/public-names-audit.md`.
- 03:53 seed 50 (03:02-03:53): no new kind (usage cup-jp floor below a power of ten, bidi FSI ended by a paragraph
  separator 5, the mark after a bracket 3). End of the run: morning summary current, retry job b46d9cde and caffeinate
  bx0pf9v5d stopped.
- 03:05 seed 49 (02:12-03:02): no new kind: collation lt dot above, usage (parsec beyond 64 bits), bidi (FSI ended by a
  paragraph separator 2, the mark after a bracket 3, the angle bracket synonym 1). Seeds 42-49 done; seed 50 started
  (seeds3.sh, until about 03:55), then the end of the run.
- 02:14 seed 48 (01:22-02:12): no new kind: collation lt dot above (7 lines), bidi (angle bracket synonym 3 texts, FSI
  ended by a paragraph separator 1, the mark after a bracket 1), usage, ranges, units known.
- 01:27 seed 47 (00:31-01:22): no new kind: collation numeric after an equal prefix (fullwidth 1 then an untailored
  digit, 47 locales), lt ż + grave keeps the dot above in ICU4C (the Vietnamese/Lithuanian canonical-equivalence bug, example
  added to its file), bidi (FSI ended by a paragraph separator 4, the mark after a bracket 1, the angle bracket synonym 1).
- 00:33 seed 46 (23:41-00:31): no new kind: collation numeric after an equal prefix (44 locales, the case found with
  seed 46 on 2026-11-27), usage (parsec beyond 64 bits), bidi (1 rtl text, the mark after a paired bracket).
- 23:44 seed 45 (22:50-23:41): no new kind: bidi's 12 ltr/rtl texts are the mark after a paired bracket (7), the FSI
  ended by a paragraph separator (4), the angle bracket paired twice (1); usage, ranges, units all known kinds.
- 22:58 seed 44 (22:00-22:50): no new kind: usage (solar-mass in stones beyond 64 bits), ranges, units (unit/generic),
  bidi (5 ltr/rtl texts, all the mark after a paired bracket N0 resolved; checked through compare_bidi.py).
- 22:08 seed 43 (21:10-22:00): no new kind: usage (earth-mass beyond 64 bits, cup-jp below a power of ten), ranges
  (rounding-mode-unnecessary on doubles both ways, ICU's approximate scaled double), bidi (an ltr and an rtl text: the mark
  after a paired bracket N0 resolved), the known transliteration rule kinds.
- 21:11 seed 42 (20:11-21:02, units and numbers again 21:03-21:10): no new kind: the unit monkey's 42 lines are unit/generic
  (ICU4C's error), the usage monkey's 110 the mixed units beyond 64 bits; the Hebrew MMMMMM month 14 (decided 2026-11-25).
  The first loop did not keep the outputs: replaced by seeds2.sh, which does.
- 20:11 seed 41 (19:21-20:10): no new kind of difference in any component (bidi, usage, ranges, transliteration rules: the
  known kinds in other numbers); the generated files restored.
- 19:20 the full verify-icu4c.sh (18:29-19:20): all 27 components as committed (results.txt unchanged), no crash. Final checks done.
- 18:28 swift test: 1,069 + 236 + 34 tests pass.
- 18:24 T30 done (43 min of its 5-7 h): the report in Docs/Swift-Foundation-PRs/; the final checks start.
- 18:19 T30: edge sets, seeds 2-3, attributed runs, speed and size measured; ICU4C bug (scale dropped past 34 digits)
  written up in Docs/ICU4C-bugs; writing the report.
- 18:01 T30: set s1 compared 4 ways (4.8M lines each); 3 new-path bugs (B1-B3), data not reproducible from public
  CLDR 48 (D1), 4 cases where ICU is wrong and the new path right.
- 17:41 T30 started: the PR cloned into /tmp (head 69869e69, unchanged); read NumberPatternFormatter, the lookup, the
  pattern parser and the CLDR step; the flag read from T30_NEW_PATH in the /tmp clone only (test-only change).

## Queue

### T1. The two early drops that pass the new rule (at least 5% per KB)

- Status: done (17:53): the week steps kept (generic names at 2024–2025 dates about 8% faster, +348 bytes of content in date apps); the city of a zone was already redone on 11-28 (−812 bytes)
- From: q42, d190
- Estimate: about 1–1.5 h
- Where it stopped: —

**The two early drops that pass the new rule (at least 5% per KB):** a zone's exemplar city (+600 B for 18%) and the week steps (+568 B for 17%), both dropped on 2026-11-25. Write each again on today's code, measure size (`Scripts/app-size.py`) and speed (benchmark A/B), keep each only if it still passes; a row in the run summary either way

### T2. NFC_QC in the normalization trie's values

- Status: done (18:04): NFC_QC=Maybe is bit 31 of the canonical value; Hindi NFC −34%, Korean decomposed −23%, StringPrep −11–14%; every normalization app smaller (content −323 to −624 bytes, data −52)
- From: q45, d193
- Estimate: about 3–5 h
- Where it stopped: —

**NFC_QC in the normalization trie's values.** The quick check reads up to three structures for a code point from U+0300 (the trie's class and decomposition, the compatibility trie, the sorted NFC_QC Maybe list and No ranges, each a binary search); ICU4C's one norm16 says all of it. Put the NFC_QC flags into the trie's values and drop the lists: DataBuild (`kind_normalization.py`), the pack, the C header, `cuts.json` and both tools' cut (byte-identical), `NFCQuickCheck`; the tests that pin counts. Measure: the benchmark A/B (Hindi NFC ▼ 1.60×, NFKC ▼ 1.95×, isNFC ▼ 1.89× slower than ICU4C; StringPrep, IDNA) and the size of a normalization app, an IDNA app and a StringPrep app (`Scripts/app-size.py`, data and code). Keep only if it passes decision 190 (at least 5% per KB in the apps that use it); else revert and record the numbers. `Scripts/verify-icu4c.sh normalization idna stringprep` and the normalization tests before the commit. Not part of it: decomposed Vietnamese (▼ 1.93–2.02× slower, the composition search)

### T3. `NumberOptionsFormatter` and `DatePatternFormatter`: their state in one final class each

- Status: done (18:58): both formatters a struct of one reference to a final class of lets; intervals −19 to −25%, relative styles −14 to −25%, units with a usage −9%; units app −17.5 KB, message apps −15.1 KB, interval −13.9 KB, relative −9.5 KB of content
- From: q47, d194
- Estimate: about 3–4 h
- Where it stopped: —

**`NumberOptionsFormatter` and `DatePatternFormatter`: their state in one final class each** (CLAUDE.md's rule on types). Both are large structs, so a read from a class's property outside its methods copies them; the run fixed the places it found one by one (relative time, units with a usage, messages, intervals). The struct keeps one field, a reference to a final class of `let`s (costs nothing, as the rule says); the places that change a copy (a capitalization, a pattern, a precision: about 20) get an initializer or a parameter instead. Check: `nm` of the apps (no `assignWithCopy` for the two types), the number and date tests (`Scripts/test-numbers.sh`, the date tests), `Scripts/verify-icu4c.sh numbers units dates zones` on sample locales first, the benchmark A/B (numbers, units, relative time, messages, dates, intervals) and `Scripts/bench-numbers.py` and `Scripts/app-size.py` for a number, a unit, a date and an interval app. Keep if no app grows by more than decision 190 allows for its gain; a row in the run summary either way

### T4. Core's code that only some apps use, out of every app (decision 190's second part)

- Status: done (19:16): the plural operands of digits in a package-only module `PluralDigits` (apps without plurals −2,024 bytes; with plurals +182 to +198; plural selection 3–7% slower, about 1.5 ns); the UnicodeSet piece (52 bytes) kept, as it cannot leave Core for less
- From: d199
- Estimate: about 1.5–2.5 h
- Where it stopped: —

**Core's code that only some apps use, out of every app (decision 190's second part).** Three speed changes of the run put code in Core, so every app pays: the plural value without parsing text (+176 B; plurals 1.8×, relative time 1.3× faster), the plural operands on a stack buffer (+48 B; relative time 18%, units 10–20%), and a piece of the UnicodeSet pattern fix (+52 B; patterns 110× faster). Move each into the module that uses it (Plurals, UnicodeSets or the like; package API), measure every app (`Scripts/app-size.py`: the reference app and a plural, a relative-time, a unit and a pattern app) and the benchmark A/B. Keep each gain; if one cannot leave Core without losing it, record the numbers and ask the user. A row in the run summary either way

### T5. Likely subtags at run time

- Status: done (20:35): opt-in key 1 of regions/preferences (12,917 bytes) and the product LikelySubtags behind a hook; the identifiers outside the data and root with keywords have ICU4C's week; +640 bytes of code in every date app (for the user)
- From: q49, q30, d202
- Estimate: about 3–5 h
- Where it stopped: —

**Likely subtags at run time.** CLDR's likely subtags (7,868 entries in CLDR 49) as a data kind of its own, read only by apps that take locale identifiers at run time (the data tool knows them), for: root with a keyword (`und-u-rg-zzzzzz`: ICU4C takes en-US's week; `und-u-hc-h11`: the hour formats of en-US), the week rule and hour cycle of a locale outside the data (`dv`, `und-Thaa`, `und-Hira`), and wherever else ICU4C calls `addLikelySubtags` at run time. Steps: the kind (DataBuild, a compact form; measure its bytes), the lookup (UTS #35's algorithm, as ICU4C's `LikelySubtags`), its callers, the data tool's rule for shipping it, the comparisons (`rg`, `hc`, identifiers outside the data) and `Scripts/check-example.sh`. Keep only if the bytes are reasonable for the apps that get it; else record the numbers and ask the user

### T6. Dictionaries for the scripts without spaces, as ICU4C

- Status: done (21:49): Thai, Lao, Burmese, Khmer (step 1) and Chinese, Japanese (step 2) as ICU4C: 23,968 of 23,968 boundaries; Japanese phrases (lw=phrase, MlBreakEngine) not ported
- From: q20, d204
- Estimate: step 1 about 4–6 h, step 2 about 3–4 h
- Where it stopped: —

**Dictionaries for the scripts without spaces, as ICU4C** (decision 126 left them out: today these runs are split by the rules alone; the cause of the 56 Thai transliteration differences). Step 1: ICU4C's `DictionaryBreakEngine` for Thai, Lao, Burmese and Khmer (`ThaiBreakEngine` and its kin, on the dictionaries' UCharsTrie/BytesTrie from ICU4C 80's .dict files), each dictionary a data kind of its own, shipped only for an app whose locales use the script (Thai 126 KB, Lao 163 KB, Burmese 254 KB, Khmer 446 KB as ICU4C compiles them; measure ours). Step 2: the `CjkBreakEngine` for Chinese and Japanese (2.0 MB; its own kind). Check: ICU4C's rbbitst cases left out so far (71 word texts in these scripts), `Scripts/verify-icu4c.sh segmentation translit` (the 56 Thai lines), the data tool's cut, the size of a Thai app and an English one (no change). Keep each script only if it matches ICU4C

### T7. No sentence break after abbreviations

- Status: done (22:23): 63,630 of 63,630 sentence lines as ICU4C in 14 locales; rbbitst's 5 ss=standard cases pass
- From: q20, d204
- Estimate: about 2–3 h
- Where it stopped: —

**No sentence break after abbreviations** (ICU4C's `ss=standard`, `FilteredBreakIteratorBuilder` with CLDR's `segmentations/.../suppressions`): a small per-locale list as a key of `segmentation/sentence` or a kind of its own (measure), the filter on the sentence segmenter, the 5 rbbitst cases with `ss=standard` left out so far, and a comparison with ICU4C in every locale that has suppressions

### T8. Title-casing a whole text

- Status: done (22:34): the module Titlecasing, 0 bytes of code of its own; the example matches ICU4C's u_strToTitle
- From: q21, d205
- Estimate: about 1 h
- Where it stopped: —

**Title-casing a whole text** (ICU4C's `u_strToTitle` with no break iterator): a small module on CaseMapping and Segmentation with `titlecase(_:locale:)` (the locale's word segmenter, then `TitlecaseMapper.titlecase(_:boundaries:...)`), so that CaseMapping keeps no dependency on segmentation; a `///` comment and an overview example; the comparison with ICU4C's u_strToTitle (the 13 texts in every locale, `Scripts/verify-icu4c.sh casemap`); the size of a title-casing app

### T9. Person names

- Status: done (23:20): CLDR 49's test files 37,295 of 37,296; a person-name app 259 KB of content
- From: q35, d207
- Estimate: about 4–6 h
- Where it stopped: —

**Person names** (after T1–T8). ICU4C has none, so the bar is CLDR's `common/testData/personNameTest` (112 locale files; ICU4J's `PersonNameFormatter` passes them). A data kind `names/person` from CLDR's personNames (155 locales; the name order locales, the parameter defaults, the foreign space replacement, the initial patterns, the patterns by order, length, usage and formality; measure its bytes), a module `PersonNames` with `PersonName` (plain fields: title, given, given2, surname, surname2, generation, credentials, its locale) and `PersonNameFormatter(locale:length:usage:formality:)` (ICU4J's algorithm: the name's locale and script, the order, native or foreign, initials, the space replacement), `///` comments and an overview example; port CLDR's test files as tests; the size of an app that formats names

### T10. A duration formatter

- Status: done (23:38): 142,964 of 144,000 as ICU4C in all locales (the rest: 8 known locales); a duration app = a units app +11.5 KB
- From: q36, d208
- Estimate: about 3–4 h
- Where it stopped: —

**A duration formatter.** The `durationUnits` patterns (hm, hms, ms) into the data (a key of the kind units or a small kind; measure), a module with a plain `Duration` value and `DurationFormatter(locale:style:)` (long, short, narrow: the mixed-unit formatting that exists, as ICU4C's `MeasureFormat::formatMeasures`; digital: the patterns, as `UMEASFMT_WIDTH_NUMERIC`), no copied code; `///` comments and an overview example; an oracle with ICU4C's `MeasureFormat` (every locale, the widths, a set of durations) in `Scripts/verify-icu4c.sh units`, and the 18 `durationUnits` values the unit comparison leaves out now; the size of a duration app

### T11. The converters in 3 products

- Status: done (00:20): the converter comparison unchanged; a UTF-8 app -235 KB of code
- From: d211, point 54
- Estimate: about 3–4 h
- Where it stopped: —

**The converters in 3 products** (H0's proposal, `Verification/benchmarks/separable-code.md`): `Converters` (the type, conversion, callbacks, the Unicode forms, Latin-1, ASCII), `TableConverters` (MBCS, names and aliases, `ConverterInfo`, the selector, the sets), `StatefulConverters` (ISO-2022, HZ, ISCII, LMBCS, compound text, SCSU, BOCU-1, UTF-7, IMAP), and an umbrella product for opening by a name from outside; package API between them, no code copied; the data tool's product notes and `Scripts/check-example.sh`; `///` comments and the overview pages (`Scripts/build-docs.sh`, `Scripts/check-doc-examples.py`); the whole converter comparison unchanged (`Scripts/verify-icu4c.sh converters`); clean release sizes of a UTF-8 app, a windows-1252 app and an ISO-2022-JP app, before and after

### T12. Zone names made once per formatter, at no cost to date apps without zones

- Status: parked (18:37): a decision for the user (`Verification/benchmarks/overnight-2026-12-02-report.md`, T12)
- From: the review of 2026-12-02, item 14 (the user: "go with C")
- Estimate: about 1–2 h
- Where it stopped: measured; no form inside DatePatterns can be free for apps without zones (its public `format(secondsSince1970:in:)` keeps all zone code, 34.7 KB, in every date app). The way: the zone names in a product of their own behind a data hook (option A of the report), an API change for the user to decide.

**The speed of zone names without the 3.6 KB in every date app.** Commit 8a5a056 made the names of zones (the locale
resolved, the GMT format and its offset patterns parsed) once per formatter, in a `Mutex<ZoneNames?>` of
`DatePatternState`: short names ▲ 1.37–1.46× faster, locations ▲ 1.14–1.18×, but +3.6 KB of code in every date app,
also those that never show a zone (against decision 190's second part); reverted 2026-12-02. Look for a form whose
code only apps that format zones carry (for example a cache reached only from the zone code, so that the linker drops
it with that code); measure with `Scripts/app-size.py zone-loop interval` and an app without zones, and the `date.zone.*`
rows of the benchmark. The user (2026-12-02): be careful about size, an aggressive eviction policy, keep it small; a
cache for the whole library was asked about and judged not worth it (every API with zone names formats through
DatePatterns' formatter). Kept only if it passes decision 190 in full; else it stays reverted.

### T13. Literal patterns without the run-time property code (sets and transliteration)

- Status: done (18:52): pattern-literal and regex-set −64.9 KB; run-time pattern and transliteration apps +3 KB
- From: decision 212's follow-up 1 (the user, 2026-12-02: "can you add this to overnight")
- Estimate: about 2–3 h
- Where it stopped: —

**Apps of UnicodeSets and Transliteration without UnicodePropertyNames and UnicodePropertySource when they do not need
them.** After decision 212 every set and transliteration app still links the names of properties (19.4 KB) and the
properties by their codes at run time (17.7 KB), also when all its patterns and rules are literals that the data tool
resolved at build time (the pattern-literal app ships no property data, yet carries both). Separate the parser's
run-time property path (the lookups of `[:name=value:]`, `\p{...}`, through `PropertySource.shipped` and
`PropertyNames`) so that only an app that makes patterns or rules at run time (or calls `UnicodeSet(pattern:properties:)`)
links it: for example a hook of the data, as the dictionaries (written only when the data tool finds a run-time pattern
or rule), or the run-time path in a product of its own. No code copied (one parser); the public API stays as it is
where it can. Measure with `Scripts/app-size.py --map pattern-literal pattern-runtime regex-set translit-greek
translit-typed translit-any` before and after (content and the bytes of each module); checks: the tests of sets and
transliteration, `Scripts/verify-icu4c.sh unicodeset translit` all as committed, `Scripts/check-doc-examples.py`
for the modules touched, `Scripts/build-docs.sh`, the benchmark rows `unicodeset.*` and `translit.*` (decision 190:
nothing added to apps without the feature).

### T14. The names of properties in a compact binary format

- Status: done (19:05): UnicodePropertyNames' code 19,351 → 9,124 bytes, its data +3,725; apps −6.5 to −10.1 KB
- From: decision 212's follow-up 2 (the user, 2026-12-02: "can you add this to overnight")
- Estimate: about 2 h
- Where it stopped: —

**`PropertyNames` smaller and quicker to start.** Its 19.4 KB of code (`Verification/benchmarks/properties-split-report.md`)
is mostly the code that parses the text of the kind properties/names ("P\t...", "V\t...", split by tabs and "|") into 4
dictionaries, with integer parsing and the standard library's dictionary code specialized for them. Write the names
in the data as sorted binary tables (`DataBuild/kind_properties.py`: the loose forms of the names sorted, with the
property and value numbers; the names of each property and value by number) and look them up in place with a binary
search, as the other readers do: no dictionaries, no parsing at start. The data's size before and after (the full
pack and an app with `PropertyNames()`), the code (`Scripts/app-size.py --map property-names pattern-runtime`); checks:
`PropertiesTests` and the property name cases of the ported tests, `Scripts/verify-icu4c.sh properties unicodeset`
all as committed, the overview example of UnicodePropertyNames.

### T15. Only the converters an app names: finish it, then the names cut too

- Status: done (19:29): a windows-1252 app 5.44 MB → 265 KB (data 5,194,028 → 17,638 bytes)
- From: the review of 2026-12-02, item 11 (the user: "this is unacceptable", then "add that for tonights work")
- Estimate: about 1.5–2 h
- Where it stopped: the branch `converter-data`, one commit "Work in progress: only the converters an app names ship"

**An app that opens one code page got all 5 MB of converter tables.** `DataSet.cutConverters` existed, but nothing set
the kind's key `encoding`. On the branch `converter-data` (not merged): the data tool reads
`{"keys": {"encoding": ["windows-1252", ...]}}` from `icu-data.json` (a name the data does not have stops the tool;
"*": all) and, without it, ships only the converters that the app's `Converter(named: "...")` calls name with string
literals when the app opens converters in no other way (`.init(named:`, `Converter(ccsid:`, `ConverterSelector`,
`available(`: all, with a note); one scanner, `Tool.literalArguments`, now serves the literal patterns too. Measured
(`Verification/benchmarks/app-size-converters-literal.txt`): windows-1252 app data 5,194,028 → 73,176 bytes, content
5.44 MB → 321 KB; ISO-2022-JP 5.57 MB → 539 KB; a name made at run time: all, as before.

1. **Finish the branch:** run `swift test --filter DataKitTests` (the new test `theScanOfTheConvertersThatTheAppNames`
   is written, not run), the whole `swift test`; a paragraph on the key `encoding` and on literal names in the
   overview page of TableConverters (and AllConverters), `Scripts/check-doc-examples.py TableConverters AllConverters
   Converters StatefulConverters`; `Scripts/check-example.sh` if it covers converters; a decision in `DECISIONS.md`
   (the next number) and the row in `QUESTIONS.md`; merge into main (fast-forward) and delete the branch.
2. **The names cut too:** of the 73 KB left, about 64 KB is the alias table (converters/names) of every converter.
   Cut it to the aliases of the converters that ship and of the algorithmic ones ("UTF-8", "utf-16le", ...: opening by
   name reaches them, `ConverterNames.swift` near `Converter.algorithmic(named:)`), so that every name that opens a
   shipped converter still opens it and every other name gives nil as before. Check: the converter tests, the
   converter comparison (`Scripts/verify-icu4c.sh converters`, all as committed: the oracle's app has all tables),
   `Scripts/app-size.py converter-utf8 converter-1252 converter converter-iso2022jp converter-loop` before and after.

### T16. The code review of everything since 2026-11-29, then acting on its findings

- Status: done (20:46): 7 findings (3 important), all fixed and checked (Verification/code-review-2026-12-02.md)
- From: the user, 2026-12-02: "add it as the last item for tonight. then act on code review findings after that"
- Estimate: about 2–3 h (the review 30–60 min, the fixes the rest)
- Where it stopped: —

**The review.** Nothing since the code review of 2026-11-29 (it ended at 76f384c, "Full swift test and verify after
the code review") was reviewed: the run review of 12-01 (decisions 189–211), the night's T1–T11 (person names, the
dictionary engines, the converters in 3 products, sentence abbreviations, durations, likely subtags, NFC_QC, the two
formatters as final classes), the review of 12-02 (decision 212, the zone-name revert), and tonight's T12–T15. Run
`/code-review high 76f384c..HEAD` (the level of 11-29; hand-written code: generated files, goldens and test data
left out), at the end of the queue so that tonight's work is in it. Write its findings, as it reports them, into
`Verification/code-review-2026-12-02.md` (each: file and line, what, severity) before acting on any.

**Acting on the findings, one at a time, each its own commit:** a real bug or a broken project rule (CLAUDE.md: no
Foundation in the library, no per-type copy code, no code duplication, decision 190, `///` comments of public API) is
fixed with a test where one can show it, and the checks of the code it touches (its tests, the components of
`Scripts/verify-icu4c.sh` it reaches, the sizes with `Scripts/app-size.py` when code moves); a fix that fails a check
is reverted, not committed broken. A finding that is a choice of API, naming or a trade of size against speed is not
acted on: it goes to the morning summary and `QUESTIONS.md` ("Decided alone" only when a fix was made; else "Open")
for the user. No renaming suggestions (the user's rule). A finding that turns out not to be real: in the file, with
why. At the end: the full `swift test` and the full `Scripts/verify-icu4c.sh` (the run's final checks), all as committed
or each new difference explained.

### T19. The full comparison with ICU4C after question 25 (run it first, before T17 and T18)

- Status: done (16:48): every component as committed but by design: dates keywords 5,006 -> 5,005 identifiers (720 differences as before), numbers usage 5,993 -> 5,988 (265 as before), names 166,751 -> 312,202 differences: +145,451 on 75 identifiers in ICU's form (decision 214), after icu4s-verify reads ICU4C's items through LocaleForm.bcp47
- From: the user, 2026-12-06: "add the full verify to tonight's overnight queue"
- Estimate: about 1 h (the last full runs: dates about 29 min, numbers about 5 min, units about 2 min, all about 50 min; the release build of icu4s-verify first, after Core changed)
- Where it stopped: —

**Why.** Question 25 (decisions 214–217, commits 2f79ee6..8518ad2) changed Core (`LocaleKeywords` and `canonicalLocale` read BCP 47
only) and so every component's reading of locales. The full `swift test` passed (1,032 + 214 + 33), and the comparisons
that the change touches were run by hand (dates' keyword nu: 720 differences as committed; units' usage: 265 as
committed; segmentation: as committed). This run is the check of every component.

**How.** First, so that the run is a baseline for T17 and T18: `Scripts/verify-icu4c.sh` with no component (all), in the
background with a limit of 2 h, watched (its log's section lines). Expected: every result file as committed, except two
counts that change by design: the keyword identifiers of dates (5,006 -> 5,005 identifiers, 140,168 -> 140,140 lines:
`de@numbers=arab` is now `de-u-nu-arab`, which the list already had) and the unit usage of numbers (5,993 -> 5,988
identifiers: its 5 identifiers in ICU's form are now BCP 47 ones the list already had); their differences stay 720 and
265. Any other change: explain it (a known kind) or fix it before T17. Commit the result files with the counts in the run
log; the golden files that the run rewrites (Tests/Golden/format-keywords-icu4c.txt: one line's identifier) with their
pinned tests (`keywordsAgainstICU4C`: 448 cases).

### T17. The names of zones in a product of their own, behind a data hook (T12, option A)

- Status: done (18:42): TimeZoneNames (decision 225): date apps without zone names −20.3 to −20.8 KB of code; with the product +2.3 KB and short names ▲ 1.39–1.47× (the one-slot cache), long and locations ▲ 1.11–1.14×; no copy code; dates, zones, messageformat as committed; 55 overview examples and every example app pass
- From: the review of 2026-12-04, item 1 (the user: "A, add it to overnight"); T12's measurement
- Estimate: about 3–5 h
- Where it stopped: —

**The names of zones out of DatePatterns.** Every date app carries 34.7 KB of zone code today, also one whose patterns
show no zone (DatePatterns' public `format(secondsSince1970:in:)` reaches it; decision 175). Move the names of zones
(ZoneNames, the name forms of `zoneText`: z, zzzz, v, vvvv, V, VV, VVV, VVVV; the localized GMT format) into a product
of their own, reached through a hook of the app's data as the dictionaries (T6): the data tool writes the hook only for
an app that links the product. Without it a zone field is the offset in root's words ("GMT+01:00"), as
`format(secondsSince1970:offsetFromUTC:)` writes it, and the data tool notes it when the app's patterns have a zone
field (as for the dictionaries: a note, not an error). TimeZoneRules (the offsets) stays where the public API needs it.
Then the cache of zone names (8a5a056's form, reverted 2026-12-02: once per formatter, one slot, no growth) goes into
the new product only; the user (2026-12-02): careful about size, an aggressive eviction policy, keep it small.
Also fix the per-type copy code found by T12 (`assignWithCopy` for ZoneNames, 396 bytes, and ZoneContext, 340: the
project's rule), whichever module they end in.

Measure: `Scripts/app-size.py date-plain date-zone zone-loop interval` and the other date cases (expected: date apps
without zone names −20 to −30 KB; apps with zone names: the product's cost, reported), the `date.zone.*` rows of
the benchmark (short names ▲ about 1.4× faster expected with the cache). Checks: the date tests, `Scripts/verify-icu4c.sh`
dates, intervals, relative, messageformat (every count as committed), the overview examples (`Scripts/check-doc-examples.py`:
an example with zone names lists the product). The product's overview page and its `///` comments. Keep the cache only
if it passes decision 190 in the apps with the product. No renaming suggestions; the product's name is a working name
for the user.

### T18. The forms of Unicode out of the Converters core, opened by name through a data hook (item 11, option C)

- Status: done (19:18): UnicodeConverters (decision 226): windows-1252 and ISO-2022-JP apps −30.5 to −30.8 KB, a UTF-8 app −6.2 KB; converters and charsetdetection as committed; speed within noise
- From: the review of 2026-12-04, item 3 (item 11 of 12-02; the user: "C, add it to overnight")
- Estimate: about 3–5 h
- Where it stopped: —

**What a tables-only app carries.** Measured 2026-12-04 (`Scripts/app-size.py --label item11 --map converter-utf8
converter-1252`; `Verification/benchmarks/app-size-item11*.txt`): Converters is 95,918 bytes in a windows-1252 app, of
which 26,474 are the converters of Converters' own (UTF-8/16/32, CESU-8, Latin-1, ASCII, their constants and
`ConverterInfo.fixed`), 16,949 the type, the loop, callbacks and substitution, 5,402 a converter's sets and
ConverterInfo, 3,388 per-type copy code (`assignWithCopy`/`initializeWithCopy`/`assignWithTake` for Converter,
FromUnicodeConversion, ToUnicodeConversion, the UTF converters, ConverterInfo, ...), 43,705 the standard library's code
specialized for them, metadata and strings.

**The split.** Move the forms of Unicode (UTF-8/16/32 and their byte orders, CESU-8, Latin-1, ASCII; `Converter.utf8`
and the other constants of them) out of the Converters core into a product of their own, which an app that uses them
lists (as `Converter.utf7` needs StatefulConverters). `Converter(named:)` opens one of them through a hook of the app's
data, as the converters with states (T11): the data tool writes the opener only for an app that links the product; the
alias table cut (T15) keeps their names only then. A UTF-8-only app lists the new product and pays nothing (measure:
`converter-utf8` not larger); `AllConverters` re-exports it too. The re-exports stay as they are (the user's choice:
C with A's imports). No code copied (the core's loop is shared). Also fix the per-type copy code above, whichever module
it ends in (the project's rule: read-only state as final classes with lets, per-call values as plain-number structs).

Measure: `Scripts/app-size.py converter-utf8 converter-1252 converter-iso2022jp converter-listed converter-utf7-names
converter-loop` (expected: windows-1252 and ISO-2022-JP apps −26 to −40 KB; keep only if the saving holds and the UTF-8
app is not larger); the converter rows of the benchmark (no row slower beyond noise; decision 190). Checks: the converter
and data tool tests, `Scripts/verify-icu4c.sh converters charsetdetection` (every count as committed), the overview
examples. The product's overview page and its `///` comments; DECISIONS.md (a follow-up of 211/213). No renaming
suggestions; the product's name is a working name for the user.

### T20. The machine forms of dates: ISO 8601 and RFC 9557 into the values (question 27, option A)

- Status: done (19:41): DateParsing and ZonedDateParsing (decision 227); +11 KB only in apps that read the forms; swift-foundation's Gregorian before 4717 BCE fixed
- From: the user, 2026-12-06 (decisions 218, 219: "go with your suggestions for all four ... add those to overnight")
- Estimate: about 1–2 h
- Where it stopped: —

**What.** `PlainDate(iso8601: "2025-01-05")`, `PlainTime(iso8601: "10:07:03.5")`, `PlainDateTime(iso8601: ...)` and
`ZonedDateTime(rfc9557: "2025-01-05T10:07:03+01:00[Europe/Berlin]")` (with `[u-ca=hebrew]` for a calendar), each a failable
initializer (nil for text that is not the form), as ICU4X's `Date::try_from_str` and the rest of `components/time/src/ixdtf.rs`
(port its syntax and its test cases; the offset against the zone's rules as ICU4X decides it, recorded). No locale data.
**Size:** decision 190's second part: an app that uses `PlainDate` and does not read these forms must not carry the reading
code. Measure a date app (`Scripts/app-size.py`) before and after; if it grows, put the initializers in a module of their own
(a working name, e.g. `DateParsing`, shared with T22), whose import adds them. Tests: ICU4X's ixdtf cases, round trips with
the values' own ISO form. `///` comments; DECISIONS.md under 219.

### T21. The number parsers: DecimalParser, PercentParser, CurrencyParser (question 27, option B)

- Status: done (20:33): NumberParsing and CurrencyParsing (decision 228); 442,169 of 448,101 texts as ICU4C, the rest explained; ▼ 1.0–1.44× ICU4C's time; +41/+72 KB only in parsing apps; 68 portable strict tests left (missing)
- From: the user, 2026-12-06 (decisions 218, 219)
- Estimate: about 4–6 h
- Where it stopped: —

**What.** A port of ICU4C's number parser in its **strict** mode (numparse_*.cpp, `NumberParserImpl`, `PARSE_MODE_STRICT` as
`setLenient(false)` gives it) on icu4s's number data: `DecimalParser` (grouping, signs, exponents, the digits of the
locale's numbering system and of others ICU4C reads), `PercentParser` (% and ‰ when the pattern has them; the value divided
as ICU4C does), `CurrencyParser` (an amount and its currency: the symbols and names of the currencies that the app's data
has, decision 219). Each made from the same settings as its formatter (`NumberOptions`, a skeleton, a pattern, a style:
the same initializers as `DecimalFormatter`, `PercentFormatter`, `CurrencyFormatter`), so that a parser reads what its
formatter writes; the result a `DecimalNumber` (and a currency code), with ICU4C's parse position (how far it read) where
the API needs it. Modules of their own (working names, e.g. `NumberParsing`, `CurrencyParsing`): an app that only formats
carries none of it (measure the number apps before and after: no growth). No code copied from the formatters: share the
symbols and patterns through package API (the project's rule).

**Checks.** Port ICU4C's waiting parse tests (the audit: numfmtst 34, numrgts 17, cnumtst 14, numbertest_parse 6, nmfmtrt 1,
currtest 1, static_unisets_test 2) and the parse rows of numberformattestspecification.txt (about 437), in strict mode; a test
that checks only lenient behaviour becomes "not applicable by design (decision 219)". A comparison with ICU4C 80 in
`Scripts/verify-icu4c.sh` (a component or a part of numbers): an oracle that parses with `setLenient(false)`, on the texts
that icu4s's formatters write in every locale (round trips) and on a set of texts that must fail; every difference
explained. Sizes of a parsing app and of the formatting apps (`Scripts/app-size.py`); speed of a parse against ICU4C
(`Tests/Benchmark`). Overview pages, `///` comments, the audit regenerated (the hand file edited, not rewritten: its
2026-12-06 lesson), DECISIONS.md under 219.

### T22. The date parsers: DateTimeParser and DatePatternParser (question 27, option C)

- Status: done (21:15): DatePatternParsing and DateTimeParsing (decision 229); 382,902 of 385,056 texts as ICU4C, the rest explained; as fast as ICU4C; +47/+51 KB only in parsing apps; zone names, week fields, numbers by rules not read yet
- From: the user, 2026-12-06 (decisions 218, 219)
- Estimate: about 5–8 h (after T20 and T21)
- Where it stopped: —

**What.** A port of ICU4C's `SimpleDateFormat::parse` and `subParse` in its **strict** mode (`setLenient(false)` and the 4
`UDAT_PARSE_*` leniencies off), on icu4s's date data: `DatePatternParser` (an explicit pattern and a locale, as
`DatePatternFormatter`) and `DateTimeParser` (the field set and locale of a `DateTimeFormatter`, reading the pattern that the
formatter writes). The answers of decision 219: an impossible date is an error (`overflow: .reject`); a 2-digit year only
with a reference the caller gives (a year or the window's start); the result is the value of the field set (`PlainDate`,
`PlainTime`, `PlainDateTime`, `ZonedDateTime`), and only field sets that have such a type (not `.yearMonth`, `.monthDay`);
zones: offsets always, names of the zones that the app's data has (generic names by metazone and region, as ICU4C's
TimeZoneFormat::parse). Every calendar of the formatters (eras, leap months). A module of its own (shared with T20 if T20
made one); an app that only formats carries none of it (measure).

**Checks.** Port ICU4C's waiting date parse tests (the audit: dtfmttst 33, dtfmrgts 22, cdtrgtst 7, cdattst 5, cdtdptst 3,
dtfmtrtts 2, miscdtfm 1, incaltst 1, tzfmttst 4) in strict mode; the lenient ones and those of lenient Calendar fields "not
applicable by design (decisions 102, 219)". A comparison with ICU4C 80 (strict): the texts that icu4s's formatters write
for the field sets and patterns of the date comparisons, in every locale and calendar (round trips), and texts that must
fail. Sizes, speed against ICU4C, overview pages, `///` comments, the audit (hand file edited), DECISIONS.md under 219.

### T23. Spelled-out numbers: SpelledOutNumberFormatter (question 27, decision 220)

- Status: done (22:46): 3,145,340 lines of every locale's public rule sets as ICU4C; 32 itrbnf tests ported; ▼ 1.24–1.34× ICU4C's time; a German spell-out app 211,035 B of code + 15,268 B of data; numbering-system app +31,132 B (decided alone); decision 230
- From: the user, 2026-12-06 ("B, formatting only for now", "add custom rules, take all suggestions, add to overnight")
- Estimate: about 4–7 h
- Where it stopped: done (dc5997d … db83e12). Left for the user: the cut by style (T25, proposed), the numbering-system
  apps' +31 KB (QUESTIONS.md, decided alone).

**What.** Decision 220, its six points. Extend RuleNumbers' engine (no second engine) with what spell-out needs that the
numbering systems did not: the plural substitution `$(cardinal,...)$` / `$(ordinal,...)$` (on Plurals), the rest of ICU4C's
rule syntax (rbnf.cpp, nfrs.cpp, nfrule.cpp, nfsubs.cpp: fraction rules, infinity and NaN, `>>>`, `%%` private sets, the
lenient-parse section read and ignored), `DecimalNumber` input beyond Int64 and Double, and RBNF's capitalization context.
The formatter: typed styles with gender and case, the fallback of point 1, nil for a style the locale lacks, the caller's
rules (throwing, hardened: limits on mutual calls and depth). Data: the spell-out rule sets in the data (a set of the kind
numbers or a kind of its own; measure both), cut by style and by the sets a style calls; the data tool's reading of the
styles in the code (literal styles: their sets; a style at run time: all public spell-out sets of the locales, with a note).
A product of its own: a number app that does not spell out carries none of it, and a numbering-system app (RuleNumbers)
not more than now (measure both).

**Checks.** Port ICU4C's waiting RBNF tests of formatting (the audit: itrbnf.cpp's format tests, with its 12 of caller rules;
cnumtst.c's spell-out cases; reldatefmttest.cpp's one); parsing ones "not built (decision 220)", durations "not applicable
(decision 208)". A comparison with ICU4C 80 in `Scripts/verify-icu4c.sh` (part of numbers): every public spell-out rule
set of every locale on a set of numbers (0–200, round and large numbers, negatives, fractions, Int64's ends) and on a monkey
of random numbers; every difference explained. Sizes (a spell-out app per style, a numbering-system app before and after),
speed against ICU4C (`Tests/Benchmark`), the overview page and `///` comments, the audit (the hand file edited, not
rewritten), DECISIONS.md under 220.

### T24. The converters' API (question 26, decisions 221–224)

- Status: done (23:14): decision 231; converter apps within ±0.7 KB (UTF-8 +554 B with the streaming types); converters and charsetdetection as committed
- From: the user, 2026-12-06 (decisions 221–224)
- Estimate: about 3–5 h (after T18, which splits the Unicode forms out of the core and removes the copy code)
- Where it stopped: —

**What.**
1. **Decision 221:** no data in the public API. `Converter(named:)` takes any name, alias or option as ICU4C's ucnv_open (the
   `swapLFNL:` form goes: ",swaplfnl" in the name); `Converter(ccsid:platform:)`; `Converter.availableNames`; the name
   functions static on `Converter`. The forms with data become `package`. The data tool's reading stays as T15 made it
   (check: `Scripts/check-example.sh`, the converter cases of `Scripts/app-size.py`).
2. **Decision 223:** `Converter` a final class of `let`s; `with(toUnicode:fromUnicode:substitute:substituteText:useFallback:)`
   gives a new converter sharing the tables. No `assignWithCopy for Converter` in an app (nm).
3. **Decision 222:** `Converter.Decoder` and `Converter.Encoder` (final classes): `decode`/`encode` of a piece, `finish()`,
   `pendingByteCount`/`pendingCount`; on the engine's `convert(_:flush:into:)`. Port D62's 2 tests of ccapitst.c
   (TestToUCountPending, TestFromUCountPending) and ICU4C's streaming cases; a test that splits every comparison input at
   each position and gets the same text as the whole.
4. **Decision 224:** measure what the offsets and `nextCodePoint` cost a converter app (the symbols and the offset tracking
   in the loops; `Scripts/app-size.py --map`). More than about 2 KB: find a way for the checks (TestSupport, icu4s-verify)
   to keep them while apps do not carry them; if none is clean, choose the best one alone (decided alone, QUESTIONS.md)
   and go on. No task stops for the user: a choice is made and recorded for the morning review.

**Checks.** The converter tests, `Scripts/verify-icu4c.sh converters charsetdetection` (every count as committed), the overview
examples and `///` comments (every call in the docs and examples changed), the sizes of the converter apps before and after
(decision 190: the API change adds nothing to an app that only decodes UTF-8 beyond the streaming types, measured), DECISIONS.md
under 221–224.

### T25. Spelled-out numbers: the data cut by style (decision 220, point 5)

- Status: done (17:23; 90e82ea9): decision 232; German cardinal app data 15,268 -> 9,135 bytes, Russian 77,564 -> 13,998 (content 273,307 -> 209,739); code unchanged; every style, gender and case in every locale with rules writes as with all of them; spellout comparison 3,145,340 the same
- From: proposed by T23, 2026-12-06; queued by the user 2026-12-07 ("queue it")
- Estimate: about 3–4 h

**What.** Today an app that spells out numbers gets all the spell-out and ordinal sets of its locales (de 8.4 KB, ru
68.6 KB). A style and the sets it calls are 6–65% of that (ru cardinal 4,165 bytes). The kind numbers/spellout with one
entry per rule set (a key per set name, a map of names in the data), the formatter assembling a style's sets at run
time, the data tool cutting by the styles the code names (`SpelledOutNumberFormatter(.ordinal, ...)`: its sets and the
sets they call; a style chosen at run time: all public sets, with a note), the Python reference cut the same
(byte-identical, cuts.json). **Checks.** The spellout comparison as now; sizes of a German and a Russian cardinal app
before and after; DataKit's tests.

### T26. The numbering-system apps back to their size before T23 (decision 190)

- Status: done (17:47): decision 233; the numbering-system app 403,928 -> 393,167 bytes (−10,761; not all the way to 372,796: the rest is the reader of the whole syntax and what the numbering systems run through too, listed by function in decision 233); spell-out apps +707; numbering rows about 4% slower, spell-out within noise; numbers and spellout comparisons as committed
- From: T23's decided-alone row (one engine, numbering-system apps +31,132 bytes); queued by the user 2026-12-07 ("queue it")
- Estimate: about 2–3 h (firmer after the first measurement)

**What.** T23 extended RuleNumbers for spell-out, and the apps that write algorithmic numbering systems (zh-u-nu-hant,
armn, roman) grew 372,796 -> 403,928 bytes (the engine 54,662 -> 85,256), though they use no spell-out. Measure what of
the growth only spell-out uses (the plural texts, fraction rule sets and numerators, Inf/NaN rules, the caller-rule
syntax and its errors, the Double path), move it out of RuleNumbers into SpelledOutNumbers behind hooks (one engine, no
copied logic), and report what growth is left and why, item by item. **Checks.** `Scripts/verify-icu4c.sh spellout` and
the numbering-system comparison as committed; the RuleNumbers, spell-out and numbering tests; sizes of the
numbering-system app and the German spell-out app before and after; the spell-out and numbering benchmarks within noise.

### T27. Calendar arithmetic: the differences from ICU4C's add, and incaltst's TestJapanese3860

- Status: done (17:58): decision 234; the component calendararithmetic (40,000 cases, 16 calendars: 39,850 the same, 150 of 3 kinds by design, none new in 6 other seeds), known-differences.md; TestJapanese3860 ported (strict part)
- From: question 29, closed 2026-12-07 (decision 102; PROGRESS D3); queued by the user 2026-12-07 ("queue T27")
- Estimate: about 1.5–2.5 h

**What.** (1) PROGRESS D3: measure where ICU4C's Calendar::add (field by field) and `PlainDate.added` (Temporal: years,
then months with the day constrained, then weeks and days, in one operation) give other dates, and where ICU4C's
fieldDifference and `until` give other durations: single-field adds against one duration, the end of a month, leap
months (Hebrew, Chinese, Dangi), leap days, the Japanese eras, negative durations. An oracle program on ICU4C
(`Verification/oracle/`) against icu4s on generated cases in each calendar; each kind of difference explained with an
example in `known-differences.md` (a section "Calendar arithmetic"; these are differences by design, decision 102, not
bugs). (2) incaltst.cpp TestJapanese3860: port its strict parsing parts on the date parsers of T22, its lenient parts
not applicable (decisions 102, 219); the audit row updated. **Checks.** The new comparison's counts in the report;
the ported test passes; the calendar and parsing tests; `Scripts/verify-icu4c.sh` for the components touched.

### T28. An ICU4X oracle for the three areas where ICU4X is the bar (question 31)

- Status: done (18:17): decision 235; component icu4x: arithmetic 40,000 the same; Chinese/Korean days 1645–2100 the same from 1921 (before: ICU4X's tables, known); DecimalNumber 50,000 the same after 2 fixes (multiplyPow10, rounding to 0); field sets 90.8% the same pattern or skeleton, the rest data; zone field sets and the far extrema not compared (QUESTIONS T28 rows)
- From: question 31 (PROGRESS A4); option A queued by the user 2026-12-07 ("yes, queue it as T28")
- Estimate: about 3–4 h

**What.** A small Rust crate in `Verification/oracle-icu4x/` (its own Cargo.toml; the ICU4X crates by path from
`~/Projects/dra8an/icu4x`, 2.4.0, which stays read only: no build output, no Cargo.lock written there). `CARGO_HOME`
and `--target-dir` under `work/` (ignored), so nothing is written to `~/.cargo`; the first build reads public crates
from crates.io. A script builds it (as the ICU4C oracle's). Three comparisons, each a component of
`Scripts/verify-icu4c.sh`, with `icu4s-verify` writing the same lines, the differences counted and each kind explained
in `known-differences.md`:
1. **arithmetic** (decision 102): seeded random dates and durations in all 17 calendars, `added` (constrain and reject)
   and `until` (each largest unit), with ICU4X's ranges; plus `check_ecma_extrema` for the Chinese and Korean
   calendars (open since A3, `icu4c-tests.md`).
2. **decimal** (decision 109): seeded random numbers through rounding at a position with each mode and increment,
   padding, trimming, the max position and the sign display, against fixed_decimal.
3. **field sets** (decision 108): the skeleton/pattern that ICU4X's DateTimeFormatter picks for each field set, length,
   alignment, year style and time precision in each locale, against the rules written again in `icu_field_sets.cpp`;
   if ICU4X's CLDR data makes the patterns differ, compare the skeleton ICU4X resolves (not the text) and say how much
   of the comparison is usable. If ICU4X agrees with the hand-written rules, say so; if it doesn't, the difference
   decides which side is fixed (ICU4X is the bar for the rules, ICU4C for the patterns and texts).
**Checks.** Each comparison's counts in the run's report; `Verification/icu4c-tests.md`'s ICU4X section updated
(extrema); the oracle's build reproducible from a clean `work/`.

### T29. Who named each public type and initializer label: a list for the user's review (no renames)

- Status: done (17:42): `Verification/public-names-audit.md`; 156 names of my own never put to the user (76 types, 80 initializers), 50 only mentioned in a decision about something else, 50 the same as ICU4X/ICU4C; the user chose or approved 16, named 9, approved 28 with a recommendation
  Corrected 2026-12-11: icu-swift had not been checked; 76 names come from it (own section); names of my own 116, not 156.
- From: the D4 review, 2026-12-10: `CodeNames` had been named alone in the run of 2026-11-17 and never asked (decision
  236); the user: "I am worried now that you made similar decisions and I didnt catch them", then "yes, queue it for
  tonight"
- Estimate: about 1–2 h

**What.** `Verification/public-names-audit.md`: one row for each public type (about 200, every module) and each public
initializer's labels, with:
1. the module and the name (for an initializer: the type and the full label list, `RegionDisplayNames(locale:options:)`);
2. **who named it**: the user (the decision number, and the user's words where DECISIONS.md or QUESTIONS.md quotes them),
   or **chosen alone** (the run or day, the commit that first has it: `git log -S`, through the renames, e.g. R2/R3
   dropped the ICU prefix; `Verification/public-api-h3.md` for the H3 labels). Where the records do not say, look in the
   session transcripts (read only) for the user's own
   message naming it; still unclear: "not recorded", never a guess;
3. the name of the same thing in ICU4C and in ICU4X (or "none").
Sorted: chosen alone and not recorded first, by module; then the user's. A count at the top (by module: the user's /
chosen alone / not recorded).

**Rules.** No renames and no name suggestions in the list or the summary (the user decides, one by one, in the daytime
review; "STOP BRINGING THAT RENAMING SUGGESTIONS"). No code changes. The 5 names kept with the ICU prefix for Foundation
clashes are listed as they are, with their decision.

**Checks.** Every public type of `swift package dump-symbol-graph` (or the docs coverage list) has a row; the counts add
up; each "the user" row has a decision number that says so.

### T30. swift-foundation PR 2515 (number formatting from CLDR data without ICU): a deep comparison with icu4s, and a review of the PR on its own

- Status: done (18:24): the report `~/Projects/dra8an/Docs/Swift-Foundation-PRs/PR-2515-number-formatting-2026-12-10.md`
  (with a README index); nothing of it committed (the user's rule); harness and raw results in /tmp/overnight-2026-12-10/pr2515/
- From: the user, 2026-12-10 17:10: "Compare that to what we did and give me an evaluation. It is different API so we may
  not compare apples to apples, but I still think there are part of code that can compare ... I want extremely deep
  analysys. You can also need to review that PR on its own for problems. Add that to overnight"
- Estimate: about 5–7 h (the longest task of the night: T29 first, then this; past 12 h it is parked as the rules say)

**The PR.** https://github.com/swiftlang/swift-foundation/pull/2515, "Format numbers with CLDR locale data without calling
ICU", open; head `69869e6950b7388dbdce9a0773f6fb35707997c6` when queued (2026-12-10 17:13; if the head moved, use the new
one and say which). 24 files, +11,123 −4,979: `NumberPatternFormatter.swift` (596 lines, new) for `IntegerFormatStyle`,
`FloatingPointFormatStyle` and `Decimal.FormatStyle`, built on `Decimal`; the CLDR number patterns parsed at build time
into symbol tables (`utils/number-pattern.swift`, `build-locale-number-data-impl.swift`, `LocaleNumberData.json/.swift`,
`LocaleNumberLookup.swift`); helpers in `Decimal`; behind the feature flag `foundation_number_format_feature_enabled`
(off) and `#if ICU`. The PR says: about 10.3 KB of data, 10%–150% faster; no compact, percent or currency styles yet.

**Getting it (read only, nothing outward).** Clone `https://github.com/swiftlang/swift-foundation` into
`/tmp/overnight-<date>/swift-foundation-pr2515` and fetch the PR's head there (`git fetch origin pull/2515/head`).
The clone in `~/Projects/dra8an/swift-foundation` stays untouched (no fetch: it would write there). No comments,
reviews or reactions on GitHub; no `@` mentions anywhere.

**1. The review of the PR on its own** (read every changed line: the code, the data scripts, the data, the tests):
correctness of each step against CLDR's and ICU's rules (pattern parsing, primary/secondary grouping, minimum grouping
digits, the symbols and the numbering systems, -u-nu, prefixes and suffixes, negative patterns, signs and sign display,
rounding modes and increments, significant and fraction digits, scale, precision when a `Double` or a large integer goes
through `Decimal` (38 digits; `Int64.min`, `UInt64.max`, subnormals, 0.1 + 0.2, shortest round trip), NaN, infinity,
negative zero), locale fallback and aliases, the data build (what the scripts drop or get wrong, how the JSON grew by
8,871 lines, the `LocaleIDData` change), thread safety and `Sendable`, allocations and speed in the hot path, the
feature flag and `#if ICU` guards, Linux/Windows/CMake, test coverage (what the 50 lines of tests miss), API and
behaviour changes for current users with the flag on. Each finding: file and line, what is wrong, a reproducing input
and its output against what ICU gives; severity. Proven by running it where possible (below), not only by reading.

**2. Differential testing, measured.** Build the PR with the flag on, in release. A harness (its code and
its build in `/tmp/overnight-<date>/pr2515/`, in no repository) formats seeded random inputs (integers of every
size, doubles from the full range and near rounding edges, `Decimal`s) with each option the new path supports, in every
locale the PR's data has, 4 ways: the PR's new path, the PR's ICU path (the same build, flag off or the ICU formatter
directly), icu4s (the formatter with the same options: `DecimalFormatter` / `NumberOptionsFormatter`), and ICU4C 80
(`experiments/02-icu4c-manifest/work`, the oracle). Count same / different for each pair; classify every kind of
difference by cause (the PR's bug, icu4s's bug, CLDR version of each side's data, ICU's behaviour, a deliberate
difference) with an example each. A difference that is an icu4s bug: written up in the report
with its input, not fixed tonight (the user decides). An ICU4C bug found: the usual write-up in `Docs/ICU4C-bugs`.

**3. Side by side, the parts that compare** (the APIs differ, the work inside does not): the data (format, what is
precomputed, bytes for all locales and for one, how a locale and its numbering system are found), pattern handling
(build time against icu4s's), rounding and digits (`Decimal` against icu4s's `DecimalNumber`), grouping, the sign and
affixes, the conversion of `Double` and integers, the numbering systems, the hot path (allocations, copies, String
building). For each: what each side does, which is right where they differ, which is smaller and faster, and what one
could take from the other.

**4. Size and speed, measured on this machine** (decision 190's way of measuring: stripped release, content):
an app formatting integers and doubles in one locale with the PR's new path, with its ICU path, and with icu4s
(`Scripts/bench-numbers.py`'s apps); the data bytes of each for 1 locale and for all. Speed: the PR's own benchmark
(`Benchmarks/.../BenchmarkNumberFormat.swift`) and the same cases in icu4s's benchmark (creation and per-format time),
the same inputs, best of 5; reported with ▲ N× faster / ▼ N× slower.

**Rules.** The user, 2026-12-10 17:16: "give me a report, dont commit or push into repo". The result is the report
only: nothing of this task is committed or pushed anywhere (not icu4s, not swift-foundation, not the PR's clone in
`/tmp`), and no change to icu4s's code. Only this queue's status lines in `OVERNIGHT.md` are committed, as for every task. If the
PR does not build or the flag cannot be turned on, say why, review by reading, and still do parts 3 and 4 as far as
possible.

**The report.** `~/Projects/dra8an/Docs/Swift-Foundation-PRs/PR-2515-number-formatting-2026-12-10.md` (a new folder, with
a README index as the other bug folders): an evaluation on top (one page: how good the PR is, its main problems, how it
compares with icu4s, what each could take from the other), then the review findings by severity, then the measured
comparison tables (same/different counts with the classified kinds, size, speed), then the side-by-side of part 3. A
pointer to it and the summary numbers in the morning summary; the harness's code and raw results stay in
`/tmp/overnight-<date>/pr2515/` (named in the report).

### T33. The Hebrew calendar with the algorithm of benjoffe/fast-world-calendars; the repo's other algorithms for icu4s

- Status: done (17:50): b99bd025 (the port), dcfeb1ea and the commit after it (the report `Verification/benchmarks/hebrew-fast.md`).
  Equal to the old code on all 730,000,001 days of the valid range, to ICU4C 80 on 28.2M days; ▲ 1.35–1.80× day → date,
  ▲ 1.08–1.40× back, ▲ 5.2× vs ICU4C; apps −1.8 KB. The system ICU 78.1 has the blog's 2 bugs; icu4s never had them. The
  repo's Gregorian, time and weekday algorithms measured: not worth porting (under 1% of a date format).
- From: the user, 2026-12-11: "there is a faster implementation for hebrew calendar. IT is in this github repo
  https://github.com/benjoffe/fast-world-calendars/tree/main ... Specifically here .../hebrew ... that's all CPP, so
  evaluate if this algirithm works for our Swift implementation. If so, just go, implement, test and benchmark our old
  implementation vs this new vs ICU. ... Also, browse that repo to see if any other calendar can benefit in speed. So,
  investigate and report". License: MIT, usable (the user asked; answered). Where: "In icu4s directly" (decision 241, an
  exception to decision 104).
- Estimate: the Hebrew part about 3–5 h; the survey of the other algorithms about 1–2 h, and any port it finds worth it
  about 1–2 h each (timeboxed)

**Getting it (read only).** `git clone https://github.com/benjoffe/fast-world-calendars /tmp/overnight-<date>/fast-world-calendars`;
note the commit. Its blog posts (benjoffe.com) for the reasoning. Nothing posted anywhere.

**1. Evaluate.** Read `hebrew/` (README, `algorithms/`, the tests and benchmarks): which variants exist, which is fastest
in the repo's own benchmark (build it with CMake in /tmp if it builds without trouble; it fetches Google Benchmark), the
range of years each is exact for, its integer widths (does it need 128-bit arithmetic: `util/_portable_int128.hpp`),
its month numbering against icu4s's (civil order, Tishrei = 1; the leap month codes M05L, and Adar II as known in
`Verification/known-differences.md`). Write in the report whether it fits Swift as it is, and how.

**2. Implement in icu4s** (decision 241). Today `Hebrew` (`Sources/CalendarEngines/CalendarComplex/Hebrew.swift`) runs on
`Upstream/HebrewArithmetic.swift`, the user's swift-foundation code that `Scripts/sync-calendars.py` writes (not to be
edited by hand: leave that file as it is). Put the port in a new file of its own (header: "Ported from
benjoffe/fast-world-calendars, hebrew/... at <commit>", "Copyright (c) 2026 Ben Joffe", and the MIT permission notice) and
make `Hebrew` use it; find every other place in icu4s that converts Hebrew dates (date formatting's fields through
`Sources/Calendars`, the parsers, arithmetic) and move them to it too, so there is one Hebrew arithmetic, not two (no code
duplication). The upstream file stays only as the test oracle (internal: stripped from apps); `sync-calendars.py` keeps
writing it, with a note that `Hebrew` no longer runs on it (decision 241). No change of public API.

**Known ICU bugs to keep in mind (the user, 2026-12-11).** The author's blog (https://www.benjoffe.com/fast-hebrew-date): "This
is due to two bugs in the ICU library ... The bugs manifest only for dates over 80,000 years in the future, and for
negative years ... the library was documented as being accurate over ±5 million years. These bugs are now fixed in ICU,
and included in version 79.1, released 22 Oct 2026". So: read the blog's two cases (and the ICU tickets and commits it
names; the fix in the clone `~/Projects/dra8an/icu`, read only); test far years and negative years on purpose, not only
the usual range; ICU4C 80 (the comparison's build) has the fix, swift-foundation-icu (ICU 76.1) and the ICU in today's
OSes do not. Check whether each Hebrew implementation icu4s has or uses (the upstream swift-foundation code, ICU4X's
port in `Hebrew.swift`, the new port, `Sources/Calendars`) has either bug, and the range each is exact for. A bug in the
user's swift-foundation code is written up in `~/Projects/dra8an/Docs/Swift-Foundation-bugs/` (its branch's folder), as
the bug folders' rules say; one in ICU4X, if any, in the report. The benchmark compares like with like (the same years
for all, inside the range where all are right; the far years separately, labelled).

**3. Test.** The new against the old for every day of the range icu4s supports (both directions: day → year, month,
day and back), month lengths, leap years, months in a year, adding months; the existing tests (`swift test`); the
components of `Scripts/verify-icu4c.sh` that reach Hebrew (dates, calendars, calendararithmetic, icu4x): all as
committed.

**4. Benchmark** (a report in `Verification/benchmarks/hebrew-fast.md`): the old (upstream), the new, and ICU4C (its
Hebrew calendar called as a Swift app would: `ucal_setMillis` and `ucal_get` for the fields, `ucal_set` and
`ucal_getMillis` back) on the same inputs, both directions, release builds; factors as ▲ N× faster / ▼ N× slower;
the repo's own C++ numbers as context. Size (decision 190): `Scripts/app-size.py` for an app with Hebrew dates and for
one without, before and after: at least 5% faster per KB added; nothing added to apps without Hebrew. If the new one is
not faster in Swift, or not exact, it is not committed: the report says why.

**5. The rest of the repo.** For each of `gregorian/`, `weekday/`, `time/`, `easter/`: where icu4s does the same thing
(the Gregorian family's day ↔ year, month, day in every date; the weekday; hours, minutes and seconds of a moment in
date formatting; icu4s has no Easter), measure icu4s's code against the repo's algorithm on the same inputs, and where
it pays, port it the same way (one place, the MIT header, tests over the whole range, the ICU4C comparison, the size
rule). The Gregorian family's arithmetic is also upstream code (decision 104): the user's answer for this task was
"In icu4s directly" (the question named Hebrew and Gregorian); a Gregorian port is listed in "Decided alone" with its
numbers. The report has a table: algorithm, icu4s's place, before, after, ICU4C, kept or not and why.

### T31. Number formatting: take the speed-ups of swift-foundation PR 2515

- Status: done (18:38): 58348f8b, report `Verification/benchmarks/t31-number-writer.md`. One text of exact size in
  NumberWriter, the locale looked up once, Double digits by description; patterns parsed once not taken (3.5% of creating).
  Format ▲ 1.13–2.36× (PR's cases ▲ 1.23–2.26×, now faster than the PR everywhere), create ▲ 1.1–2.1×; number apps +3.6 KB;
  currency near decision 190's line (formatting ▲ 1.13× for +3.6 KB).
- From: the user, 2026-12-11, after T30's report: "lets take anything from them that can speed us up"
- Estimate: about 4–6 h

**What the PR does faster** (T30's report, section 4 and 3.5; `~/Projects/dra8an/Docs/Swift-Foundation-PRs/PR-2515-number-formatting-2026-12-10.md`;
the PR's code in `/tmp/overnight-2026-12-10/pr2515/swift-foundation`, `NumberPatternFormatter.swift`):
1. **One buffer of computed size.** It counts the UTF-8 bytes of the result first (digits, grouping separators, decimal
   separator, exponent, prefix and suffix), then writes them once into `String(unsafeUninitializedCapacity:)`. icu4s's
   `NumberWriter` (`Sources/Numbers/NumberWriter.swift`) appends a `String` per digit and per separator (`number += ...`
   in `pieces`, lines 156–190), then joins prefix, number and suffix (`assemble`, `withAffixes`). This is why the PR is
   ▲ 1.4–1.5× faster for significant digits and scientific notation. Do it in `NumberWriter` itself, so that every user
   of it gets it (decimal, skeleton, percent, currency, units, compact, ranges, messages): no second writer (no code
   duplication), and the per-call state as plain values (no per-type copy code).
2. **Patterns parsed once, not per formatter.** The PR parses CLDR's patterns at build time into prefix, suffix and
   grouping sizes with placeholders for the symbols. icu4s parses them when a formatter is made (2.7 µs for a decimal
   formatter, 5.3 µs for a skeleton formatter). First measure where those µs go; take the build-time form only if the
   data does not grow for apps (size first), else cache the parse per pattern, or leave it and report.
3. **Integers.** icu4s is already ▲ 1.25–1.3× faster there: keep it (check it after 1).
4. Anything else found in the PR's code that is faster for the same result (its `Double` digits, its rounding): measure,
   then take it or say why not.

**Rules.** Decision 190: a speed change keeps at least 5% per KB in the apps that use it and adds nothing to the apps that
don't (`Scripts/app-size.py` before and after). Output unchanged: `swift test`, `Scripts/verify-icu4c.sh` for numbers,
units, currencies, compact, ranges, messages (sample locales while working, the full run at the end of the queue).
Speed: `Scripts/bench-numbers.py` before and after, and the PR's own cases (T30's harness `bench2`), with the factors
against ICU4C and against the PR's new path (▲/▼). Each step committed when its checks pass.

### T32. Text joined from pieces elsewhere: find it, measure it, fix what pays

- Status: done (19:20): survey `Verification/benchmarks/joined-pieces.md`; fixed: number ranges ▲ 1.15× (4f3bef90), Greek upper
  case ▲ 1.62× (ec983625), transliteration ▲ 1.06–1.12× (d394020e); not kept: icuSimpleFormat (▲ 1.08–1.12× units but +1.2 KB
  in every app), dates (slower), withAffixes (no gain).
- From: the user, 2026-12-11: "can you try to find if we are doing the same error with joining pieces elsewhere?"
- Estimate: the survey about 1–2 h; the fixes timeboxed, about 1 h each, the slowest first

1. **Survey.** Every formatter's output path in `Sources/` (dates, intervals, relative dates, durations, lists, units,
   currencies, compact numbers, ranges, spelled-out numbers, plurals' digits, messages, person names, display names,
   case mapping, normalization, transliteration, converters, bidi, IDNA): where the result is built by `+=`, `append`,
   `joined()`, string interpolation or pieces glued after the fact, rather than written once into a buffer of known
   size. A table in `Verification/benchmarks/joined-pieces.md`: the place (file:line), what is joined, how often per
   call, and the measured cost (the component's benchmark, before).
2. **Fix** in the order of what it costs the user, with the same technique as T31 (shared, not copied), each measured
   (▲/▼ against before and against ICU4C) and checked for size (decision 190) and output (the component's comparison).
   A fix that does not pay is reverted and listed with its numbers.

### T34. The bidi skeleton's "mixed" test as ICU4C decides it (the difference of seed 64)

- Status: queued
- From: the user, 2026-12-18, on the run review of 2026-12-11 ("queue it for overnight"); the difference is in
  `Verification/known-differences.md`, "A trailing explicit embedding in the bidi skeleton's 'mixed' test"
- Estimate: about 2–3 h; timebox 5 h
- Where it stopped: —

**The difference.** The spoof checker's bidi skeleton (ICU4C's `uspoof_getBidiSkeleton`, which reorders with
`ubidi_writeReordered`) writes a line whose levels all have one parity as one run unless the line's direction is
UBIDI_MIXED. ICU4C decides that from the direction flags that `resolveExplicitLevels` recalculates (`bidi.cpp`): an LRE,
RLE, LRO, RLO or PDF adds only a BN flag; the side of an embedding counts only through the E (or O) flag of the next
normal character whose explicit level differs; a bracket that N0 resolved counts as its resolved direction. icu4s's
`Bidi.isMixedDirection` (`Sources/Bidi/Bidi.swift`) looks at the classes themselves and counts a trailing LRE as left to
right, so for `MONKEY_SEED=64`'s text (right to left, ending in an LRE) it calls the line mixed, reorders by runs, and
two combining marks come out in another order (1 of 80,000 lines).

1. Read ICU4C 80's `resolveExplicitLevels`, `getDirProps`, `checkExplicitLevels` and `directionFromFlags`, and every
   place the flags change after them (N0's bracket resolution, `ubidi_setLine`'s direction of a line). Write down which
   flags decide UBIDI_MIXED for a paragraph and for a line.
2. Keep in the resolver what the port needs (the explicit levels before W1–I2, and the classes N0 gave the brackets) —
   only as much as the flags need; or compute the flags in the resolver as ICU4C does and keep only them. Replace
   `isMixedDirection` with the port. No change to the levels or the order the resolver gives.
3. Checks: the Bidi tests and ICU4C's ported bidi tests; `Scripts/verify-icu4c.sh bidi spoof` as committed, except
   seed 64's line; the spoof monkey with `MONKEY_SEED=64` (the line now the same) and with seeds 51–66 again (no new
   difference); the earlier cases this test was made for (the FSI ended by a paragraph separator, 2026-12-03; the
   combining character at the start of a higher run, 2026-11-26) still the same as ICU4C.
4. Size: `Scripts/app-size.py` for a bidi app and a spoof app, before and after (decision 190: a correctness fix, but
   say the bytes; nothing added to apps without Bidi). Speed: the `bidi.*` and `spoof.*` benchmark rows, before and
   after.
5. Remove the entry from `known-differences.md` if the line is now the same; a row in the morning summary either way.
   If the port cannot be made exact within the timebox: park it with what was found.

### T35. The pattern filler out of Core, then its faster version where it pays

- Status: queued
- From: the user, 2026-12-18, on the run review of 2026-12-11 (T32's `icuSimpleFormat`, option C: "C, queue it for
  overnight")
- Estimate: about 1–2 h; timebox 4 h
- Where it stopped: —

**Why.** `icuSimpleFormat` (`Sources/Core/SimpleFormat.swift`, the `{0} {1}` filler) is package code in Core, so every
app carries it, even one that fills no pattern. T32's faster version (the text measured, then written once; overloads
for 1 and 2 values, no array) made units ▲ 1.08–1.12×, zone locations ▲ 1.04–1.11× and short zone names ▲ 1.03–1.06×
faster, but added 1.2 KB to every app (the reference app 57,682 → 58,892), so decision 190 ruled it out
(`Verification/benchmarks/joined-pieces.md`, "The fixes").

1. **Move it out of Core**, as `PluralDigits` was (decision 199): a package-only module with the filler, which the
   modules that fill patterns depend on (today: Numbers, DatePatterns, Units, NumberRanges, TimeZoneNames, Lists,
   LocaleNames, RelativeDates, RelativeDateStyles, DateIntervals; check with `grep -rl icuSimpleFormat Sources`).
   The module's name is the user's (public names rule; a package-only module is not public API, but say the name in the
   morning summary). No change of output. Size before and after (`Scripts/app-size.py`, all cases): the apps that fill
   no pattern (the reference app, collation, segmentation, bidi, normalization, ...) should get smaller; the others
   should not change.
2. **The faster version, in the new module** (T32's code: the same technique as T31, out of line once). Measure the
   size and speed of each group of apps that uses it (units, zones, number ranges, lists, relative dates, locale names,
   intervals, plain numbers and dates), and check decision 190 for each group: at least 5% per KB. If some groups pass
   and others do not, the change is kept only if it passes for every app that carries it; a case near the line goes to
   the user in the morning summary.
3. Checks: the tests of the modules that changed; `Scripts/verify-icu4c.sh` for numbers, units, dates, zones, lists,
   names and messageformat as committed. The known difference "The simple formatter in the core"
   (`known-differences.md`) still holds or is updated.

## Fallback (when the queue is empty and the run's window is not over)

In order; each item is small, committed on its own, and can stop at any point.

1. ~~The FNV-1a hash written 7 times~~ (done before: one `TableReader.fnv1a` in Core). Its 28-bit fold, 2 lines in 3
   places (DisplayNames, TableConverters, DataKit), stays: shared in Core it cost every app +28 bytes, and a converter
   app +1 KB (2026-12-02 01:20, measured and reverted; `@_alwaysEmitIntoClient` does not work on a package function).
2. The random comparisons ("monkeys") of `Scripts/verify-icu4c.sh` with new seeds (`MONKEY_SEED`), one component at a
   time; each new difference fixed (with a test) or recorded in `known-differences.md`.
3. More ported tests: ICU4X's test data for the components (`~/Projects/dra8an/icu4x`), and CLDR's test data.
4. The benchmark (`Tests/Benchmark/run.sh`) and the speed work on the rows over 1.5× ICU4C, under decision 190.
5. Documentation: the overview pages and their examples (`Scripts/check-doc-examples.py`).

## Morning summary

**The run from 2026-12-11 17:02 to 2026-12-12 09:44** (the queue T33, T31, T32, the final checks and the fallback list done;
the run log has the details).

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T33 the Hebrew calendar on fast-world-calendars | done | `Verification/benchmarks/hebrew-fast.md`. The port is exact: the same as the old code (your swift-foundation) on all 730,000,001 days of the valid range, the same as ICU4C 80 on 28.2M days up to ICU's year limit. Speed (ns, old → new, ICU4C): day → date 31.1 → 23.0 (▲ 1.35×; ICU4C 119.0, ▲ 5.2×), back 52.2 → 48.5 (▲ 1.08×; ICU4C 90.8), far days 51.8 → 28.8 (▲ 1.80×); a Hebrew date format 328 → 281 ns (▲ 1.17×). Size: apps that link the engines −1.8 KB, others 0. The blog's 2 ICU bugs (ICU-23007): in macOS 27.2's ICU 78.1 (negative years; years from 88,369), not in ICU4C 80, and icu4s never had them. The repo's Gregorian (▲ 2× on 3 ns), time and weekday code: not worth porting (under 1% of a date format) | b99bd025, dcfeb1ea, fba81850 |
| T31 the PR's number speed-ups | done | `Verification/benchmarks/t31-number-writer.md`. NumberWriter writes a number once into a text of its exact size; the locale looked up once per formatter; a Double's digits by `description`. The PR's cases ▲ 1.23–2.26× (3 significant digits 431 → 213 ns, scientific 341 → 198, Int 200 → 147): faster than the PR's new path in all of them. The corpora's rows: decimal and percent ▲ 1.13–1.28× (now ▲ 1.5–1.6× faster than ICU4C), currency ▲ 1.12–1.15×, skeleton ▲ 1.07–1.16× (still ▼ 1.17× vs ICU4C). Creating a formatter ▲ 1.1–2.1×. Number apps +3.6 KB of code; currency near decision 190's line. Patterns parsed at build time: not taken (3.5% of creating a formatter). `numbers`, `units`, `messageformat` as committed | 58348f8b |
| T32 text joined from pieces elsewhere | done | `Verification/benchmarks/joined-pieces.md`: every row ≥ 10% slower than ICU4C sampled alone (110 rows); the share in building text piece by piece, by function. Kept: number ranges ▲ 1.15× (now faster than ICU4C in de en ja; range apps +1,284 B), Greek upper case ▲ 1.62× (case apps +1,232 B), transliteration ▲ 1.06–1.12× (about +560 B). Not kept: `icuSimpleFormat` (units ▲ 1.08–1.12×, zones ▲ 1.03–1.11×, but +1.2 KB in every app: Core), dates (slower either way), the affixes in one buffer (no gain). Each with its ICU4C comparison as committed | 4f3bef90, ec983625, d394020e |
| Final checks | done | swift test: 1,069 + 242 + 34 tests pass; the full verify-icu4c.sh (19:22–20:15): all 27 components as committed | (no code change) |
| Fallback 4: the benchmark | done | `speed-icu4c.txt` refreshed after T31–T33: all 303 rows give ICU4C's outputs. The `names.locale` row was stale (it used "en_US", refused since decision 214: the library gave nil and the row looked 16× faster); fixed. Tried and not kept: ISO-2022-JP encoding (▲ 1.03× only: its cost is a converter state per call, a redesign). Case lowering pays 4 ns of 29 for the locale given per call (new API would fix it: for the user) | 77fde054 |
| Fallback 2: random seeds | done | `MONKEY_SEED` 51–66, the full verify-icu4c.sh each: all known kinds but **one new**: seed 64, the spoof bidi skeleton of a right-to-left text ending in an LRE (1 of 80,000 lines; icu4s's `isMixedDirection` counts a trailing LRE, ICU4C does not), recorded in known-differences.md, not fixed (needs the resolver's explicit levels and N0 results) | 59857304 |

**Decided alone** (rows in `QUESTIONS.md`, "Decided alone during the run"):
- T33: `Hebrew` refuses years beyond ±5,000,000 (the new arithmetic's 32-bit range; the valid range is ±1 million years).
- T33: the fast Gregorian algorithm not put into `PlainDate`'s engine (your swift-foundation code): ▲ 1.09× only, and a second algorithm beside Foundation's Julian path.

**For the user:**
- The new bidi-skeleton difference (seed 64): fix it as an overnight task (port ICU4C's direction flags, with the explicit levels and N0 results kept by the resolver)?
- Case mapping: a `CaseMapper` made for one locale (as ICU4C's UCaseMap) would save the locale's parsing on every call (4 ns of a 29 ns lowercase); new public API, so yours.
- T32: `icuSimpleFormat` written once into a text of exact size makes units ▲ 1.08–1.12× and zone names ▲ 1.03–1.11× faster but adds 1.2 KB to every app (Core's package code is in all of them, even an app that formats nothing). Not taken under decision 190; yours if you want it.
- T31, decision 190 near the line: the currency formatter gains ▲ 1.13× in formatting (▲ 1.49× in creating) for +3,572 bytes of code (3.7%/KB on formatting); the writer is shared by all number formatters, so it is kept for all. Revert or keep: yours.
- The fast Gregorian day → date (Ben Joffe, Boost licence) is 1.5 ns against 3.25 ns for Foundation's `_CalendarGregorian.yearMonthDayFromJulianDay`: something for swift-foundation itself, if you want it there.

**The user's answers, 2026-12-18 (decision 242):** seed 64 → T34; the one-locale `CaseMapper` not now; `icuSimpleFormat` → T35 (out of Core first); the currency case kept; the Gregorian note written in `Docs/Swift-Foundation-PRs`; the two choices made alone approved.

**The run from 2026-12-10 17:17 to 2026-12-11 03:53** (the queue T29, T30, the final checks and the fallback list done; the
run log has the details).

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T29 who named each public name | done | `Verification/public-names-audit.md`: 380 public names (234 types, 146 initializer label lists) and the 162 data C types; 327 chosen alone, 256 of them never put to the user: **156 names of my own** (76 types, 80 initializers; the first section, the one to review), 50 only mentioned in a decision about something else, 50 the same name as ICU4X or ICU4C; 34 H3 labels and 33 recorded as chosen alone; the user chose or approved 16 in a decision about the name, named 9, approved 28 with a recommendation; the 108 rows that a decision names read by hand; every ICU4C/ICU4X counterpart checked in the clones; no renames, no suggestions | (this commit) |
| T30 swift-foundation PR 2515 | done | report: `Docs/Swift-Foundation-PRs/PR-2515-number-formatting-2026-12-10.md`. 29M formats per side (5 random seeds, 4 edge sets), 4 ways (PR new path, PR ICU 76 path, ICU4C 80, icu4s), 1,000 locales: the formatting logic matches ICU everywhere but 2 small bugs ("0." for "." with zero integer digits; scale/increment wrong past 38 digits); attributes identical (182k); ▲ 1.1–2.1× faster than its ICU path, close to icu4s (PR ▲ 1.4× on significant digits and scientific, icu4s ▲ 1.3× on integers). High: the committed data is not public CLDR 48 (the PR's generator on public CLDR 48 gives 984 locales, not 1,071, and other values) and changes fr-CH (decimal ".") and syr ("1-"); no test runs the new path; compact returns a placeholder. 4 inputs where ICU is wrong and the PR right. 2 new ICU4C bugs written up (a scale dropped past 34 digits; an increment rounding down a magnitude gives 0 or a 10–1000× wrong value in scientific/compact — icu4s copies the second) | (no commit: the user's rule) |
| Final checks | done | swift test: 1,069 + 236 + 34 tests pass; the full verify-icu4c.sh (18:29–19:20): all 27 components as committed | (no code change) |
| Fallback: random seeds | done | `MONKEY_SEED` 41–50 with the full verify-icu4c.sh (one about 50 min each, 19:20–03:53): every difference a known kind (bidi: the mark after a paired bracket, the FSI ended by a paragraph separator, the angle-bracket synonym; usage: mixed units beyond 64 bits, floor below a power of ten; collation: numeric after an equal prefix, the lt dot above; ranges; unit/generic). No new kind, nothing fixed. One more example (ż + grave in `lt`) added to the ICU4C bug file `collation/Vietnamese-canonical-equivalents-sort-apart.md` | (no code change) |

Nothing parked. **Decided alone** (T29 in `QUESTIONS.md`, "Decided alone during the run"; T30 only here, as the user's
rule for T30 commits nothing of it):
- T29: who named a name is read from the records only (first commit, the user's typed messages, decisions); the 108 rows
  a decision names were read by hand (17 about the name, 29 approved with a recommendation, 62 only mentioned).
- T30: two test-only changes in the /tmp clone of swift-foundation (the flag from `T30_NEW_PATH`; one buffer slice in
  `UnlocalizedNumbers.swift` so that main builds with Swift 6.4.2); correctness in a debug build, speed in a release build
  with `-enable-testing` (the only way it links with 6.4.2); `printfScientific` left out of the cases (it is `package`).
- T30: the ICU4C bug found (a scale such as 0.5 dropped when the product needs more than 34 digits) is written up in
  `~/Projects/dra8an/Docs/ICU4C-bugs/numbers/` with a Jira draft and a program; **no row added to
  `Verification/known-differences.md`** (T30 commits nothing): for the user.

**After the run, in the daytime: first the review of this run, then continue the T29 names review at batch 2** (QUESTIONS.md,
"Open", first paragraph; `Verification/public-names-audit.md`, "The review with the user").

**For the user to decide:**
- T29: the names of my own never put to you (`Verification/public-names-audit.md`, first section), one by one: 116 after
  the correction of 2026-12-11 (the first version said 156; 76 names, 40 of them in the first section, come from your icu-swift).
- T30: whether to send the PR's author any of the report (nothing was posted), and whether to add the ICU4C bug's row to
  `known-differences.md` and file its Jira report.
- T30 found a second new ICU4C bug that **icu4s copies**: with an increment such as 0.3, scientific, engineering and compact
  notation show 0 or a 10×–1000× wrong value when rounding goes down a magnitude (`precision-increment/0.3 scientific`: 1 →
  "0.0E1"; `compact-short precision-increment/0.3`: 1,000,000 → "0.9K"). icu4s's rule is not to copy ICU4C bugs: a fix (in
  icu4s's port of `chooseMultiplierAndApply`) is for the user to queue. Written up in `Docs/ICU4C-bugs/numbers/`.
- T30, for icu4s (no action taken): the PR is ▲ 1.4–1.5× faster than icu4s's `NumberOptionsFormatter` for significant
  digits and scientific notation (it writes into one buffer of computed size) and parses patterns at build time (icu4s:
  5.3 µs to make a skeleton formatter); icu4s is ▲ 1.25–1.3× faster for integers. Possible overnight work later.

**The run from 2026-12-07 17:03 to 19:30** (the queue T25–T28 and the final checks done; the run log below has the details).

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T25 spell-out data cut by style | done | the data tool ships only the rule sets of the styles the code names (and those they call); German cardinal app: data 15,268 -> 9,135 bytes; Russian: 77,564 -> 13,998 (content 273,307 -> 209,739); code unchanged; every style, gender and case of CLDR in every locale writes 47 numbers as with all the rules; spellout comparison 3,145,340 lines the same | 90e82ea9 |
| T26 numbering-system apps back to their size | done | the spell-out-only parts of RuleNumbers (plural texts, fraction rule sets, String entry points) moved to SpelledOutNumbers: numbering-system app 403,928 -> 393,167 bytes (−10,761; the remaining +20 KB listed by function, decision 233); spell-out apps +707; numbering rows ▼ 1.55–1.60× ICU4C (before 1.50–1.54×), spell-out within noise; numbers and spellout comparisons as committed | b7477d3a |
| T27 ICU4C's add against Temporal's | done | new component calendararithmetic: 40,000 adds and differences in 16 calendars, 39,850 the same as ICU4C, 150 different by design in 3 kinds (day constrained once 11, month counted at a month's end 19, leap months of Chinese/Korean/Hebrew 120), none new in 6 other seeds (240,000 cases); in known-differences.md; incaltst TestJapanese3860 ported (strict part) | 70dafeda, dc4679ce |
| T28 an ICU4X oracle | done | Verification/oracle-icu4x + component icu4x (18 s): arithmetic 40,000 the same as ICU4X; Chinese/Korean days 1645–2100 the same from 1921 (63,334 before: ICU4X's published tables, known); DecimalNumber 50,000 random the same after 2 fixes it found (multiplyPow10 moves the shown zeros, a rounding to 0 keeps them; numbers comparison with ICU4C unchanged); field-set patterns in every locale: 54.5% same pattern, 36.3% same skeleton, 9.2% data (widths, hour cycles, era width) and no rule difference; far Chinese/Korean extrema still trap (decision 107), none in years −5000..10000 | 48107fc5 |

| Final checks | done | swift test: 1,069 + 236 + 34 tests pass; the full verify-icu4c.sh (18:20–19:09): all 27 components as committed, with the 2 new ones (calendararithmetic, icu4x); docs coverage 3,134 of 3,134; 64 overview examples; the example apps as committed after removing T28's pattern accessor (+400 bytes in apps with field sets, found by them) | 2094db7c |

Nothing parked. **Decided alone** (rows T25–T28 in `QUESTIONS.md`, "Decided alone during the run"); those with the most
weight:
- T25: the cut rewrites each locale's rule text (only the sets the styles reach) instead of a key per rule set: no
  change in the library or the apps' code. A style, gender or case chosen at run time ships all the sets, unless
  `icu-data.json` lists them (`"spellout-style"`).
- T26: the numbering-system app is 393,167 bytes, not back to 372,796: what only spell-out uses moved (−10,761); the
  rest is the reader of ICU4C's whole syntax and the step budget, patterns and Double path that the numbering systems run
  through too (by function in decision 233). The spell-out apps pay +707 bytes and the numbering rows are about 4%
  slower (▼ 1.55–1.60× ICU4C).
- T28: DecimalNumber changed twice to match ICU4X (found by the oracle): `multiplyPow10` moves the shown zeros before
  the number (0.5 × 10² is now "050"), and a rounding to 0 keeps the zeros where the number had digits. The number
  comparison with ICU4C is unchanged.
- T28: the field sets are compared with ICU4X by the skeleton of the patterns (each side has its own data); the 10
  field sets with a zone are not compared yet.

**Found, for later** (not questions yet):
- Patterns with the week year "Y" (d MMMM Y G, EEEE) in 18 locales (de, gd, ki, ksh, pt, sc and their regions), for
  some year-month(-day) field sets: ICU4C gives the same (its data); worth a look at CLDR's data.
  Review (2026-12-09): CLDR's data (`Y` where the skeleton has `y`; CheckDates reads `Y` as `y`); the user: A, written
  up as a CLDR bug with a Jira draft (`Docs/CLDR-bugs/`), icu4s stays as ICU4C.
- The Chinese and Korean calendars trap on single days far from the present (decision 107's assert), not only at the
  ends of ECMAScript's range: as near as 10,000,000 days inside it (about the year 248,000); none in −5000 to 10000.
  Review (2026-12-09): a release build trapped too (`fromRataDie`'s force unwrap); fixed (decision 107, amended).
- `Verification/icu4c-tests.md`'s table of statuses is older than the audit (it predates T19–T24: "missing 0" there,
  149 in the audit).
  Review (2026-12-09): refreshed from the audit of 2026-12-07 (the user: "refresh it"); the 149 missing tests not queued.

**For the user to decide:**
1. T26: keep the numbering-system apps at +20 KB over before T23 (the shared reader and budget), or look for another cut.
   **The user, 2026-12-09: A, kept.**
2. The zone field sets against ICU4X (the oracle's next step), and the far-day traps of the Chinese calendar.
   **The user, 2026-12-09: A for both, done in the day: the traps fixed (decision 107, amended); the zoned field sets
   compared (decision 235, added: no difference of the rules; the zone texts differ by each side's data).**

### The run of 2026-12-06 15:54 to 2026-12-07 00:18 (reviewed with the user on 2026-12-07)

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T24 converters' API | done | Converter(named:) for any name, name functions static, no data in the public API (decision 221); Converter a final class with with(...) (223); Decoder/Encoder for text in pieces, 20 converters split at every position as the whole, 2 ccapitst tests (222); nextCodePoint and checked setters out of apps (224); UTF-8 app +554 B, 1252 +661, ISO-2022-JP −597; no copy code; comparisons as committed | 099d464 … 87c6368 |
| T23 spelled-out numbers | done | SpelledOutNumberFormatter (SpelledOutNumbers): a German spell-out app 211,035 B of code + 15,268 B of data; DecimalNumber through SpelledOutDecimalNumbers (−84.5 KB for apps without it); numbering-system apps +31,132 B (one engine, decided alone); 3,145,340 lines of every locale's public rule sets the same as ICU4C (known: the smallest Int64, ICU4C's rbnf locale tree); 32 itrbnf tests ported, 130,000 fuzzed caller rules; speed ▼ 1.24–1.34× (en 555 ns, ICU4C 445; the first version ▼ 6.4×); an ICU4C hang written up (pl, 1.000000000001); the cut by style proposed as T25 | dc5997d … db83e12 |
| T22 date parsers | done | DatePatternParser (+47,048 B in a date app), DateTimeParser (+51,470 B); formatting apps −180 B; 382,902 of 385,056 texts as ICU4C (the rest explained, 2 ICU4C bugs written up); speed even with ICU4C (en 1,365 ns, ICU4C 1,368); zone names, week fields, numbers by rules not read yet | 64e00a3 … ea23a4c |
| T21 number parsers | done | DecimalParser, PercentParser (+41,300 B in a decimal app), CurrencyParser (+71,838 B); formatting apps +24 B; 442,169 of 448,101 texts as ICU4C (the rest explained, 2 ICU4C bugs written up); speed ▼ 1.0–1.44× (en decimal 367 ns, ICU4C 316); 89 strict spec cases + 5 tests ported, 68 strict tests left | f194567 … b1fc81e, this commit |
| T20 ISO 8601 / RFC 9557 into the date values | done | DateParsing (+11,050 B in a plain-date app that reads them), ZonedDateParsing (+12,149 B); apps without them +4 B; ICU4X ixdtf cases pass; found and fixed a swift-foundation Gregorian bug before 4717 BCE | df44cc6, this commit |
| T18 Unicode forms out of the Converters core | done | a windows-1252 or ISO-2022-JP app −30.5 to −30.8 KB of code, a UTF-8 app −6.2 KB; converters and charsetdetection as committed; speed within noise | 7b165db, 3bd4eaa |
| T17 zone names as a product | done | date apps without zone names −20.3 to −20.8 KB; with TimeZoneNames +2.3 KB and short names ▲ 1.39–1.47× faster (one-slot cache), long names and locations ▲ 1.11–1.14×; no copy code | a1dfa80, 2977d4c, 01abfe9 |
| T19 full comparison with ICU4C | done | 22 components, 50 min: all as committed but by design (keyword identifiers 5,005, usage 5,988; names +145,451 differences on 75 identifiers in ICU's form, decision 214) | |

The final checks (after the queue, 23:16–): the full `swift test`, 1,068 + 233 + 33 tests pass; the example apps and the
64 overview examples pass; docs coverage 3,134 of 3,134; the full `Scripts/verify-icu4c.sh` (23:27–00:16, 25 components with the new spellout): every component's file exactly as committed.

Nothing parked. **Decided alone** (40 rows in `QUESTIONS.md`, "Decided alone during the run", the lines T17–T24); the ones
with the most weight:
- T23: one rule engine for spell-out and the numbering systems, so the apps that write algorithmic numbering systems
  (zh-u-nu-hant, armn, roman) grow +31 KB (the alternative, hooks for the plural and fraction-set paths, is estimated −8 KB).
- T23: all of a locale's spell-out sets ship (ru 69 KB, de 8.4 KB); the cut by style is proposed as T25 (a style keeps
  6–65% of a locale's rules).
- T23: `DecimalNumber` input in a glue product, SpelledOutDecimalNumbers (−84.5 KB for a spell-out app without it).
- T24 (reversed in the review, 2026-12-07: properties, the attribute on the getter): `Converter.availableNames()`, `Converter.standards()`, `converter.ccsid()` are functions, not properties (a public
  property brings its data reading into every executable that links the module).
- T24: a converter name made at run time ships every table unless `icu-data.json` lists the converters (the one
  `Converter(named:)`); the offsets stay in the machines.

**For the user to decide:**
1. T25 (queued by the user 2026-12-07): the spell-out data cut by style, about 3–4 h; a Russian cardinal app would ship 4.2 KB of
   rules instead of 68.6 KB.
2. T23: the numbering-system apps' +31 KB from the shared engine: queued by the user 2026-12-07 as T26.
3. The rest of the decided-alone rows of T17–T24 in `QUESTIONS.md`.

### The run of 2026-12-02 18:33 to 2026-12-03 09:00 (reviewed with the user on 2026-12-04)

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T12 zone names, no cost to apps without zones | parked: needs the user | every date app carries 34.7 KB of zone code (12% of a date app), so no cache inside DatePatterns can be free; option A: zone names as a product behind a data hook (−20 to −30 KB in date apps without zone names, the cache free) | da06fc3 |
| T13 literal patterns without the run-time property code | done | pattern-literal 166,961 → 102,064 (−64,897), regex-set −64,889; pattern-runtime +3,050, translit-greek +2,938; speed within noise; unicodeset, translit, properties, spoof, idna, alphaindex all as committed; an app with run-time property patterns lists UnicodePropertySource (decided alone) | f1d48e4 |
| T14 the names of properties in a binary format | done | UnicodePropertyNames' code 19,351 → 9,124 bytes, data +3,725: property-names app −6,556, pattern-runtime −6,472, translit-greek −10,106; speed within noise; properties, unicodeset, translit all as committed | 19d319b |
| T15 only the converters an app names | done | windows-1252 app 5,441,649 → 265,133 bytes (data 5,194,028 → 17,638), ISO-2022-JP 5,571,697 → 483,421; a run-time name with `{"keys": {"converter": [...]}}`: 256,773 (data 9,118); every TableConverters app −132 bytes; converters and charsetdetection all as committed | d96a126, 0b4eedc |
| T16 code review since 76f384c, then its findings | done | 7 findings, 3 important, all real and fixed: (1) a converter name built from a literal was read as that literal (the app would get no table); (2) UTF-7, SCSU, BOCU-1, ISCII by name with the names only got nil (since T11); (3) "He is a Ph.D" with ss=standard broke after "Ph." where ICU4C does not (checked against ICU4C 80); (4, 5) two configuration traps; (6) a new formatter state per call for relative date styles and DecimalNumbers (now numbers ▲ 2–7% faster, relative days ▲ 10–12%, +152 to +238 bytes); (7) a misplaced comment. Tests and the comparisons they touch as committed | 9d92395 |

After the queue (the fallback list):

| Work | Status | Numbers | Commit |
|---|---|---|---|
| Random comparisons with new seeds | done | seeds 20261211–20261223 (13 full rounds, 49 min each): every difference in a known kind but one (next row); the spoof checker's bidi skeleton shows the known bidi kind "a mark after a paired bracket" too (added to known-differences.md) | 3 commits of notes |
| Bidi skeleton: one run as ICU4C decides it | fixed | seed 20261218 found an identifier whose bidi skeleton differed: icu4s wrote a line whose levels have one parity as one run, ICU4C decides it by its flags (an empty FSI is an LRI: mixed); now as ICU4C; spoof with that seed 80,000 of 80,000 | 6d2045c |
| `MeasureUnit(identifier:)` in an app | fixed | the data tool did not see the call: the app got no units and every identifier was nil, with no note; now the default units of its regions and the note | fd33cb4 |
| Speed: ISO-2022-JP encode (3.5× ICU4C), units.identifier (1.9×) | looked at | ISO-2022-JP: half the time in characterJP; deciding the kind once gave nothing (reverted); units.identifier: per-name hash lookups, a trie would need a new data format: both left | — |

The final checks, again after the fallback's two fixes (05:19–06:12): the full `swift test`, 987 + 211 + 31 tests pass;
the full `Scripts/verify-icu4c.sh` (default seed): every file exactly as committed. (The first, after the queue, 20:48–21:37,
also passed.)

**Decided alone** (rows in `QUESTIONS.md`, "Decided alone during the overnight run of 2026-12-02"):
- T12 parked, not done: no zone-name cache inside DatePatterns can be free for apps without zones (see 1 below).
- T13: an app that makes UnicodeSet patterns with property queries at run time now lists the product
  UnicodePropertySource (as an app with dictionaries lists SegmentationDictionaries); without it such a query is an error
  that names the product, and the data tool notes it. Run-time pattern and transliteration apps +3 KB.
- T15: the configuration key is `"converter"` (TableConverters' page had already promised it under that name).
- T16: all 7 findings acted on; for 6 (a new formatter state per call) the setting is a parameter now, and a formatter
  with a conversion of units keeps its copy.
- Fallback: an app that reads units with `MeasureUnit(identifier:)` gets the default units of its regions and the data
  tool's note, as an app with a formatter of `unitIdentifier:` (it got none, and every identifier was nil).
- Fallback: the bidi skeleton writes a line as one run only when ICU4C's flags say so (not only by its levels): ICU4C's
  rule, ported (BidiText.isMixedDirection).

**For the user to decide:**
1. T12: the names of zones in a product of their own behind a data hook (A: date apps without zone names −20 to −30 KB,
   and the zone-name cache at no cost to them; an app that shows zone names lists one more product), or leave it (B).
   Every date app carries 34.7 KB of zone code today. The report's T12 section. **The user, 2026-12-04: A, for a next
   night (T17).**
2. T13: the visible change above (run-time property patterns need the product UnicodePropertySource): keep it, or keep
   the property code in every set app (64.9 KB in an app with literal patterns only). **The user, 2026-12-04: keep.**
3. Item 11 of the review (set aside on 12-02): the converter split as it is, and its re-exports (unchanged tonight;
   T15 dealt with the data, not the split). **The user, 2026-12-04: C, for a next night (T18): the forms of
   Unicode out of the Converters core; the re-exports kept.**

### The run of 2026-12-01 17:44 to 2026-12-02 09:00 (reviewed with the user on 2026-12-02)

| Task | Status | Numbers | Commit |
|---|---|---|---|
| T1 the early drops | done | the week steps: generic zone names at current dates ▲ about 8% faster, +348 bytes in date apps; the city of a zone was already redone on 11-28 | b390d07 |
| T2 NFC_QC in the trie | done | Hindi NFC −34% (now ▼ 1.05× slower than ICU4C), NFKC −34%, isNFC −36%; Korean decomposed −23%; StringPrep −11 to −14%; every normalization app smaller (−323 to −624 bytes), data −52 bytes | d6ebb49 |
| T3 the two formatters as final classes | done | intervals −19 to −25%, relative date styles −14 to −25%, units with a usage −9%; units app −17.5 KB of code, message apps −15.1 KB, interval −13.9 KB, relative −9.5 KB | 5abfe4a |
| T4 Core's code out of every app | done | the plural operands in a package-only module: apps without plurals −2,024 bytes, apps with plurals +182 to +198, plural selection 3–7% slower (1.5 ns); the UnicodeSet piece (52 bytes) stays | c76618e |
| T5 likely subtags at run time | done | opt-in (12.9 KB data + the product LikelySubtags); identifiers outside the data and root with keywords have ICU4C's week (the `rg` check 9,288 → 9,072); +640 bytes of code in every date app | ab64d43 |
| T6 step 1 dictionaries: Thai, Lao, Burmese, Khmer | done | words and lines as ICU4C (6,120 of 6,120 boundaries; rbbitst's 58 cases); transliteration 56 → 0; a dictionary ships with its language (Thai 126 KB); +2.1 KB of code in word, line and transliteration apps without one | dcc7ea1 |
| T6 step 2 dictionaries: Chinese, Japanese | done | words and lines as ICU4C (23,968 of 23,968 boundaries in 8 locales; rbbitst +43 word, +26 line); a product of its own, SegmentationDictionariesCJ; Thai app +1,172 bytes, apps without a dictionary 0; Japanese phrases (lw=phrase) not ported | 1c3b1ea |
| T7 no sentence break after abbreviations | done | 63,630 of 63,630 sentence lines as ICU4C (14 locales); rbbitst +5; product SentenceAbbreviations; +950 bytes in every segmentation app, +7.7 KB in an app that uses it | 3529682 |
| T8 title-casing a whole text | done | module Titlecasing, `TitlecaseMapper.titlecase(_:locale:)`; 0 bytes of code of its own; example as ICU4C | a88ad0a |
| T9 person names | done | CLDR 49's personNameTest 37,295 of 37,296; module PersonNames, kind names/person (28 KB); a person-name app 259 KB; property lookups ▲ 1.7–3× faster (reader moved into PropertyTables) | 868a44d |
| T10 durations | done | 142,964 of 144,000 as ICU4C's MeasureFormat in all locales (rest: 8 known locales); module Durations; +11.5 KB over a units app | 00f8dc5 |
| T11 converters in 3 products | done | converter comparison unchanged; code: UTF-8 app -235 KB, windows-1252 app -128 KB, ISO-2022-JP +2.7 KB; speed: ISO-2022-JP ▼ 1.1–1.2× slower, Big5 encode ▼ 1.25× slower, rest within noise | 2cf5e1a |

Comparisons with ICU4C after each task: nothing worse anywhere; better counts in dates (T5). The full checks after the queue (00:23–01:13): `swift test` 981 + 208 + 29 tests pass; `Scripts/verify-icu4c.sh` every count as before, plus the 3 new comparisons. The measured details: `Verification/benchmarks/overnight-2026-12-01-report.md`. One finding not from tonight's work: decision 209 (this afternoon) reaches message arguments too (156 lines per message check, all the 4-digit rule).

**After the queue** (the fallback list, 01:13 to 07:30):

| Work | Status | Numbers | Commit |
|---|---|---|---|
| CLDR's rbnf test data (11 numbering systems) | done | 1,209 of 1,232 as CLDR (23 known cases of the hand-written systems); found and fixed: Hebrew numerals 298, 304, 344, 698, 744 in the wrong order (years 5744, 5698) | a1de364 |
| CLDR's grapheme cluster tests | done | 221 of 221 texts of 6 Indic scripts | fee8833 |
| ICU4X's code point trie and UCharsTrie test data | done | 34 of 34 tries; 91 of 91 UCharsTrie entries; found and fixed: a 32-bit trie value is signed (cjdict's costs) | a0dd67e, 35fd184 |
| Speed of the dictionaries | done | Thai words 812.7 → 484.5 ns (▲ 1.68× faster; now ▼ 1.35× slower than ICU4C), Japanese 1416 → 733.8 (▲ 1.93×; ▼ 1.22×), Chinese 1283 → 645.3 (▲ 1.99×; ▼ 1.42×); Thai app −1.8 KB, Japanese app +1.9 KB | 0faacee, 3533133, 0d60907, ac8531e |
| Speed of zone names | reverted (the review, 2026-12-02: against decision 190's second part; T12 for a next run) | short names ▲ 1.37–1.46× faster (en 530.9 → 387.6 ns, now ▼ 1.28× slower than ICU4C), locations ▲ 1.14–1.18×; +3.6 KB in every date app | 8a5a056 |
| The whole benchmark again | done | 271 rows, all with ICU4C's outputs; 38 over 1.5× ICU4C's time (40 before), 134 at most its time | c23852f |
| Speed tried and reverted | — | NFC decomposition into one buffer (5–17% slower); message keywords by bytes (1–3%, noise); IDNA, case mapping, bidi reorder, sort keys looked at: no single waste | 36c67d9 |
| Overview examples | done | 50 of 50 build and print what they say (14 did not link: the hook products of a shared data target) | 3136182 |
| Seeded comparisons (6 full runs, seeds 20261202–20261207, and 3 short ones, 20261208–20261210) | done | every difference in a known kind but two: a new ICU4C bidi bug (an angle bracket paired twice with its synonym after a pair with no strong type; not copied, Jira draft #33, test `BidiTests.angleBracketSynonymAfterAnEmptyPair`) and a non-FCD random name in the alphaindex monkey (the generator now writes FCD, as the collation monkey's) | f083942, e326edf |
| Final checks (07:22–08:15) | done | the full `swift test`: 984 + 211 + 29 tests pass; the full `Scripts/verify-icu4c.sh` (default seed): every file exactly as committed | 79fb7b0 |

**For the user to decide** (rows in `QUESTIONS.md`, "Decided alone during the overnight run of 2026-12-01"):
1. Decision 209 in MessageFormat's number arguments ("1234,5" where ICU4C's MessageFormat writes "1 234,5"): kept. **The user, 2026-12-02: keep.**
2. T4: plural selection 1.5 ns slower for 2 KB less in apps without plurals: kept. **The user, 2026-12-02: keep.**
3. T5: +640 bytes of code in every date app for the opt-in likely regions: kept (near decision 190's line). **The user, 2026-12-02: keep.**
4. T6: +2.1 KB of code in every word, line and transliteration app for the hand-off to the dictionaries (the engine itself is behind a hook): kept. **The user, 2026-12-02: keep.**
5. T6 step 2: Chinese and Japanese as a second product (SegmentationDictionariesCJ, it needs NFKC); +1,172 bytes in Thai/Lao/Burmese/Khmer apps; Japanese phrase breaking (MlBreakEngine) not ported. **The user, 2026-12-02: keep.**
6. T7: the API `SentenceSegmenter(locale:breaksAfterAbbreviations:)` in a product SentenceAbbreviations; the lists from ICU4C's brkitr files; +950 bytes in every segmentation app. **The user, 2026-12-02: keep.**
7. T9: the person-name API (10 optional string fields, ICU4J's enums); 2 modifiers apply in the pattern's order. **The user, 2026-12-02: keep.**
8. T6 follow-up: dictionaries only for apps that link the products (an app with th or ja locales did not link without them). **The user, 2026-12-02: keep.**
9. T9: the Script reader in a module PropertyTables (also made property lookups 1.7–3× faster). **The user, 2026-12-02: set aside, to review after this list ("a good direction ... more space to improve": StringPrep and the other users of UnicodeProperties).**
10. T10: `Duration` keeps its name though Swift has a `Duration` too; its fields are Double. **The user, 2026-12-02: keep the name `Duration` and the Double fields (a renaming against clashes, if ever, separately at the end).**
11. T11: the API of the split (names in TableConverters, which re-exports Converters; umbrella AllConverters; stateful by name through a data hook) and its speed cost (ISO-2022-JP ▼ 1.1–1.2× slower, Big5 encode ▼ 1.25× slower). **The user, 2026-12-02: set aside, to review after this list (the code of Converters that a tables-only app carries; the re-exports).**
12. Fallback 3 (a fix, no choice): Hebrew numerals 298, 304, 344, 698, 744 reordered as CLDR and ICU4C (Hebrew years 5744, 5698 were wrong). **The user, 2026-12-02: keep.**
13. Hooks and several targets on one data target: a package whose targets share one data target but link different hook products does not link (found by the overview examples; the script links all hook products now). **The user, 2026-12-02: B: a rule, and a plain message from the data tool (to do).**
14. Zone names cached per formatter (short names ▲ 1.37×, +3.6 KB in every date app, also those whose patterns have no zone). **The user, 2026-12-02: C: reverted; T12 for a next run.**
15. The alphaindex monkey writes its random names as FCD (as the collation monkey; 4 of 400 committed names change; still 831,216 of 831,216). **The user, 2026-12-02: keep (known-differences.md now names the alphabetic index too).**

## Run log

(One line per event of the latest run: a task started or finished, a check, a decision made alone, a limit hit and the
resume, a job killed for its pace. Older runs' logs are in git history.)

- 17:03 run started (the user's /overnight). Pre-flight: tree clean, main 0 behind origin (178 ahead, not pushed), disk 1.6 TiB free, the ICU4C oracle build, work/cldr, work/cldr-production present; the release icu4s-verify is from 12-06 23:27 (rebuilt before the first comparison). caffeinate bgbfw1jwj, retry job 6be0c6b3. T25 started.
- 17:23 T25 done (90e82ea9, records): decision 232; ru cardinal data 77,564 -> 13,998 bytes, de 15,268 -> 9,135; spellout comparison the same; DataKit and spell-out tests pass. T26 started.
- 17:47 T26 done (decision 233): numbering-system app −10,761 bytes (393,167), spell-out apps +707; a first try without @inline(never) (−2,377 / +9,091) and an error enum (+751 / +2,375) measured and not kept; numbers and spellout comparisons as committed; speed rows twice. T27 started.
- 17:58 T27 done (decision 234): calendararithmetic 39,850 of 40,000 the same, 150 of 3 kinds by design; TestJapanese3860 ported. Noted for the summary: icu4c-tests.md's status table is older than the audit (it predates T19–T24). T28 started.
- 18:17 T28 done (decision 235): the ICU4X oracle; DecimalNumber fixed twice (found by it); field sets 90.8% same; numbers comparison as committed after the fixes. The queue is empty; the final checks start.
- 18:19 swift test: 1,069 + 236 + 34 tests pass. The full verify-icu4c.sh starts.
- 19:09 the full verify-icu4c.sh (18:20–19:09): all 27 components as committed (with calendararithmetic and icu4x). Docs coverage and the examples start.
- 19:29 docs coverage 3,134 of 3,134 (64 modules), 64 overview examples pass; the example apps found +400 bytes in the field-set app (T28's accessor DateTimeFormatter.pattern(secondsSince1970:) for the ICU4X comparison): the accessor removed, its pattern made in TestSupport (the same 101,000 patterns), the example apps again as committed (2,148,520 bytes).
- 19:30 the run ends: the queue and the final checks done, the morning summary current, the retry job cancelled, caffeinate stopped.
