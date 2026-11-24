# Questions for the user

Every question that waits for the user, in one list (started 2026-11-23, when the user went through the questions one
by one). The full text of each is in `DECISIONS.md` under its decision number, or in the design document named. Keep
this list current: when the user answers, move the question to "Answered" with its new decision number; when the
user says "not now", move it to "Deferred" with the date.

Status: **answered** (a decision), **deferred** (the user said not now), **open** (not shown to the user yet).

## The review of the night of 2026-11-23 (in progress, 2026-11-24)

The user: "Lets go through last night work and check your decisions and open questions. Give me one at time"; paused at 179 ("lets stop here for the moment. We need to finish the work on this topic"). Done: 168–179 (179: the last 7 decision numbers fixed, the comment rule and check added, the missing comments and real overview pages as overnight D1). Waiting: 180 and 181, then the open questions of the night.

## Morning summary: the night of 2026-11-23

All of A–G is done, F in part. 19 local commits (none pushed); decisions 168–180 for your review, each in DECISIONS.md.

| Item | Result |
|---|---|
| A1 (q14) | ICU4C's smaller collation root as an opt-in (`"collation-root": ["implicithan"]`): −396 KB in a German or Chinese app; the tailorings are the same bytes on both roots (d168) |
| A2 (q17) | `Collator.firstRange/lastRange/ranges/contains`; the matching ported from ICU4C's usearch; 532,535 lines the same as ICU4C (266 known: an ICU4C bug, filed in Docs/ICU4C-bugs) (d169) |
| B3 (q19) | `quickCheck` and a faster `isNormalized` (NFC: 3,370 → 48 ns on German text); NFC_QC as data, 1,132 bytes (d170) |
| B4 (q5) | FCD and FCC; Any-FCD, Any-FCC; transliteration differences 266 → 176 (d171) |
| B5 (q33) | `DetectedCharset`, `DetectedLanguage`, plain `CharsetMatch`; every detected name opens a converter as in ICU4C (d172) |
| B6 | one FNV-1a hash; 13 enumerated properties as range lists, 82 KB less data (d173) |
| D9 | 30 missing tests ported; regcoll's TestICU21992 found a real bug (ICU-21992, fixed in ICU4C after your branch was ported): fixed, and filed for `port/collation` in Docs/Swift-Foundation-bugs (d174) |
| D13 | code size: `-no_exported_symbols` saves only the export table; unused public code stays because Swift marks it `[no dead strip]`; Core costs every app 65 KB (q37) (d175) |
| D14 | speed against ICU4C: collation compare 2.6×, segmentation 1.3–2.7×, numbers 1.5×, dates 1.3×; normalization 9–21× (q38) (d176) |
| E15 (q4) | character names: module UnicodeNames, `\N{...}`, Any-Name, Name-Any; every code point the same as ICU4C; set differences 29 → 1, transliteration 176 → 56 (d177) |
| E16 (q10) | a UnicodeSet in Swift's Regex: module UnicodeSetsRegex, the same as ICU4C's regex on 14 cases (d178) |
| F17 | DocC: `Scripts/build-docs.sh`, coverage 946 of 3,279 public symbols, an overview page per module; the missing comments not written (d179) |
| G18 | 29 demos and their report: `Verification/demos-report.md`, https://claude.ai/artifact/9iax7J3iZZs3XyQXxnPWJX; 2 bugs of the data tool fixed (d180) |
| B7 | the whole `swift test` and `Scripts/verify-icu4c.sh`: all the same as committed |
| Agents | C8 briefings (`Docs/Icu4Swift/Briefing-*-2026-11-24.md`), D10 patches for your branches (`Docs/Swift-Foundation-bugs/...`; the Chinese bug file names `port/chinese`, but only `port/chinese-main` lacks the fix), D11 14 ICU4C bug reports in Jira form (`Docs/ICU4C-bugs/Jira-reports-index-2026-11-24.md`), D12 group D briefs (`Docs/Icu4Swift/Group-D-briefs-2026-11-24.md`) |

**The demos in one table** (static app content: code and data together; the reference app is 129.6 KB of file):

| Demo | Data | App | Shared: library + app |
|---|---|---|---|
| 01 a date and time in a zone | 14 KB | 481 KB | 467 + 17 KB |
| 02 prices | 7 KB | 230 KB | 223 + 9 KB |
| 06 contacts (collation, index) | 625 KB | 904 KB | 267 + 640 KB |
| 09 transliteration to ASCII | 503 KB | 933 KB | 430 + 506 KB |
| 13 an old file (charsets, converters) | 5,079 KB | 5,515 KB | 434 + 5,084 KB |
| M1 date, names, collation, numbers | 658 KB | 1,449 KB | 787 + 667 KB |
| M5 nearly every module | 6,100 KB | 8,206 KB | 2,097 + 6,115 KB |
| M1 with 1 / 5 / 20 / all locales | 658 / 741 / 1,598 / 5,485 KB | 1,449 / 1,533 / 2,390 / 6,328 KB | |

