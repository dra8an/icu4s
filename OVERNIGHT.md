# Overnight

The queue of work for unattended runs, read by the `/overnight` skill (`~/Projects/dra8an/.claude/skills/overnight/`),
which holds the rules of a run. Each task was decided by the user (its decision number is in "From"); work that needs a
user's decision of an hour or more is added here, not done while the user watches (CLAUDE.md). Tasks run top to bottom
unless a task says otherwise. Before 2026-12-01 this list was the "Overnight list" of `QUESTIONS.md`.

Statuses: **to do**, **running** (since when, expected end), **done** (commit), **parked** (why, and where it stopped).

## Now

No run in progress. The last run: 2026-12-01 17:44 to 2026-12-02 09:00 (the morning summary below).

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

- Status: waiting (for the next run)
- From: the review of 2026-12-02, item 14 (the user: "go with C")
- Estimate: about 1–2 h
- Where it stopped: —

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

- Status: waiting (for the next run)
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

- Status: waiting (for the next run)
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

- Status: waiting (for the next run); step 1 started on the branch `converter-data` (commit e7d7ada)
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

- Status: waiting (for the next run; the last task of the queue, after T12–T15)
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

**The run of 2026-12-01 17:44 to 09:00** (kept current during the run; the run log below has the details).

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

- 17:44 Run started (until 09:00). Pre-flight: git clean and equal to origin/main; disk 1.6 TB free; the oracle build, work/cldr, work/cldr-production and icu4s-verify present; /tmp leftovers of the day removed.
- 17:45 T1 started.
- 17:53 T1 done: the week steps under the final rules kept: generic names (v, vvvv) of all zones at 2024–2025 dates, 200 locales: best of 6, 2.55 → 2.34 s (about 8% faster, the same 511,200 texts); content +348 bytes in a date app (message-zone and interval cases; every date app has the zone code), about 23% per KB (decision 190). The zones comparison all as committed; the zone and date tests pass. The other early drop, the city of a zone, had been redone smaller on 11-28 (VVVV 1.2× faster, −812 bytes).
- 17:53 T2 started.
- 18:04 T2 done: NFC_QC=Maybe moved from a sorted list (searched for every code point from U+0300) into bit 31 of the canonical trie's value (the offset needs 12 bits: largest 3,523); the No ranges stay a list (looked up only for a code point that decomposes). Data: canonical 30,902 → 31,382 bytes, key 3 1,120 → 588: −52 bytes in all. Benchmark (best of 3, same hashes): Hindi NFC 120.5 → 79.3 ns (−34%; ▼ 1.05× ICU4C), NFKC −34% (▼ 1.30×), isNFC −36% (▼ 1.23×); Korean decomposed NFC/NFKC −23%; Vietnamese composed −16%, isNFC −21%; StringPrep ru −14%, ja −11%; IDNA −1 to −4%; English isNFC +0.7 ns (layout; that path does not reach the changed code). Size (content): nfc −323, nfc-check −543, idna −519, saslprep −624 bytes. The comparison of normalization, idna, stringprep, collation, translit as committed; the tests of those components and DataKit pass.
- 18:04 T3 started.
- 18:58 T3 done: `NumberOptionsFormatter` and `DatePatternFormatter` hold one reference to a final class of lets (`NumberOptionsState`, `DatePatternState`); the fields that the set-up changes (missing, unit patterns, the unit conversion, as-is, capitalization) are setters that make a new state, at set-up only; two fields that nothing set (the converted pattern and precision) are gone. Benchmark (101 rows, best of 3, same hashes): intervals −19 to −25%, relative date styles −14 to −25%, units with a usage −9%, the median +0.1%. Size (content): units app −17.5 KB (code), skeleton app −1.7 KB, message apps −15.1 KB, interval −13.9 KB, relative −9.5 KB; the small formatters unchanged; no copy code for the two types in the apps (nm). The comparison of numbers, units, dates, zones as committed; messageformat 156 lines more in each check: decision 209 reaching message arguments (not T3), all exactly the 4-digit rule — kept, a decided-alone row for the user. The number, unit, date, relative, message, interval tests pass.
- 18:58 T4 started.
- 19:16 T4 done. (1) The plural operands of digits (`PluralOperands.init(digits:...)` and its fast value, +176 and +48 bytes of the speed work, and the rest of that code) left Core for a package-only module `PluralDigits`, which Numbers and Plurals link: content (bytes) reference, list and idna apps −2,024; relative, unit-identifier, message +198, interval +182 (a module's own overhead; emitting the code into Numbers and Plurals instead cost +1,416 there, one copy in each: measured and dropped). Plural selection 3–7% slower (about 1.5 ns of 24; the call is no longer inlined); the other plural, relative, unit, number and message rows the same (median −0.4%). Kept: size first; a decided-alone row for the user. (2) The UnicodeSet piece (+52 bytes in every app): the `@usableFromInline` fields of Core's trie that let the run walk be compiled into UnicodeProperties; moving the walk out would export its four helpers from Core, more than 52 bytes in every app: kept, not measured further. The numbers comparison as committed; the plural, number, unit, relative, message, DataKit tests pass.
- 19:16 T5 started.
- 20:35 T5 done. ICU4C 80 checked first (ucal and udatpg): "und" and "root" differ in ICU4C (plain "und" in the oracle is root), root with keywords is en-Latn-US, an unknown language ("zz", "tlh") the world. CLDR's likely subtags (7,505 entries needed) as key 1 of regions/preferences, 12,917 bytes (pruning to regions with preferences of their own saves nothing: 7,409); both cuts leave it out unless the request asks (no request: kept, as "all"); the data tool writes "likely: on/off" into the manifest from `{"keys": {"likely-subtags": ["on"]}}`. The lookup is the product LikelySubtags (@_cdecl `icu4s_likely_region`), reached through `icu4s_likely_subtags_hook` that the app's data defines (as RuleNumbers): date apps +640 bytes of code (measured: first +3,952, then +1,862, +1,604, +1,284, +640). The 18 test identifiers all have ICU4C's week; the dates comparison: 5 counts better (the rg week 9,288 → 9,072), none worse; a new test (`weekOfTheLikelyRegion`), DataKit's reference cuts with and without the key (byte-identical), check-example, the overview page's example, the docs coverage (2,571 of 2,571).
- 20:35 T6 started.
- 21:15 T6 step 1 done. `Scripts/get-icu-dictionaries.sh` copies ICU4C's compiled dictionaries and exports the engines' sets (`DataBuild/tools/dictionary_sets_export.cpp`); the kind segmentation/dictionaries (code 55, an entry of th, lo, my, km: the pack +988 KB); ICU4C's BytesTrie, BytesDictionaryMatcher, PossibleWord and the 4 engines (Lao, Burmese, Khmer are one algorithm; Thai adds its suffixes and counts its span in code points) in the product SegmentationDictionaries behind `icu4s_dictionary_breaks_hook`; handleNext counts dictionary characters (fDictionaryCharCount) and a segment with some is divided as populateDictionary does (statuses as DictionaryCache::following). Checked: a new comparison (`Verification/segment_dictionary_texts.py`: 306 texts from ICU4C's test files and CLDR, en th lo km my) 6,120 of 6,120 as ICU4C, now in `Scripts/verify-icu4c.sh segmentation`; rbbitst's dictionary cases on (word 62 → 90, line 144 → 174, all pass); transliteration 56 → 0 (the break transliterator has the Thai dictionary); the tests of segmentation, transliteration, case mapping and DataKit; reference cuts of the kind; check-example; docs (2,576 of 2,576) and the overview example. Size: the engine inline cost +15.3 KB in every word app; behind the hook +2.1 KB (a decided-alone row); a Thai word app +150 KB (126 KB dictionary).
- 21:15 T6 step 2 started.
- 21:49 T6 step 2 done. ICU4C's cjdict (UCharsTrie with costs, 2.0 MB, key 2 of ja, zh, zh-Hant, yue, yue-Hans) and CjkBreakEngine with its NFKC step, in the product SegmentationDictionariesCJ (own product: it needs Normalization, +41 KB in a Thai app as one product); the engine of SegmentationDictionaries finds the Chinese and Japanese runs and calls it through the app's data hook, which also passes the NFKC tables (the data tool ships normalization and normalization/compat with a ja, zh or yue locale). Checked: the dictionary comparison now 749 texts in 8 locales, 23,968 of 23,968 as ICU4C (was 1 text off until the NFKC step: ﾍﾞ in 芽キャﾍﾞツ); rbbitst word 90 → 133, line 174 → 200, all pass, 33 Japanese phrase cases set aside; transliteration 46,996 and 303,200 lines the same; tests; reference cuts; check-example; docs 2,577 of 2,577. Size: word app without dictionary 0, Thai app +1,172 bytes, Japanese word app 2,219,894 bytes content. Note: the verify script was edited while it ran (a syntax error after its translit section, harmless); never edit it during a run.
- 21:49 T7 started.
- 22:23 T7 done. The kind segmentation/sentence/abbreviations (code 56: ICU4C's brkitr exceptions of de en es fr it pt ru, split as FilteredBreakIteratorBuilder does, 6 KB) and the product SentenceAbbreviations (`SentenceSegmenter(locale:breaksAfterAbbreviations:)`), which hands Segmentation a C check and a pointer to the lists. Checked: rbbitst sent 36 → 41 (the 5 ss=standard cases pass); a new comparison (`Verification/sentence_abbreviation_texts.py`, 4,545 texts, 13 locales with ss=standard and en without) 63,630 of 63,630 as ICU4C, now in `Scripts/verify-icu4c.sh segmentation`; the filter changes 409 en and 1,024 de texts, none in ja; tests; reference cuts; check-example; docs 2,587 of 2,587. Size: +7.5 KB in every segmentation app at first (all in Segmentation), then a product, a tuple and the shared boundary loop: +950 bytes; an app with it +7.7 KB over a sentence app.
- 22:23 T8 started.
- 22:34 T8 done. The module Titlecasing (CaseMapping + Segmentation, all @_alwaysEmitIntoClient): `TitlecaseMapper.titlecase(_:locale:)` for LocaleIdentifier and String; the casemap comparison already does this composition (word boundaries, then title case) in every locale; the overview example checked in an app and against ICU4C (nl "IJssel", tr "İstanbul"). Size: a title-casing app = case mapping + words, 0 bytes of its own; docs 2,592 of 2,592; check-example.
- 22:34 T9 started.
- 23:20 T9 done. The kind names/person (code 57: CLDR's personNames of 147 locales, each pattern and alt on its own key, root's aliases resolved from the requesting locale, root's likely scripts and languages and script codes; 28 KB of text) and the module PersonNames (ICU4J's PersonNameFormatterImpl, PersonNamePattern, FieldModifierImpl; ICU's grapheme and word rules for monograms and initials). Checked: CLDR 49's 112 personNameTest files as `Tests/Golden/person-names.tsv` (`Verification/person_name_cases.py`): 37,295 of 37,296 (the 1: a Burmese word break, as ICU4C's); the overview example in an app. Found and fixed on the way: (1) T6's data hook made an app with th/ja locales that does not list SegmentationDictionaries fail to link (the benchmark): the tool now gives the dictionaries only to apps that link the products; (2) the Script reader moved from UnicodeProperties into a module PropertyTables: −50 KB in a person-name app, property lookups ▲ 1.7–3× faster, −247 bytes in a property app, 0 in others (in Core it cost every app +1.8 KB). Size: a person-name app 259 KB of content.
- 23:20 T10 started.
- 23:38 T10 done. Units already had ICU4C's formatMeasures and its numeric width with CLDR's durationUnits (and their comparison); the module Durations (`Duration`, `DurationFormatter`) is a layer on them. A new oracle `Verification/oracle/icu_durations.cpp` (36 durations, 4 widths) in all 1,000 locales: 142,964 of 144,000 as ICU4C (the rest: the 8 locales whose measures already differ); a golden test of 720 cases in en de ja ar fr. Found on the way: the units cut dropped the list patterns of units for an app with a list of units (the 10 of a duration): kept now with an hour, a minute or a second, in both cuts, with a reference cut. Size: +11.5 KB over a units app.
- 23:38 T11 started.
- 00:21 the queue is done; the full checks start.
- 00:23 the full `swift test`: 981 + 208 + 29 tests, all pass. The full `Scripts/verify-icu4c.sh` starts.
- 01:13 the full `Scripts/verify-icu4c.sh` (49 min, 22 components): every count as committed; the only changes are the 3 new comparisons (dictionaries 23,968 of 23,968, abbreviations 63,630 of 63,630, durations 142,964 of 144,000). The measured report: `Verification/benchmarks/overnight-2026-12-01-report.md`. Fallback item 1 starts.
- 01:21 fallback item 1: the fold of the name hash, shared in Core, cost every app +28 bytes (and a converter app +1 KB): reverted, kept as 2 lines in 3 places (noted in the list). Item 2 starts: the monkeys with new seeds.
- 02:08 fallback item 2: the full `Scripts/verify-icu4c.sh` with MONKEY_SEED=20261202 (49 min): every difference in a known category (the 8 locales of decision 93 and sr-Cyrl-ME, the negative increment of malformed skeletons, ICU4C's approximate digits in ranges, getNextUChar on bad input of converters with states, the known converter differences); one new instance of a known one, ICU4C's 64-bit overflow of a mixed unit, now in feet and inches (parsecs in the US vehicle usage), added to its row in `known-differences.md`. The regenerated lists and results restored to the committed ones.
- 02:11 fallback item 3: CLDR 49's test data of the rules of numbering systems (common/testData/rbnf, the 1,232 "number" lines of the rule sets of 11 numbering systems; `Tests/Golden/cldr-rbnf-numbering-systems.tsv`, `RuleNumbersTests.cldrTestData`): all as CLDR but 23 known cases of the hand-written systems. Found a bug: the hand-written `hebr` wrote 298, 304, 344, 698, 744 in the plain order ("תשמ״ד"), which CLDR's rules (and ICU4C) reorder ("תשד״מ"): Hebrew calendar years such as 5744 and 5698 in Hebrew numerals were wrong; fixed, with a test of ICU4C's texts (`HebrewYearTests.reorderedYears`). Spelled-out numbers (the "spell" lines) wait for question 27.
- 02:20 fallback item 3 goes on: CLDR 49's grapheme cluster tests (common/testData/segmentation: 221 texts of 6 Indic scripts, `Verification/cldr_grapheme_cases.py`, `CLDRGraphemeClusterTests`): all as CLDR.
- 02:13 fallback item 3 goes on: ICU4X's (ICU4C's) code point trie test data (components/collections/tests/data/cpt, 34 tries of the fast and small types, 8-, 16- and 32-bit values; `Verification/icu4x_cpt_cases.py` serializes them as ucptrie_toBinary): the UCPTrie reader of the break rules reads all as ICU4C (`CodePointTrieTests`).
- 02:16 fallback item 3 goes on: ICU4X's (ICU4C's) UCharsTrie test data (9 tries, char16trie): every string and value that ICU4C's UCharsTrie::Iterator lists (`Verification/oracle/icu_ucharstrie_entries.cpp`, 91 entries), read by the UCharsTrie of SegmentationDictionariesCJ (`UCharsTrieTests`). Found: a 32-bit value is ICU4C's int32_t (negative with the top bit); the port read it unsigned: fixed (cjdict's costs are small, so no result changed). The rest of ICU4X's test data is in use already (NormalizationTest, CollationTest) or not for icu4s (a wasm, postcard blobs).
- 02:25 fallback item 4 (speed): the benchmark now links the dictionary products (without them, since the T9 data-tool rule, its th/ja/zh rows were rules-only and differed from ICU4C): all 6 rows the same as ICU4C, but ▼ 2.3–2.8× slower. The engine copied the whole text and looked up all 9 dictionaries on every call: now the text in place and a lazy lookup by the script's block. Words: th 812.7 → 607.2 ns (▲ 1.34× faster), ja 1416 → 1229 (▲ 1.15×), zh 1283 → 1105 (▲ 1.16×); +0.7 KB in Thai and Japanese apps, 0 in others; 23,968 of 23,968 boundaries as ICU4C.
- 02:36 speed, Chinese and Japanese: the NFKC normalizer was made on every call (4 lookups of root): now made once per data, under a Mutex; and the quick check on the code points before any String. Words: ja 1229 → 965 ns (▲ 1.27× faster), zh 1105 → 862 (▲ 1.28×); +1.7 KB in a Japanese app (the Mutex), 0 in others; the comparison and the tests the same.
- 02:28 speed, Thai, Lao, Burmese, Khmer: the 6 arrays of each run (ICU4C's 3 PossibleWords) in one buffer on the stack. Thai words 600 → 488 ns (▲ 1.23× faster; 812.7 → 488.2 tonight, ▲ 1.66×, now ▼ 1.35× slower than ICU4C), and the Thai app 1.8 KB smaller; the comparison and the tests the same.
- 02:31 speed, Chinese and Japanese: the run read in place (a copy only when NFKC changes it) and the 5 arrays of the best segmentation in one buffer. Words: ja 965 → 716 ns (▲ 1.35× faster), zh 862 → 656 (▲ 1.31×); tonight ja 1416 → 716 and zh 1283 → 656 (▲ about 2×; now ▼ 1.19× and ▼ 1.42× slower than ICU4C); the Japanese app +172 bytes; the comparison and the tests the same.
- 02:35 fallback item 5: all overview examples (`Scripts/check-doc-examples.py`) at once: 14 of 50 did not link, as the examples share one data target whose hooks name the engines that some examples link (likely regions, dictionaries, converters with states); the script now links those products into every example: 50 of 50. The limitation (several targets on one data target) is a row for the user in QUESTIONS.md.
- 02:50 speed, zone names: ZoneNames (the locale resolved, the GMT format and the offset patterns read and parsed) was made on every format; now made once per formatter and table, kept in a Mutex, and a final class (as a struct the cache cost +7.9 KB; as a class +3.6 KB). Short names ▲ 1.37–1.38× faster (en 531 → 389, de 572 → 415, ja 629 → 455 ns), locations ▲ 1.14–1.18×; +3.6 KB in every date app, 8 bytes in others (a getter in Core); the zones comparison and the tests the same (decided alone, a row in QUESTIONS.md).
- 02:54 the whole benchmark again (`Verification/benchmarks/speed-icu4c.txt`, commit 8a5a056): 271 rows, all with ICU4C's outputs; 38 over 1.5× ICU4C's time (40 before tonight), 134 at most its time. Looked at and left: IDNA (time spread over the mapping lookups and the copies of a UTS #46 port), case mapping (a fifth is String's own UTF-8 check), the location of zones and sort keys (spread over string building and the core loops). The fallback list is done; the monkeys with another seed until the final checks.
- 03:43 the second seeded round (MONKEY_SEED=20261203, full `Scripts/verify-icu4c.sh`, 49 min, exit 0): every difference in a known kind (the usage monkey: the 64-bit overflow and row 86; range monkey: ICU4C's approximate digits of `scale/0.5`; malformed skeletons: the negative increment; ucnv_getNextUChar: the stateful families of row 140; bidi: 86 `auto` lines, FSI and bracket-mark lines) except one new: **an ICU4C bidi bug**. For an opening angle bracket, ICU4C stacks an entry for each closing synonym (U+3009, U+232A) and, when the pair has no strong type (N0d), leaves the synonym's entry, so a later U+232A is paired with the same U+3008 again (`ubidi.cpp`, bracketProcessClosing; reproduced with a small program against ICU4C 80). icu4s follows BD16: not copied. Bug file and Jira draft #33 in `Docs/ICU4C-bugs/bidi/`, a row in known-differences.md, the test `BidiTests.angleBracketSynonymAfterAnEmptyPair`. The regenerated seed files restored.
- 03:54 speed, NFC of decomposed Vietnamese (▼ 1.95× slower than ICU4C): tried writing the decomposition into the array's own buffer (no per-append uniqueness checks; sampled at an eighth). The checks went, but the normalization rows got 5–17% slower and the app +1.7 KB (the larger up-front buffer); reverted. The rest is the search of the composition pairs (a fifth; a per-starter index would need a new data format: left for the user).
- 03:58 speed, looked at and left: bidi reorder (a third is the allocation of the text's separate arrays: a change of BidiText's storage); MessageFormat plurals (comparing keywords by ASCII bytes instead of String's UTF-16 view: 1–3% faster, within noise; reverted). Speed work stops here; the seeded rounds go on until 07:30.
- 04:49 the third seeded round (MONKEY_SEED=20261204, 50 min, exit 0): every difference in a known kind (usage: the overflow and row 86, now also `kosaji` floor; range: `scale/-1`, `scale/1E3`, rounding-mode-unnecessary; malformed: the negative increment; next code point: the stateful families; bidi: 70 `auto`, the FSI and bracket-mark kinds; names and currencies: the same locales). The regenerated files restored.
- 05:39 the fourth seeded round (MONKEY_SEED=20261205, 49 min, exit 0): all known. New to the monkeys but already recorded: the date monkey's 30 lines are Adar II as 14 with six or more letters (row 46; with this seed also the standalone `LLLLLL`); the collation monkey's 52 lines are numeric strcoll after an equal prefix (Jira draft #30; 45 locales) and Lithuanian ż + acute keeping the dot above's secondary weight (the canonical-closure bug of the Vietnamese file, its Lithuanian section). The range monkey's 960: `scale/0.5`, and rounding-mode-unnecessary on a scaled Double (`scale/100`: 4.36 × 100 = 436.00000000000006, ICU4C an error). The usage monkey: 0 differences. The regenerated files restored.
- 06:30 the fifth seeded round (MONKEY_SEED=20261206, 49 min, exit 0): all known but one kind of input. The alphaindex monkey (0 differences in every round before) gave 929 lines: the name "Ḡ़" (U+1E20 U+093C) is not FCD (a nukta of class 7 after the macron of class 230), and ICU4C's AlphabeticIndex, with normalization off, sorts it before "G़"; icu4s works on NFD (known: "Collation: text that is not FCD"). The collation monkey writes its strings as FCD for that reason; `Verification/alphaindex_monkey_names.py` now does the same (decided alone). 4 of the 400 default names change (non-FCD names that happened to agree); the alphaindex comparison with the default seed and with 20261206: 831,216 of 831,216 the same. Also in this round: the angle-bracket bug of round two in 2 bidi texts, the FSI kind, the overflow of the usage monkey, the negative increment, the stateful converter families. The regenerated files restored.
- 07:22 the sixth seeded round (MONKEY_SEED=20261207, 49 min, exit 0): all known (collation: Lithuanian ż + tilde, the closure kind; bidi: 76 `auto`, marks after brackets, an FSI, and the angle-bracket synonym bug of round two in 2 texts, one with U+2329 … U+232A then U+3009; the overflow of the usage monkey; the negative increment; the stateful converter families; ku-GE). The regenerated files restored. The final checks start.
- 07:25 the full `swift test`: 984 + 211 + 29 tests pass (after the queue 981 + 208 + 29; tonight's new tests: the CLDR rbnf data, Hebrew years, CLDR grapheme clusters, code point tries, UCharsTrie, the angle-bracket synonym).
- 08:15 the full `Scripts/verify-icu4c.sh` with the default seed (49 min, 22 components, exit 0): every result and golden file exactly as committed (no file changed).
- 08:22 a short seeded round (MONKEY_SEED=20261208; numbers, units, collation, bidi, alphaindex; 6 min): all known (scaled Doubles and rounding-mode-unnecessary in ranges, the negative increment, the overflow, ku-GE and pt-CV, bidi `auto`, a bracket mark, an FSI; collation and alphaindex 0). Restored. Another short round (20261209) until the end.
- 08:31 a short seeded round (MONKEY_SEED=20261209; numbers, units, collation, bidi, alphaindex, segmentation, casemap, normalization, idna; 8 min): all known (the unit monkey's `unit/generic` and, new to it, the 64-bit overflow of a mixed unit, earth-mass-and-slug-and-fun; the usage overflow; the negative increment; Lithuanian Ṅ + acute; bidi). Restored. A last short round (20261210) on the other components.
- 08:43 the last short round (MONKEY_SEED=20261210; converters, lists, names, translit, spoof, messageformat, stringprep, gender, charsetdetection, unicodeset, properties; 11 min): all known (the dialect names with a script, the 7 locales of decision 93, the stateful converter families). Restored.
- 09:00 the end of the run: the retry job c7d3c187 cancelled, caffeinate stopped.
- 00:20 T11 done (2cf5e1a). Files moved into TableConverters (MBCS, names, selector, the table sets) and StatefulConverters (ISO-2022, HZ, ISCII, LMBCS, compound text, SCSU, BOCU-1, UTF-7, their sets and constants); Converter reaches a table through the protocol ConverterTablePaths; a stateful converter by name through `icu4s_stateful_converters_hook` (the data tool writes the opener when the app links the product); AllConverters re-exports all. Checked: `Scripts/verify-icu4c.sh converters` all counts as before (256 s); converter and data-tool tests; the 4 overview examples in apps (ISO-2022-JP by name through the hook); docs 3,004 of 3,004; check-example. Size (code): UTF-8 app 375 to 140 KB, windows-1252 app 375 to 248 KB, ISO-2022-JP +2.7 KB. Speed: first +10 to +80% on table and stateful rows: (1) MBCSTable's stored vars made package kept dynamic exclusivity checks (swift_beginAccess in samples): back to internal with package getters; (2) ISO-2022's constants (CS) cross-module: moved back; left: ISO-2022-JP 1.1 to 1.2 times slower, Big5 encode 1.25 times, others within noise (decided alone).
