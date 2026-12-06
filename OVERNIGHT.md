# Overnight

The queue of work for unattended runs, read by the `/overnight` skill (`~/Projects/dra8an/.claude/skills/overnight/`),
which holds the rules of a run. Each task was decided by the user (its decision number is in "From"); work that needs a
user's decision of an hour or more is added here, not done while the user watches (CLAUDE.md). Tasks run top to bottom
unless a task says otherwise. Before 2026-12-01 this list was the "Overnight list" of `QUESTIONS.md`.

Statuses: **to do**, **running** (since when, expected end), **done** (commit), **parked** (why, and where it stopped).

## Now

No run in progress. The last run: 2026-12-02 18:33 to 2026-12-03 09:00 (the morning summary below).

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

- Status: to do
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

- Status: to do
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

- Status: to do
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

- Status: to do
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

- Status: to do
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

- Status: to do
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

- Status: to do
- From: the user, 2026-12-06 ("B, formatting only for now", "add custom rules, take all suggestions, add to overnight")
- Estimate: about 4–7 h
- Where it stopped: —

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

- Status: to do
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

**The run of 2026-12-02 18:33 to 09:00** (kept current during the run; the run log below has the details).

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

- 18:33 Run started (until 09:00). Pre-flight: git clean, main 56 commits ahead of origin/main and not behind; disk 1.6 TB free; the oracle build, work/cldr, work/cldr-production and icu4s-verify present. Queue: T12–T16 (T16 the code review, last, at the user's word).
- 18:35 T12 started.
- 18:37 T12 parked: measured (new size cases date-plain, date-zone): DatePatterns' code is 167,924 bytes with or without zones, 34,705 of it the zones' (public format(secondsSince1970:in:) keeps it); a cache inside DatePatterns cannot be free for apps without zones. The way out, the zone names as a product behind a data hook, is an API change: for the user (decided alone: not done tonight).
- 18:37 T13 started.
- 18:41 T13: the property evaluation moved from UnicodeSets' parser into UnicodePropertySource behind a protocol and a data hook (icu4s_unicodeset_properties_hook); builds; 282 + 3 + 29 tests of the touched modules pass.
- 18:44 T13 sizes: pattern-literal −64,897, regex-set −64,889; pattern-runtime +3,050, translit-greek +2,938 (the indirection). Speed of unicodeset.* and translit.* rows within noise (0.98–1.05).
- 18:49 T13 verify unicodeset translit properties spoof idna alphaindex: all as committed (4 min).
- 18:51 T13 docs: the 52 overview examples failed first in the shared example package (item 13's limitation: the hook named UnicodePropertySource); check-doc-examples.py now links it into every example, as the other hook products; 52 of 52; docs 3,009 of 3,009.
- 18:52 T13 done.
- 18:52 T14 started.
- 18:55 T14: the pack rebuilt with the binary names (2 min; +3,725 bytes, only the names); the hook of T13 added to the header's generator (build.py: CData.h is generated, the hand edit had been dropped).
- 18:57 T14: the reader read the rows of properties without the 4 counts before them (TestPropertyNames, TestAny failed); fixed; 283 + 3 + 29 tests pass.
- 19:05 T14 done: sizes and speed in the report; properties, unicodeset, translit all as committed; doc examples.
- 19:05 T15 started.
- 19:10 T15 step 1: the branch's commit on main (cherry-pick, no conflict); the configuration key named "converter" as TableConverters' page had already promised (the branch had "encoding"); DataKitTests 30 pass (the new scan test too); a new size case converter-listed (a run-time name, windows-1252 listed): data 9,118 bytes, runs; converter doc examples 5 of 5. Decision 213.
- 19:21 T15 step 2: the alias table cut (DataKit/AliasTableCut.swift, Registry.cutAliasTable) to the converters that ship and those that need no table (algorithmic, with states, the 4 byte-order names: one function converterForByteOrder in TableConverters, a switch, −132 bytes in every TableConverters app); not the 120 converters of ICU4C's list whose tables the data does not have. A test: every alias of the whole table opens the same converter in the cut one, or none. windows-1252 app data 73,176 → 17,638, content 320,801 → 265,133; ISO-2022-JP 538,657 → 483,421. Converter and data tool tests pass (60 + 12 + 31).
- 19:28 T15 verify converters (256 s) and charsetdetection: all as committed; the converter doc examples 5 of 5.
- 19:29 T15 done.
- 19:29 T16 started (the code review of 76f384c..HEAD).
- 19:29 T16: /code-review high 76f384c..HEAD running (forked); meanwhile a seeded verify round, seed 20261211.
- 19:37 T16: the review's 7 findings (3 important, 4 nits) written into Verification/code-review-2026-12-02.md before any fix.
- 20:18 the seeded verify (seed 20261211, 50 min): done; its files saved in /tmp/overnight-2026-12-02/seed-20261211, the committed ones restored; to classify.
- 20:38 T16 fixes 1–7 built and checked (see the review file): tests pass; numbers, units, segmentation, messageformat as committed; finding 3 confirmed with ICU4C 80 by a small program.
- 20:45 seed 20261211 classified (fallback 2): every difference in a known kind. bidi: the samples are auto texts with several paragraphs (some with angle brackets); numbers' range monkey 2,400 lines: skeletons with scale/-1 or scale/0.5 and a rounding (row 85) and rounding-mode-unnecessary (row 87), every collapse and fallback of 25 (skeleton, pair); usage monkey 273: the 64-bit overflow of mixed units (light-year as person-height, "-2 ft"; earth-mass in stones) and row 86 (cup-jp floor 0.001); the others are counts of the known kinds (decision 93's 7 locales, ku-GE, the converters with states, the transliteration rule monkeys' known groups). The numbers component was run again with the seed to read the lines (5 min); the committed files restored.
- 20:46 T16 done. The queue is done (T12 parked for the user; T13–T16 done). The final checks start: the full swift test, then the full verify (~50 min).
- 20:48 the full swift test: 986 + 211 + 31 tests pass.
- 21:37 the full verify-icu4c.sh (default seed, 49 min): exit 0, every file exactly as committed.
- 21:38 the fallback list (until 07:30; the final checks again then if code changes).
- 21:41 fallback 4, ISO-2022-JP encode (3.5× ICU4C): half the samples in characterJP; deciding the kind once per call (ISO2022Kind's == is a call into TableConverters) gave nothing (0.99): reverted; left.
- 21:47 found while measuring units.identifier: an app that calls MeasureUnit(identifier:) got no units (the data tool did not see the call, emitted into the app as icu4s_unit_format.unit(identifier:)), so every identifier was nil, with no note: now a run-time unit as the formatters' unitIdentifier: (the default units of the regions and the note); the unit-identifier app parses kilometer-per-hour (data 6,743 → 12,462 bytes).
- 21:49 units.identifier (1.89×): already reworked in S2 (4.6× → 1.9×); the samples: the hash lookups of each candidate name (lowerBound, fnv1a) and the Strings made; a trie needs a new data format: left.
- 21:49 fallback 2: seeded verify rounds, seed 20261212 first (~50 min, until about 22:40).
- 22:38 seed 20261212 done (49 min), every difference in a known kind: collation lt 7 lines, U+1E67 U+0301 (ṧ + acute: the dot above's secondary weight, row 193's Lithuanian case); bidi samples: auto texts with several paragraphs, an angle bracket with a mark after it, an FSI ended by a paragraph separator; the range monkey 864 (rows 85/87's spread: every collapse and fallback), malformed skeletons 384 (the negative increment), usage 105 (the same locales as seed 20261211's, overflow and row 86), transliteration rule monkeys' known groups, the counts of decision 93's locales, ku-GE, the converters with states. Files in /tmp/overnight-2026-12-02/seed-20261212; the committed ones restored.
- 22:39 seed 20261213 started.
- 23:28 seed 20261213 done (49 min), every difference in a known kind: collation lt 7 lines (ż U+0300, row 193's Lithuanian case); bidi samples auto texts with paragraphs, angle brackets, a mark after a bracket; range 1,536 and malformed 414 (rows 85/87, the negative increment); usage 95 (en-GB stones, ussystem overflow); the counts of decision 93's locales, ku-GE, the converters with states; transliteration's known groups.
- 23:29 seed 20261214 started.
- 00:18 seed 20261214 done (49 min), every difference in a known kind: collation lt 7 (Ġ U+0300, row 193); bidi samples (auto paragraphs, angle brackets); range 864 and malformed 375 (rows 85/87, the negative increment); usage 120 (en-GB stones); spoof 1 line, new to spoof but a known bidi kind: the bidi skeleton of an identifier with marks after a paired bracket ("a mark after a paired bracket that N0 resolved"), written into known-differences.md under that kind.
- 00:18 seed 20261215 started.
- 01:07 seed 20261215 done (49 min), every difference in a known kind: no collation or usage difference; range 960 and malformed 225 (rows 85/87, the negative increment); bidi samples (auto paragraphs, angle brackets, a mark after a bracket, an FSI ended by a paragraph separator); transliteration's known groups; the counts of decision 93's locales, ku-GE, the converters with states.
- 01:08 seed 20261216 started.
- 01:57 seed 20261216 done (49 min), every difference in a known kind: dates ku-TM and es-JP (as committed, other counts), names 32 (the known styles), range 672 and malformed 279 (rows 85/87, the negative increment), usage 30 (en-GB stones), bidi samples (auto paragraphs, angle brackets), transliteration's known groups; no collation difference.
- 01:57 seed 20261217 started.
- 02:46 seed 20261217 done (49 min), every difference in a known kind: collation lt 7 (ż U+0301, row 193); names 23 (the known styles); range 96 and malformed 333 (rows 85/87, the negative increment); usage 252 (en-GB stones and the overflow of person-height in the US-system locales, the pattern of seed 20261211); bidi samples (auto paragraphs, angle brackets, FSI); transliteration's known groups.
- 02:46 seed 20261218 started.
- 03:35 seed 20261218 done (49 min): collation lt 14 (ż U+0303, ż U+0300: row 193), names 77, range 1,440, malformed 390, usage 186 (known kinds and patterns), bidi samples known, transliteration's known groups; and 1 spoof line that is NOT a known kind: the bidi skeleton of U+200F U+064B FSI U+05C2 U+05DD U+0300 U+0637 U+05E8 U+05E7 FSI (R). Bidi's levels and order agree with ICU4C; the reordering differs: icu4s wrote a line whose levels have one parity as one run (the rule of 2026-11-26), but ICU4C decides that by directionFromFlags, and the last FSI is empty (an LRI): mixed, several runs, so U+05C2 at the start of the isolate's run has no base before it and NFD puts it before U+0300.
- 03:40 fixed: BidiText.isMixedDirection, ICU4C's flags after resolveExplicitLevels (FSI by P2/P3, explicit codes by their level's side, the paragraph's side, AN with possible neutrals); one run only when the levels have one parity and the text is not mixed. Spoof with seed 20261218 80,000 of 80,000; with the default seed, and bidi, as committed; spoof and bidi tests pass (30), a new test with ICU4C 80's skeleton.
- 03:40 seed 20261219 started.
- 04:30 seed 20261219 done (50 min), every difference in a known kind: collation lt 7 (ż U+0303, row 193); dates ku-TM, es-JP; names 60; range 480 and malformed 345; usage 120 (en-GB stones); bidi samples (auto paragraphs, angle brackets, FSI); transliteration's known groups; no spoof difference.
- 04:30 seed 20261220 started.
- 05:19 seed 20261220 done (49 min), every difference in a known kind: names 20; range 1,152 and malformed 270; usage 30 (en-GB stones); bidi samples (auto paragraphs, angle brackets, a mark after a bracket, FSI); transliteration's known groups; no collation or spoof difference.
- 05:19 the final checks again (the unit fix and the bidi run rule changed code): the full swift test, then the full verify.
- 05:22 the full swift test: 987 + 211 + 31 tests pass.
- 06:12 the full verify-icu4c.sh (default seed, 50 min): exit 0, every file exactly as committed.
- 06:12 seed 20261221 started (fallback 2; after 07:30 a finding is written down, not fixed).
- 07:01 seed 20261221 done (49 min), every difference in a known kind: collation lt 7 (Ṧ U+0303, row 193); dates ku-TM, es-JP; names 4; malformed 384; usage 30 (en-GB stones); bidi samples (auto paragraphs, angle brackets, a mark after a bracket, FSI); transliteration's known groups.
- 07:01 seed 20261222 started (the last round).
- 07:51 seed 20261222 done (50 min), every difference in a known kind: collation 45 lines in 45 tailored locales, option numeric, "1mҙñch…" against "1０" (string 638 and the 7th after it): the sort keys are the same on both sides and agree with icu4s's order; ICU4C's ucol_strcoll after the equal prefix "1" says otherwise in tailored locales only ("Collation: numeric comparison after an equal prefix", Jira draft #30; checked with the two strings alone, da en root ar); names 78; range 2,016 and malformed 234; lists 42 (ICU4C #32, known); usage 139 (en-GB stones, the person-height overflow, row 86); bidi samples (auto paragraphs, angle brackets, a mark after a bracket); transliteration's known groups.
- 07:52 seed 20261223 started (the last round, until about 08:48).
- 08:41 seed 20261223 done (49 min), every difference in a known kind: collation lt 7 (ż U+0300, row 193); dates ku-TM, es-JP; names 18; range 672 and malformed 360; bidi samples (auto paragraphs, angle brackets: the synonym of Jira draft #33, a mark after a bracket); transliteration's known groups.
- 08:41 the end of the run: the retry job 84ed05da cancelled, caffeinate stopped. The seeded rounds' files stay in /tmp/overnight-2026-12-02 for the review.