New questions from the night: 37 (Core's 65 KB in every app), 38 (normalization's speed).

## Next session (2026-11-24): the large areas not started

The user, 2026-11-23: "tomorrow we will address that large group". First: are these the user's own work (built by the user, for example in a branch of swift-foundation) or only decisions kept for the user (decision 130: "do not touch the tests that overlap the work on formatting and locales")? Then each, with a plan or a short design document; significant work goes on the overnight list.

| Area | Questions | Audit tests waiting |
|---|---|---|
| Parsing: numbers, dates, messages | 27 | 151 |
| Spelled-out numbers (RBNF spellout, ordinal, duration) | 27 | 68 |
| The locale machinery: a parsed locale type, building identifiers, likely subtags at run time, locale matching | 25, 30 | 176 |
| Calendars as objects (add, roll, fields to time) and whether parsing is wanted | 29 | |
| MessageFormat 2: the plan with an estimate (decided, decision 148; its names open at 9) | 9 | |

Also waiting from 2026-11-23: question 19 (normalization: the quick check, now or overnight; leave NFKC_Casefold, UTS #46 mappings, UTF-8 and append functions) was shown and not answered.

## Overnight list

Significant work that the user decided on, to be done in the next unattended session (the user, 2026-11-23: "lets place it in the list of things to do overnight, once I leave. We should do that with anything that's significant work"). In the order to do it.

**The plan of the night of 2026-11-23 (the user agreed: "that all looks great A-D and 15-16 E"; the big areas are left for the next session).** Rules: a local commit after each item, never push; decisions and results in DECISIONS.md, PROGRESS.md and here; when stuck or when a choice is the user's, make the decision (as the recommendations of the day did), record it in DECISIONS.md "made alone, for the user's review", and move on (the user, 2026-11-23: "if you get stuck, just make a decision and move on"); an item that runs far past its estimate is stopped cleanly, recorded, and the next one taken; in the morning, a summary at the top of this file.

| # | Work | Estimate |
|---|---|---|
| A1 (q14) | **Done (decision 168, P20): an opt-in root, −396 KB; the tailorings are the same on both roots.** Collation's root data: offer ICU4C's smaller root `ucadata-implicithan.icu` (202,576 bytes against unihan's 601,740) beside the default, as option C (decision 163): an app opts in with `"collationRoot": "implicithan"` in icu-data.json and gets only that root. Steps: a 15-minute probe first (does ICU4C build the tailorings on the other root; the real saving and the cost for CJK); (1) every tailoring (default and the 14 types) built against implicithan from ICU4C's rules (`ucol_openRules` on that root); (2) the kinds `collation/implicithan` and `collation/types/implicithan`; (3) the data tool (both, byte-identical) ships them under the same data symbols, so the module Collation is unchanged; (4) an ICU4C oracle on the implicithan root, the comparison in every locale with the 8 option sets and the types; tests; sizes of a German and a Chinese app | 1.5–4 h |
| A2 (q17) | **Done (decision 169, P21): the same as ICU4C's usearch in 532,535 lines (266 known: an ICU4C bug); ICU4C's own search tests pass; +32.5 KB for an app that searches.** A public collation search API in the module CollationSearch (decision 166): `Collator.firstRange(of:in:)`, `lastRange(of:in:)`, `contains(_:in:)`, `ranges(of:in:)`. Steps: an ICU4C oracle on usearch_first, usearch_last and a usearch_next loop (many locales, strengths, shifted); the comparison, fixing what differs; the public functions; srchtest.cpp and usrchtst.c in part; the size | 1.5–2.5 h |
| B3 (q19) | **Done (decision 170, P22): `quickCheck` and a faster `isNormalized`, the same as ICU4C on 1,150,015 texts; NFC isNormalized 48 ns (was 3,370; ICU4C 36) on German, 226 ns (was 3,903; ICU4C 34) on Vietnamese/Greek/Korean; +1,132 bytes of data.** Normalization's quick check: a faster `isNormalized` and a public `quickCheck` (yes, no, maybe) from the existing data; against ICU4C's unorm2_quickCheck on every code point and the 1.15 million texts; the speed | 45–60 min |
| B4 (q5) | **Done (decision 171, P23): FCDNormalizer and ComposingNormalizer.fcc(), the same as ICU4C on 1,165,309 texts; Any-FCD and Any-FCC built (transliteration differences 266 → 176); +823 bytes for an app that only uses NFC.** FCD and FCC in the module Normalization (and so Any-FCD both ways and Any-FCC); ICU4C's FCD tests; the normalization and transliteration comparisons | 45–60 min |
| B5 (q33, point 1) | **Done (decision 172, P24): `DetectedCharset`, `DetectedLanguage`, a `CharsetMatch` of plain values, the detector a final class (no copy code); all 33 names open the same converter as in ICU4C but the 4 IBM420/424 (none in ICU4C either); +4.6 KB for a detecting app.** CharsetDetection: a typed `DetectedCharset` and a `CharsetMatch` of plain values (no copy code); a check of which detected names open a converter (recorded; nothing about shipping converters) | 40 min |
| B6 | **Done (decision 173, P25): one FNV-1a (it was written 8 times in Swift, 5 in Python); 13 enumerated properties as lists of ranges, Block 25,448 → 1,632 bytes, 82 KB less in all.** Findings: the FNV-1a hash written 7 times → Core's `TableReader.nameKey`; the property Block as a list of ranges instead of its 25.5 KB trie | 1–1.5 h |
| B7 | **Done (P33): `swift test` passes (1 test fixed), `Scripts/verify-icu4c.sh` the same as committed in all 22 components.** At the end: the whole `swift test` and the whole `Scripts/verify-icu4c.sh` | 15 min |
| C8 | Briefing notes for the next session's big areas (parsing, spell-out, the locale machinery, calendar objects, MF2): what ICU4C and ICU4X offer, what icu4s has toward it, the options with estimates, the audit tests each unlocks; with the compiled sizes and speed of ICU4C's LSTM models against its dictionaries (for q20). No code | 1.5–2 h |
| D9 | **Done (decision 174, P26): 30 tests ported, 1 not applicable (missing 254 → 223); regcoll.cpp's TestICU21992 found a real bug, fixed.** Port a batch of the audit's "missing" tests (time-boxed) | 2–3 h |
| D10 | Patches for the user's swift-foundation branches as files in `~/Projects/dra8an/Docs/Swift-Foundation-bugs/` (the fast Latin table, contractions before Hangul, the Chinese month-length assert); no git writes in that repository | 1–1.5 h |
| D11 | The 14 ICU4C bugs of `~/Projects/dra8an/Docs/ICU4C-bugs/` as reports ready to file (ICU's Jira form, minimal reproductions, checked again against ICU4C 80); nothing submitted | 1 h |
| D12 | Group D: one paragraph for each "to check with you" point, with the facts and a recommendation | 1 h |
| D13 | **Done (decision 175, P27; Verification/benchmarks/code-size-d13.md): `-no_exported_symbols` saves 5–45 KB of each file (the export table) and no code; Swift marks external symbols `[no dead strip]`, which is what keeps unused public code; module costs in a transliteration app; Core is 65 KB in every app, about 10 KB of it numbering-system digits.** Code size, measured only: what `-Wl,-no_exported_symbols` saves; what each module costs in a transliteration app | 45 min |
| D14 | **Done (decision 176, P28; Verification/benchmarks/speed-icu4c.txt, Scripts/bench-icu4c.sh): collation compare 2.6–2.8× ICU4C's time, sort keys 1.7–2.3×, segmentation 1.3–2.7×, numbers 1.5×, dates 1.3×; normalization is the outlier (NFC 21×, NFD 9×, isNormalized of decomposed text 79×): question 38.** Speed against ICU4C: collation compare and sort keys, normalization, segmentation, number and date formatting | 1.5 h |
| E15 (q4) | **Done (decision 177, P29): module UnicodeNames, `CharacterNames` (name, alias, extended name, UAX #44-LM2 lookup), `\N{...}` in sets and rules, Any-Name and Name-Any; the same as ICU4C on every code point; 338 KB of data only in apps that make a CharacterNames.** Character names: their own data kind (about 280 KB, only for apps that call them): u_charName and u_charFromName, `\N{...}` in sets and rules, Any-Name and Name-Any; the UnicodeSet and transliteration comparisons | 1.5–2 h |
| E16 (q10) | **Done (decision 178, P30): module UnicodeSetsRegex, UnicodeSet conforms to CustomConsumingRegexComponent; the same as ICU4C's regular expressions on 14 cases; +5.2 KB for an app that uses it.** The regex bridge: a UnicodeSet as a component of Swift's Regex (not a port of ICU4C's engine) | 1–1.5 h |
| F17 | **Done in part (decision 179, P31): `Scripts/build-docs.sh` (40 archives in work/docs, an index page), `Verification/docs-coverage.txt` (3,279 public symbols written by hand, 946 with a comment: 29%), an overview page per module, 56 decision numbers moved from `///` to `//`; not done: the missing comments (the optional part, after the demos if time allows).** (If the user agrees) API documentation with DocC: `Scripts/build-docs.sh` (symbol graphs and `xcrun docc convert` into work/docs, no new package dependency); a coverage report; the missing `///` comments of the public API and an overview page per module; decision numbers moved from `///` to `//` comments | 2–4 h |

| G18 | **Done (decision 180, P32): 29 demos in `Demos/`, `Verification/demos-report.md`, the Artifact page https://claude.ai/artifact/9iax7J3iZZs3XyQXxnPWJX.** After A–F, the demos (the user, 2026-11-23: at least 10, different scenarios, "all without any input from me"): small runnable apps in a new `Demos/` folder (committed), one for each scenario: (1) a date and time in a locale and zone, (2) prices: currencies, compact numbers, percent, (3) relative dates, (4) units: conversion and mixed units, (5) messages with plurals and lists, (6) a contact list: collation and the alphabetic index, (7) search as you type: collation search and normalization, (8) bidi, (9) transliteration to ASCII, (10) IDNA and spoof checks, (11) segmentation and case mapping, (12) a language picker: display names, (13) an old file: charset detection and converters, (14) Unicode properties and sets. Mixed demos (the user: "modules that are not necessarily related ... to get a better feeling how the library size changes"): M1 date, display names, collation, numbers; M2 units, relative dates, lists; M3 transliteration, collation, segmentation; M4 numbers, currencies, messages, a non-Gregorian calendar; M5 nearly every module. A growth ladder (numbers, + dates, + display names, + collation, + transliteration, + bidi and segmentation; each step's added code and data), and M1 with 1, 5, 20 and all locales. The report (`Verification/demos-report.md`, a summary at the top of this file, and a private Artifact page): for each demo the APIs used, the modules linked, the data shipped (bytes, kinds, locales), the app statically linked (file and content), and the app with a shared library built only for it (a `.dynamic` product of a wrapper that re-exports the demo's modules, in the demo's own package; icu4s's Package.swift unchanged): the library and the app's executable, the data in the app in both cases; macOS arm64 release, stripped; the Swift runtime not counted (a system library). Protected: if A–F run long, F's optional part is cut, not the demos | 3–4.5 h |

If all is done early: q20's dictionaries (3–4 h) and q31's ICU4X oracle (2–3 h) were offered and not chosen; they wait.

**For the next unattended night: the code every app keeps (the user, 2026-11-24: "yes, add 1 and 2 to overnight list"; from q37).** swiftc marks every public symbol of a module "no dead strip", so an app keeps all public code of each module it links. The user does not want `-internalize-at-link` ("it looks questionable"); the fix is in the library's layout. Measured 2026-11-24 (linker maps of the demos with and without the flag, the flag only as a diagnostic): code kept but never called is 53.6 KB in a numbers-only app (Core 24.5, Numbers 28.6), 53.8 KB in the bidi app (Core 50.9), 61.7 KB in the prices app (Core 24.5, Numbers 22.5, Currencies 7.5, Plurals 6.1). Measure each step with the demos (content, static) and the same map diff; the goal is to come near the flag's numbers without it.

| # | Work | Estimate |
|---|---|---|
| H1 (q37) | Split Core: a small base that every module needs (tables, tries, the locale list; about 15 KB reached in the bidi app) and modules of their own for locale identifiers, keywords and canonicalization with the region preferences, and for digits and numbering systems. Each module depends only on what it calls; products follow (one product per module). Expected: up to about 50 KB less in apps that parse no locale identifier (bidi, properties, segmentation, normalization), about 25 KB in number and date apps. Then the demos, `Scripts/check-example.sh`, the tests of the touched modules, a sample of verify | 2–3 h |
| H2 | The rarely used parts of the large modules: scientific and percent formatting, `localCurrencyCode` and the like out of Numbers, Currencies and Plurals into modules of their own, or internal where only one module uses them (the map diff lists them). Expected: about 20–30 KB less in number apps | 1–2 h |
| D1 (d179) | **In progress, started 2026-11-24 at the user's word ("can you work D1 in pieces?"): the comments are done: 2,720 of 2,720 documentable public symbols (was 946 of 3,279; the pipeline lost the comments of re-exported symbols, Dates 2% -> 100%; the header generator comments the data types; `Scripts/docs-missing.py`). Next: the 40 overview pages.** The missing doc comments, before the speed work (the user, 2026-11-24: "do that before the speed work"; after H1 and H2, so that the comments land in the modules' new places). Of the 2,333 public symbols without a comment: the fields and initializers of the data's C types (931 in Core) by the header generator (`DataBuild/build.py header` writes the comments into CData.h; one change); the protocol witnesses and operators (303) left out of `Verification/docs-coverage.txt`'s count; the calendars' implementations (most of Dates' 307) by documenting each requirement once on the protocol; the enum cases (271) in one line each; the pages of extended modules (103) a short line; the hand-written API left (about 400–450: Dates, IDNA, DatePatterns, MeasureUnits, Spoof, Numbers, ...) read and written by hand, each comment true to the code and to ICU4C's behaviour. Plain English, no decision numbers in `///`. **And the overview pages of all 40 modules** (`Sources/<Module>/<Module>.docc/<Module>.md`; the user, 2026-11-24: "yes, add that to D1"): keep each page's summary line; replace the same boilerplate "Overview" paragraph (it says nothing of the module and sends app developers to DECISIONS.md) with a real overview: the module's main types, a short example of use that compiles, and the data the module needs; no mention of DECISIONS.md. Then `Scripts/build-docs.sh` and the new coverage; the user looks at the docs again when D1 is done (2026-11-24: "we will check again when D1 is complete"; serve them with `python3 -m http.server -d work/docs`) | 9–13 h |

**Speed at ICU4C's level, for every component (the user, 2026-11-24: "we need benchmarks for everything. Your big big overnight and maybe even multiple day task will be to get those benchmarks on ICU4C levels"). Several nights; one item at a time, a commit after each, the table in the morning summary.** **The user's answers (2026-11-24):** (1) the bar is ICU4C **with the conversion** a Swift caller pays (UTF-8 to UTF-16 and back where ICU4C's API is UTF-16); ICU4C's best path is measured too, as context; (2) size first: a speed-up that adds at most a few KB to an app is taken, a larger one is measured, not committed, and put to the user in the morning; (3) the order: H1 and H2 first, then S0 and S1 the same night. Then (the user, later the same day: "you need to continue working on S2 after S1 until I get back. If you're still working I will simply interrupt you"): **S2 starts the same night, right after S1, and goes on until the user is back**; no stop for a summary. **The order of the night:** H1, H2, D1 (the doc comments, the user: "do that before the speed work"), S0, S1; then the whole `swift test` and `Scripts/verify-icu4c.sh` (they cover H1 and H2); then S2, component after component, each with its own comparison with ICU4C, size check and commit. The morning summary at the top of this file is written after S1 and kept current after each S2 item, so that it is right whenever the user comes back. **The length of the run (the user, 2026-11-24, Tuesday):** "I wont be back until next Monday ... I will be out this afternoon which is Tuesday. So about 5 and a half days you will be able to work on your own": from Tuesday afternoon, 2026-11-24, to Monday, 2026-11-30. So S2 has days, not hours: all components of the baseline table, slowest and most used first; the full `swift test` and `Scripts/verify-icu4c.sh` again at the end of each day of work; the summary at the top kept current. **Usage limits (the user, 2026-11-24):** a daily or weekly limit shows as an API error; then retry every 30 minutes. A turn stopped by the limit cannot schedule anything, so the 30-minute retry is set up before the user leaves: a recurring job of this session (CronCreate, off the :00 and :30 marks) whose prompt continues the run from this list. It fires only when the session is idle, so it does not interrupt work; after a limit error it tries again every 30 minutes until the limit is over. It lives only in this session (it is gone if Claude Code exits) and expires after 30 days. What 2026-11-24 showed: last night's collation numbers (2.6×) were the oracle's fault: ICU4C ran with normalization off (icu4s always normalizes) and on UTF-16 made ahead of time (Swift strings are UTF-8). With the method of the user's swift-foundation branch (`Collation/Tools/bench_icu.c`: normalization on, `ucol_strcollUTF8`, its corpora), icu4s's compare is 0.40–0.98× ICU4C's time on ascii, latin, cjk and paths, 1.20× on Thai, 1.47× on the 64 hard test strings; and icu4s is 3–27% slower than the branch's own engine (sort keys 18–32%): a cost of the port, not found yet.

| # | Work | Estimate |
|---|---|---|
| S0 | **The fair method, written down first** (a new document `Tests/Benchmark/method.md`): ICU4C does the same work as icu4s (the same options; normalization on where icu4s always normalizes); the same inputs, real text in several scripts (the branch's corpora for collation; texts for each component); ICU4C called as a Swift app would call it, with the conversion from and to UTF-8 (the bar), and ICU4C's best API on UTF-16 made ahead of time (context); a checksum that really checks (last night's compare sums were 0 for both sides by symmetry); the Swift side as an app gets it (data linked, release, `Scripts/app-size.py`'s build), not `icu4s-verify` with the loaded pack; best of N, the machine and the toolchain in each file; creation costs (a collator, a formatter) apart from the operation | 1 h |
| S1 | **A benchmark for every component, in `Tests/Benchmark/`** (the user, 2026-11-24: "Create a new Benchmark directory in Tests and put the benchmark tests there"; the plan shown to the user and put here at their word): a package of its own (release, icu4s by path, data by the data tool), the Swift side and the ICU4C side per component, shared corpora, `run.sh` writing `Verification/benchmarks/speed-icu4c.txt`; about 110 rows over 22 components. The layout, the rows and the inputs: `Verification/benchmarks/benchmark-plan.md`. The first full table is the baseline | 3–4 h |
| S2 | **Then each component to ICU4C's level, the slowest and most used first** (the 13 properties stored as range lists stay so, size over speed; if they keep a component from ICU4C's time, a question for the user with bytes and nanoseconds: decision 173, benchmark-plan.md) (normalization 9–21× and collation's port cost first). For each: profile (Instruments' time profiler or `perf`-style sampling; the branch's tools where they fit: `check_stack_protection.sh`, the instruction counts), fix, the comparison with ICU4C the same as before (`Scripts/verify-icu4c.sh <component>`), the size of the app measured before and after (data size comes first: a speed-up that costs size is recorded and kept small), the rules kept (no Foundation, no per-type copy code, shippable flags only) | many nights |



## Answered

| # | Question | From | Answer |
|---|---|---|---|
| 1 | Patterns and transliteration ship all properties (637 KB) | d132, d133, d142 | Options 3 and 4: resolved sets in the data, `PropertySource.shipped` (decision 144, 2026-11-23) |
| 2 | An 8-bit mode of `CompactTrie` | d132 q1 | Built: 14 property kinds about 25% smaller (decision 145, 2026-11-23) |
| 3 | Typed property values (`Script.greek`) | d132 q2 | Built as open C enums, +1.4 KB (Swift structs +54 KB, dropped) (decision 146, 2026-11-23) |
| 7 | Transliterator identifiers as strings or typed | d142 q5 | Typed values beside strings: the data tool sees them, +32 bytes (decision 147, 2026-11-23) |
| 8 | A lighter MessageFormat without dates and currencies | d139 q1 | Dropped: MF1 is frozen for existing translations (decision 148, 2026-11-23) |
| 9 | MessageFormat 2 | d139 q2 | To be the message API of icu4s, as a new module; a plan with an estimate to schedule (decision 148, 2026-11-23). Its names are open, to revisit with the plan (the user, 2026-11-23: "we can revisit later, this one is work in progress"): ICU4C has the namespace `icu::message2` (messageformat2.h) with the class `MessageFormatter`, ICU4J the package `com.ibm.icu.message2`; for icu4s, for example, a module `MessageFormat2` with `MessageFormatter`, MF1 keeping `MessageFormat` |
| 11 | The plan of the second run, made alone (the areas chosen, the order) | d130 | Accepted as carried out; objections to a module go to question 12 (decision 149, 2026-11-23) |
| 12 | The API drafts of the modules of the second run, one by one | design doc "New components 2026-11-21" §1–11 | Bidi: `String.Index` positions (decision 150); UnicodeProperties: `init()`, a typed `Property` (151); UnicodeSets: the error's index, comparisons (152); IDNA: `DomainNameConverter`, a default with CheckBidi and CheckJoiners (153); Spoof: Swift names, the module SpoofBidi (154); AlphabeticIndexes: English labels, sections (155); CharsetDetection: deferred (33); Gender: the module `Genders`, `ListGender` (156); MessageFormats: a time zone, the `LocaleIdentifier` form (157); StringPrep: errors with the character (158); Transliteration: the error's index (159). 2026-11-23 |
| 13 | The test audit's areas "not applicable by design" (strings and UTF utilities, resource bundles, services, astronomy, ustdio) | d140 | Accepted (decision 160, 2026-11-23); the 541 statuses given by a test's name alone checked by reading each test (decision 161) |
| 34 | UnicodeSet's parser against ICU4C 80's (found by decision 161): ≠, [a-a], at most 100 levels (icu4s crashed on deep nesting) | d161 | Fixed: a port of ICU4C 80's parser (decision 162, 2026-11-23) |
| 15 | Should `Collator(locale:)` read the option keywords of the identifier (`-u-kn-`, `-u-kf-`, `-u-ka-`, `-u-ks-`) | d129 q2 | Yes: -u-ks-, -ka-, -kv-, -kf-, -kc-, -kn-, -kb- and the legacy forms, an argument over them (decision 164, 2026-11-23) |
| 16 | The keyword `-u-co-`: `Collator(locale:)` does not read it, `Collator(type:locale:)` does; the right split? | d129 q3 | Yes, kept and documented (decision 165, 2026-11-23) |
| 18 | Lists: the name (`ItemListFormatter`), `[String]` or a sequence, field positions | d124 | `ListPatternFormatter`, any sequence, `formatToParts` with the range of each item (decision 167, 2026-11-23) |

## Deferred

| # | Question | From | Deferred | Notes |
|---|---|---|---|---|
| 4 | Character names (`u_charName`, `u_charFromName`; Any-Name, Name-Any, `\N{...}` in sets and rules) | d132 q3, d142 q3 | 2026-11-23, "not now" | About 280 KB of data (its own kind and module, only for apps that use names); 1.5–2 hours; would remove 120 of the 266 transliteration differences (Any-Name and Name-Any, both ways, on 30 texts) |
| 5 | FCD and FCC in the module Normalization (and so Any-FCD both ways and Any-FCC) | d125 §2 q2, d142 q4 | 2026-11-23, "lets do this later" | 45–60 minutes (FCD check and making a text FCD from the existing data; FCC as a flag of the composer; ICU4C's FCD tests; the normalization comparison); +20–30 minutes and some KB if a table of lead and trail combining classes is needed. Removes 90 of the 266 transliteration differences; the building block for matching ICU4C's collation on FCD text (Docs/Swift-Foundation-bugs/port-collation) |
| 6 | Incremental transliteration (ICU4C's keyboard API: `transliterate` with a position, `finishTransliteration`) | d142 q2 | 2026-11-23, "later" | 1.5–2.5 hours, code only: the incremental paths of rule matching, filteredTransliterate (rollback of compounds), compounds and Any-; an API to design (a session value: append, pending, finish); the keyboard halves of transtst.cpp's expect cases; a comparison with ICU4C that feeds each text one character at a time. For apps with transliterating input (phonetic keyboards) |
| 10 | Regular expressions: port ICU4C's engine (2–4 days), or a bridge that makes a UnicodeSet a component of Swift's Regex (1–1.5 hours; ICU's set syntax and every property inside Swift regexes), or nothing (Swift's Regex: 1,754 of 1,964 of regextst.txt as ICU4C) | d143 | 2026-11-23, "later" | The suggestion was the bridge, not the port |
| 33 | CharsetDetection's API (question 12, d137): (1) a typed `DetectedCharset` enum and a `CharsetMatch` of plain values (no copy code), about 25 min; (2) converting the detected bytes: which converters open for the 33 detectable names (ICU4C itself cannot open IBM420_rtl/ltr, IBM424_rtl/ltr), and a way to name the charsets an app expects so that the data tool ships only their converters, about 15 min for the check | d137 | 2026-11-23, "needs more work", deferred | Data: the detector 12,168 bytes; converting every detectable charset about 580 KB of converter tables (Shift_JIS 91 KB, EUC-JP 97 KB, EUC-KR 103 KB, GB18030 233 KB, Big5 12 KB, the 14 single-byte 44 KB) plus the ISO-2022 sub-converters; all 190 converters 5.1 MB. swift-foundation has no charset detection (BOMs, else UTF-8; ICU converters for 11 encodings); the data complaint the user remembered is likely swift-foundation-icu's whole ICU data (issue #90 "Slimming swift-foundation-icu"). Language detection: not wanted (the user, 2026-11-23) |

## Open, in the order they will be shown

### A. The second unattended run (decisions 130–143)

| # | Question | From |
|---|---|---|

### B. The first unattended run (decisions 124–129; design doc "New components 2026-11-20")

| # | Question | From |
|---|---|---|
| 19 | Normalization: a quick check for `isNormalized` (faster, a few KB of data); not built: UTS #46 mappings, NFKC_Casefold, UTF-8 in place, appending | d125, §2 |
| 20 | Segmentation: boundaries as `[String.Index]` or an iterator; dictionaries for Thai, Lao, Khmer, Burmese, Chinese, Japanese (ICU4C's are large; ICU4X has small LSTM models) — the cause of the 56 Thai transliteration differences; sentence exceptions after abbreviations | d126, §3 |
| 21 | Case mapping: the locale at initialization or in each call; title casing of a text with word boundaries in a convenience module; not built: edits, case closure, simple mappings | d127, §4 |
| 22 | Line breaking: read `-u-lb-` and `-u-lw-` from the identifier (every line-breaking app would ship the styles); ICU4X's keep-all | d128, §5 |

### A3. Found in the overview of 2026-11-23 (not on any list before)

| # | Question | From |
|---|---|---|
| 35 | Person names (ICU4C's PersonNameFormatter, from ICU 73; CLDR's personNames): wanted, and in what shape? | overview 2026-11-23 |
| 36 | Duration formatting as a formatter of its own (ICU4X's DurationFormatter; ICU4C's MeasureFormat with durations, and the duration of RBNF): icu4s formats durations only as mixed units now | overview 2026-11-23 |
| 37 | **Decided 2026-11-24: split Core, overnight H1 (with H2).** Core in every app is 65 KB, about 10 KB of it the digits of numbering systems (roman, hebrew, by rules) that an app which only names a region does not use: split Core, or cut the path from locale identifiers to numbering systems? (measured: Verification/benchmarks/code-size-d13.md) | overnight D13, 2026-11-23 |
| 38 | **Decided 2026-11-24: part of the overnight work on speed (S0–S2).** Normalization's speed: NFC 21×, NFD 9× and isNormalized of a decomposed text 79× ICU4C's time (the composer builds arrays and appends scalars one at a time; a "maybe" recomposes the whole text). A rewrite of the composing loop on ICU4C's model (a reordering buffer, recomposing only around a "maybe" segment): about 2–3 hours, so for the overnight list if wanted. Collation compare (2.6–2.8×) is the next one | overnight D14, 2026-11-23 |
| 39 | **RuleNumbers cannot be used in an app made with the data tool** (found 2026-11-24 while checking the examples of D1). A numbering system written by rules ("hant", "roman", "armn") ships only when the manifest of the kind numbers has the key `numbering-system`, and nothing sets it: the code cannot name a numbering system, and the tool reads only `calendar`, `zone`, `currency`, `region` and `unit` from `icu-data.json`. So `DecimalFormatter(locale: "zh-u-nu-hant")` writes "1,234" in an app (the full data: 一千二百三十四). A fix: read `{"keys": {"numbering-system": ["hant"]}}` as the other keys (about 30–60 minutes with a case in `Scripts/check-example.sh`), and perhaps a note when the code takes a locale at run time. Do it, and when? | D1, 2026-11-24 |

### C. Older open questions

| # | Question | From |
|---|---|---|
| 23 | B4: the lower layer (265 KB) and units (436 KB) grew; accept, or move the skeleton parser into the core | PROGRESS B4 |
| 24 | The leftovers of decisions 110 and 111: field set names, Int and Double shortcuts, the default calendar Gregorian | d110, d111 |
| 25 | A public locale type (`LocaleIdentifier` as a parsed value); 176 waiting ICU4C tests need it | PROGRESS D2 |
| 26 | The converters API | PROGRESS D2 |
| 27 | The waiting tests of the audit: parsing, spelled-out numbers (decisions 43, 84, 97, 62) | PROGRESS D2 |
| 28 | A time zone taken at run time whose rules the data does not have: UTC with `isComplete` false now; or ship all zone rules (131 KB), or read the system's tz files | d114 |
| 29 | Calendars as objects (fields to a point in time, add, roll; ICU4C's caltest): where calendar arithmetic lives, and whether parsing is wanted | d76, PROGRESS "Open" 6 and 7 |
| 30 | Likely subtags at run time (the week rule and hour cycle of a locale outside the data: `dv`, `und-Hira`; root with a keyword) | PROGRESS "Open" 4, known-differences §1 |
| 31 | An ICU4X oracle (a small Rust program, as the ICU4C oracle) | PROGRESS A4 |
| 32 | The API design of each component on the agreed principles, and the audit of ICU4C's object-API tests | PROGRESS D4, D5 |

### D. Decisions 49–99 (made during the first unattended run; the user said on 2026-11-19 to keep them open)

The points marked "to check with you" in `DECISIONS.md`: 42 (a style and the 4-digit grouping rule), 50 (currency names in locale names; the dialect-name behaviour of ICU4C that looks like a bug, see `Docs/ICU4C-bugs`), 51 (ICU4C's older 3-letter code lists), 52 (both sets of display names, or only the newer), 54 (a product per converter family), 57 and 60 (copy ICU4C's converter offsets or fix them), 61 (`ucnv_getNextUChar` exact), 62 (the pending counts of the converter C API, about a day), 63 (a trie for the converter selector), 64 (alias locales' time styles), 70 (date interval names), 71 (keywords never override arguments), 72 and 73 (the calendar of a locale; `-u-rg-` regions default), 76 (see 29), 97 (ScientificNumberFormatter).

## Findings for later (not questions yet)

- **Exported symbols are part of every app's size:** an executable exports the public symbols of the icu4s modules it links (12 KB of export trie in the smallest property app). An app can turn it off in its own build (`-Wl,-no_exported_symbols`), which ships (decision 146).
- **Block as a list of ranges:** its 354 values are about 350 contiguous ranges, much smaller than its 16-bit trie (25.5 KB) (decision 145).
- **The FNV-1a hash is written 7 times** in older modules (Units, DisplayNames, Converters, DataKit); `TableReader.nameKey` in Core could serve them all (decision 144).
- **A compound identifier in the configuration** ("Greek-Latin; Latin-ASCII") has no "deps:" list: it ships all properties, and only the values of the identifiers that the data lists (decision 144).
- **PRECIS** (RFC 8264; RFC 7622 for XMPP, RFC 8265 for SASL: OpaqueString, UsernameCaseMapped) replaces StringPrep in newer protocols. ICU4C has no PRECIS: a module would be measured against the RFCs' rules and test vectors, not ICU4C (decision 158).
- **The code of Transliteration** (decision 159): it links Normalization, CaseMapping, Segmentation, UnicodeSets and UnicodeProperties whole (Swift keeps all their public code); of the Greek-Latin app's 525 KB over the reference, 180 KB is data and the rest code. Separate modules for the built-ins that need case mapping and word breaks could save some of it; to be measured module by module first.
- **The Greek-Latin app grew 17 KB in one day** (640,976 bytes at decision 147, 658,032 before decision 159): traced on 2026-11-23 to commit 7776837 (decision 152), where the content of `__TEXT` grew 2,472 bytes (the comparisons of UnicodeSet, the index of the error) and crossed the edge of a 16 KB page, so the segment took one more page: +16,384 bytes of padding and about 600 bytes elsewhere. Not code growth. **The sizes of `Scripts/app-size.py` are of the whole file**, so they move in steps of 16 KB when a change crosses a page edge; a change of +16 KB needs this check (the sum of the sections' sizes) before it is believed.
- **The order and importance of the bugs found:** `~/Projects/dra8an/Docs/ICU4C-bugs/` (14, with a suggested priority) and `~/Projects/dra8an/Docs/Swift-Foundation-bugs/` (3).
