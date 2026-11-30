# S2: speed at ICU4C's level, day 1 (2026-11-24)

The state at 21:38 (commit c94b1d1 and the ISO-2022 setup class); the night row at 22:42 (commit 87dc261), after the steps of the evening (collators, segmentation, date intervals, relative time, ranges, character names, spoof, lists, affixes; see the run summary). The run summary atop QUESTIONS.md has a row for each step.

The speed work of the unattended run (QUESTIONS.md, Overnight list, S2; the user: "we need benchmarks for everything.
Your big big overnight and maybe even multiple day task will be to get those benchmarks on ICU4C levels"). The method is
`Tests/Benchmark/method.md`: the same work and inputs on both sides, the bar ICU4C as a Swift app calls it. The rows are
in `speed-icu4c.txt` (rerun with `bash Tests/Benchmark/run.sh`). Every change keeps the outputs: the hashes of all rows
agree with ICU4C's, the tests pass, and the full `Scripts/verify-icu4c.sh` gives the committed results.

## The numbers

| | Rows | Median ratio | Over 2× | Over 3× | Over 5× | At or below 1× |
|---|---:|---:|---:|---:|---:|---:|
| S1 baseline (17:05) | 227 | 1.93 | 111 | 74 | 38 | 61 |
| S2 midday (19:56) | 227 | 1.35 | 56 | 28 | 0 | 77 |
| S2 evening (21:38) | 245 | 1.15 | 40 | 13 | 1 | 103 |
| S2 night (22:42) | 245 | 1.00 | 26 | 9 | 1 | 123 |
| S2 end of day 1 (23:48) | 253 | 0.99 | 22 | 7 | 1 | 132 |
| S2 day 2 (11-25 02:00), the rows of day 1 | 255 | 1.00 | 19 | 8 | 1 | 128 |
| S2 day 2, with the 3 new rows of numbers by rules | 258 | 1.02 | 22 | 11 | 4 | 128 |

By component (the median ratio of its rows to ICU4C; a ratio below 1 is faster than ICU4C):

| Component | Rows | S1 | 19:56 | 21:38 | Range at 21:38 |
|---|---:|---:|---:|---:|---|
| alphaindex | 5 | 1.26 | 1.25 | 1.31 | 0.76–1.94 |
| bidi | 2 | 6.38 | 3.37 | 2.91 | 2.84–2.98 |
| case | 10 | 6.86 | 1.92 | 1.83 | 1.10–2.85 |
| collation | 20 | 1.03 | 1.00 | 1.02 | 0.19–3.87 |
| converter | 16 | 5.10 | 1.79 | 1.21 | 0.46–3.90 |
| date | 27 | 1.13 | 1.15 | 1.13 | 0.82–2.41 |
| detection | 1 | 1.02 | 1.03 | 1.03 | 1.03–1.03 |
| gender | 4 | 6.52 | 0.15 | 0.15 | 0.15–0.15 |
| idna | 8 | 5.12 | 3.68 | 3.63 | 2.81–4.18 |
| list | 8 | 1.23 | 1.21 | 1.14 | 0.85–1.40 |
| message | 4 | 4.60 | 4.52 | 2.04 | 1.42–2.12 |
| names | 10 | 1.46 | 1.48 | 0.55 | 0.17–1.78 |
| normalization | 28 | 1.01 | 0.90 | 0.94 | 0.24–2.91 |
| number | 29 | 1.61 | 1.13 | 0.99 | 0.48–1.94 |
| plural | 5 | 2.30 | 0.63 | 0.33 | 0.12–0.34 |
| property | 15 | 0.71 | 0.69 | 0.64 | 0.28–0.74 |
| relative | 4 | 6.79 | 2.49 | 1.93 | 1.55–2.18 |
| segmentation | 24 | 2.35 | 1.69 | 1.54 | 0.37–1.84 |
| selector | 2 | 2.04 | 1.18 | 1.24 | 0.70–1.78 |
| spoof | 3 | 5.46 | 1.93 | 1.76 | 1.07–1.87 |
| stringprep | 3 | 4.93 | 3.20 | 2.75 | 2.21–2.93 |
| translit | 5 | 1.93 | 1.70 | 1.63 | 0.42–1.69 |
| unicodeset | 4 | – | – | 1.00 | 0.70–10.47 |
| units | 8 | 2.94 | 2.33 | 1.57 | 0.75–1.73 |

The rows added in S2 (number ranges, UnicodeSets, code names, collation search, relative date styles) have no S1 value. Every row's outputs agree with ICU4C's but the 4 known differences of dictionary segmentation (Thai, Japanese, Chinese).

## Day 2 (2026-11-25)

The day's runs: the full verify and full tests the same as committed; the speed file rerun at 01:10 (median 1.00, the moves
within the run-to-run noise), and again after the steps below. Most of the day went to the fallback (the ICU4C test audit:
223 missing tests → 0; three bugs fixed on the way, see QUESTIONS.md). The steps of S2:

- **Normalization**: the conjoining jamo of Hangul (U+1100–U+11FF: class 0, no decomposition) skip the trie in both
  passes: NFC of decomposed Korean 190 → 146 ns, NFKC 213 → 150 ns (+332 bytes in an NFC app); the composition writes in
  the array's buffer (no uniqueness check per write): decomposed Vietnamese −8%, Korean −6% (−84 bytes).
- **Case mapping**: a letter already in the wanted case is copied before the exception path. о, в, с, т, д have
  exceptions (their case closure with U+1C80...), so most Russian letters took the slow path: lower ru 82 → 62 ns
  (2.6× → 1.95×), lower el 100 → 69 ns (+148 bytes).
- **Unit identifiers** (a new row, MeasureUnit(identifier:)): 15.7× ICU4C. The token reader made an array of each of ~50
  texts for every token and 14 "powN-" strings: compared in place, 7,025 → 2,010 ns (4.5×; −160 bytes in a units app).
- **Numbers written by rules** (new rows): the outputs agree, but 41–209× ICU4C: RuleNumbers' C hook gets the rules' text
  and parses it on every call. A cache or a prepared engine are design choices: a question for the user.
- Tried and dropped: the NFC_QC=Maybe search without branches, Punycode's loops on the buffer, UTrie2.get emitted into
  its callers (all no gain or slower).
- Size: the example apps are 2.7–10.5 KB larger than before S2 (11-24 17:31). A currency app's machine code is +3.3 KB
  over all of S2, about the sum of the steps; its file +17.5 KB because one step crossed a 16 KB page edge.

What is left needs a choice of the user (QUESTIONS.md, "Questions found during S2"): the UnicodeSet property cache
(unicodeset.parse 11×), converters' existential machines (Big5, ISO-2022-JP 3.4–3.8×), the normalization data as one
lookup (the quick check under NFC/NFKC of Hindi 1.9–2.0×, StringPrep, IDNA), numbers by rules (41–209×). IDNA (2.7–3.4×)
and bidi (2.6×) spend their time in the algorithms' passes, spread over many lines.

## What changed, by component

Most of the time was not in the algorithms but around them: arrays made and grown on every call, strings built one
scalar at a time, texts converted to UTF-16 and back, formatters and patterns made again for every call, large structs
copied, and generic string functions of the standard library (`replacing`, `split` by characters, `String(decoding:as:
UTF16.self)`). The changes, in the order they were made:

- **Case mapping**: lower and upper case on the UTF-8 of a text; a code point without an exception maps by its delta;
  the text as code points (the context of SpecialCasing) only for a conditional case; Turkish and Lithuanian I, i, J,
  j without it where the result is fixed or the next character is ASCII. +3.0 KB in a case-mapping app.
- **Relative time**: a formatter makes its unit's 12 patterns and its `.auto` words once.
- **Converters**: no offsets for `encode` and `decode`; `MBCSTable` a final class; no copy of the input when nothing is
  kept; a direct `encode` and `decode` for tables of 1 to 4 bytes and for ISO-8859-1, US-ASCII and UTF-16BE/LE, which
  share their table lookups with the machines and start the full conversion again at anything they do not map
  plainly, and hand the rest of a text to the conversion; ISO-2022 without arrays per character, its state in plain
  fields and its setup a final class; the selector with a mask per code point below U+0800. A converter app is about
  4 KB smaller than before S2.
- **Normalization**: a composite is searched for only when the second character is NFC_QC=Maybe; the quick check of
  `normalize` stops at the first Maybe; the result written as UTF-8 in one pass; the decomposition written straight
  into one array with the marks ordered in place (ICU4C's ReorderingBuffer), and the composition in place in it; the
  composite search without branches. An NFC app 0.7 KB smaller than before S2.
- **IDNA, spoof, StringPrep**: UTF-16 made and read in one pass; spoof replacements read in place; IDNA names of ASCII
  on their bytes (one generic ASCII path for bytes and UTF-16); decoded labels checked with the NFC quick check;
  nameprep normalizes a text of Unicode 3.2 at once; Punycode's arrays reserved.
- **Segmentation**: the arrays reserved once; the boundaries mapped straight to indexes.
- **Numbers**: the writer makes its affixes for the 3 sign types once; compact numbers keep their patterns by place
  and their affixes per formatter (`CompactData` a final class); a units formatter no longer copies the large struct
  of its lower layer on every call; plural operands without parsing a text (Clinger's fast path); number ranges split
  their pattern by scalars. +1.1 KB in a number app.
- **Core**: `icuSimpleFormat` appends runs and values as strings (every app 198 bytes smaller); `PluralCategory.
  formIndex` where `allCases.firstIndex(of:)` made an array; helpers for UTF-8 and UTF-16 emitted into the modules that
  use them (a `package` function of Core would cost every app).
- **Dates**: the formatters of a date interval's parts and of the relative date styles' joined patterns made once.
- **Locale names**: the bracket replacement only where a text has a bracket.
- **Messages**: the argument names made once; the argument formatters read in place (a large struct in an enum was
  copied several times per call); the output reserved and made a String in one pass. 1,181 → 544 ns; +3.9 KB in a
  message app.
- **Properties and sets**: the binary searches of range lists and inversion lists without branches.
- **Bidi**: a paragraph without explicit formatting characters is one isolating run sequence; one trie lookup for the
  class, the bracket type and the mirror; the reordered text in one pass; the visual runs by rule L2 on runs, not on
  every offset. +2.1 KB in a bidi app.
- **UnicodeSets**: a set of an enumerated property from the runs of its trie (ICU4C's ucptrie_getRange) instead of a
  lookup of every code point: a pattern 14.8 ms → 0.135 ms. +2.1–2.4 KB in a property or pattern app.
- **The benchmark itself**: four rows measured the benchmark's own work, not the library's (the text of a gender or a
  plural category made by reflection; the segmentation offsets joined from an array of strings). They now do what the
  C++ side does. New rows for the components that had none: number ranges, UnicodeSets, code names, collation search,
  relative date styles. `BENCH_LOOP=<seconds>` keeps a row running for a profiler (`sample <pid> 3`).

## Tried and dropped

- An ASCII path for `canonicalLocale` (collators made 35% faster): +3.5 KB in every app.
- A filter of the NFC_QC=Maybe list (Hindi quick check 25% faster): +1.2 KB in every NFC app.
- Core's table lookups without branches: no gain.
- Returning the input of an ASCII IDNA name that does not change: no gain.
- The argument formatters of MessageFormat in a class box (messages 12% faster): +2.1 KB in a message app.
- The case mapper's outputs as code point arrays: no gain for Greek upper case, +3.4 KB.
- Reading the pinned UTF-8 in the normalizers, and room for the NFD engine's buffers at once: slower or within noise.
- Runs as ranges in bidi without the explicit-characters path: no gain.
- A first `icuSimpleFormat` on bytes: its validation of non-ASCII output made Japanese lists slower (the kept version
  appends strings).

## Found on the way

- An array made with a count (`Array(unsafeUninitializedCapacity:)`, `Array(repeating:count:)`) of an element type that
  the standard library prespecializes looks its type up at run time on every call (about 40 ns); an empty array with
  `reserveCapacity` does not.
- `@_alwaysEmitIntoClient` on a method needs its type to be `@usableFromInline`; without it the method is neither in the
  module nor in its callers (a link error, not a compile error).
- While a full verify runs, timings are about 5% slower: close calls were decided by A/B runs back to back.

MessageFormat with a plural (1.7× ICU4C, 2026-11-25): the time is spread (reference counting, allocation, the number
formatting of the selection, the hash of named arguments). An ASCII path for the keyword compare of `MessagePattern.matches`
(it made UTF-16 of each String) was 3% faster for +416 bytes in a message app (`app-size-s2-msgmatch-before/after.txt`):
not kept, as the other small trades.

The alphabetic index (1.8× ICU4C): its bucket is found with the full primary sort key of the name, ICU4C's with
comparisons that stop at the first difference. The time is the collation's (sort keys: NFD, CEs, the key writer). A key
of the name's first characters would give the same bucket for most names, but the names of the corpus are 9 characters
on average (little to save), and a cut inside a contraction is a risk in the collation's design: not done.

## What is left

The rows still over 3× ICU4C at 22:42, and why:

- `unicodeset.parse` (10×, 0.135 ms against 0.012 ms): ICU4C caches the set of each property after its first use; icu4s
  makes it from the property's trie runs every time. A cache is state shared between threads (a lock): a question for
  the user, not done alone.
- IDNA (2.8–4×): the Unicode path converts a name to UTF-16, maps, normalizes and checks it in several passes, each with
  its arrays; ICU4C does it in place in one buffer. Tried: the normalization on code points without a String (no gain).
  Done: Punycode's arrays reserved, ASCII names on their bytes.
- Big5 and ISO-2022-JP encode (3.4–3.8×): every call makes a conversion with its machine in an existential box and the
  text's UTF-16. A conversion that reads UTF-8 and keeps no box needs a change of the machines' protocol, and code for
  each machine type (size).

Between 2× and 3×: bidi (2.5–2.7×, the algorithm's passes), Russian and Greek case (2.4–2.7×; the check of the output's
UTF-8 when the String is made is a tenth of it, and Swift has no public way around it), NFKC of decomposed Korean
(2.3×), StringPrep (2.1–2.6×), ISO-2022-JP decode (2.6×).

Learned on the way (for the next steps):

- A large struct stored in a class (NumberOptionsFormatter, DatePatternFormatter) is copied when it is read from
  outside the class; called from a method of the class, it is used in place.
- Strings built one scalar at a time (`String.UnicodeScalarView.append`) or from arrays of UTF-16 cost most of several
  rows; code points in an array and Core's one-pass `string(fromScalars:)` were faster everywhere.
- `Array(repeating:count:)` of a standard element type looks its type up at run time on every call: Core's
  `filledArray(_:count:)` does not.

## Day 2, later (2026-11-25): rows for zone names

New rows `date.zone.{short,long,generic,location}.{en,de,ja}`: the pattern letters z, zzzz, vvvv and VVVV in 8 zones
(a formatter each, 125 moments each), the same work in `ICU4C/bench.cpp`; the benchmark's data configuration has the
8 zones. They were the slowest date rows: short 6.1×, long 4.0×, location 4.6×, generic 2.6× ICU4C.

| row | before (ns) | after (ns) | ICU4C bar (ns) | after / bar |
|---|---|---|---|---|
| date.zone.short.en | 1870 | 635 | 305 | 2.1 |
| date.zone.long.en | 1280 | 434 | 316 | 1.4 |
| date.zone.location.en | 977 | 586 | 211 | 2.8 |
| date.zone.generic.en | 7858 | 6826 | 2976 | 2.3 |

What changed (`Sources/DatePatterns/TimeZoneFormat.swift`; every output the same: the zones component and the hashes):
- The names of zones found the start of the locale in their table on every call through LocaleStart, which parses
  the identifier again: the formatter's identifier is already canonical, so ZoneNames searches the table's list
  itself (in DatePatterns, not Core: a second initializer of LocaleStart cost 208 bytes in every app).
- The metazone periods of a zone are read byte by byte, not with split and Double(String) (2.2× for the long names;
  948 bytes).
- A zone's index in the strings is found once for its own name and its metazones.
- The GMT pattern ("GMT{0}") with Core's simple formatter, not a split by "{0}" (a loop of its own cost 2 KB); the
  half of "+HH:mm;-HH:mm" as a Substring.
- Size (content): +2.0 KB in an app with zones (`app-size-s2-zone-names-before-head.txt` → `-probe-c.txt`, the form
  kept); every other app the same. A byte search for "+metazone" without making the text was 5% faster for 624
  bytes: not kept.

The generic names spend most of their time finding whether the zone changes its offset within 184 days, by days (up
to 368 offset lookups); ICU4C reads its transitions. First step: no search when the offset cannot change in those
days (no transition of the table in them, and no final rules, which a zone has only with daylight saving): generic
6826 → 4573 ns (1.5× ICU4C), +580 bytes (`app-size-s2-zone-generic-after.txt`), the zones component the same. Left:
the day steps of a zone with daylight saving (a walk over the transitions that gives the same result as the steps).
The city of a zone without a name in the locale ("Los_Angeles" → "Los Angeles", two splits and a join): from its
bytes, location 586 → 483 ns for +600 bytes (`app-size-s2-zone-city-after.txt`); a form that splits only names with
"_" was larger and slower (`-after2.txt`). Neither kept.
The day steps of a zone with daylight saving under its final rules (current dates) by weeks, then by days in the
week of the change (the same day: the final rules' changes are months apart): generic names of all zones at 2024–2025
dates 1.21 → 1.00 s for 255,600 texts, the same output, for +568 bytes (`app-size-s2-zone-weeks-after.txt`). Not kept,
as the city above (size first).
Bidi (2.6–2.7×): about 15 allocations a call (43% of the time with reference counting), where ICU4C reuses one
UBiDi object; the resolver returns an immutable, Sendable result, so reusing buffers would be a change of the API
(a question for the user).

## Day 5 (2026-11-28): the slowest rows, on the user's instruction

The user, on 2026-11-28: "if you run out of stuff before monday. focus on the modules that you marked as the
slowest". Each change keeps every output (the benchmark's hashes, the tests, the components of the verify), and
each is measured for size (`app-size-s2-*.txt` of that day). Against ICU4C with the conversion (the bar):

| Row | Before | After | ICU4C | Ratio before → after | What changed |
|---|---:|---:|---:|---|---|
| number.rule.zh-hant | 95,659 | 1,194 | 750 | 127× → 1.6× | prepared engines kept (decided alone), one buffer of scalars, decimal patterns read once, fraction digits on bytes, final classes |
| number.rule.ja-jpan | 27,915 | 1,058 | 681 | 41× → 1.55× | the same |
| number.rule.en-armn | 77,411 | 848 | 362 | 214× → 2.3× | the same |
| unicodeset.parse | 122,870 | 3,331 | 11,965 | 10× → 0.28× | the list of each property value kept (decided alone) |
| units.identifier | 2,085 | 918 | 423 | 4.6× → 2.2× | fixed tokens as bytes, the root data directly, names tried up to 3 dashes ahead, values read as bytes |
| converter.encode.Big5 | 200 | 89 | 51 | 3.8× → 1.7× | the substitute written by the fast path; the machine only for the rest |
| idna.tounicode.ru | 887 | 728 | 252 | 3.5× → 2.9× | the UTF-16 path goes on where the ASCII path stopped; ASCII normalized without the trie |
| date.zone.location.de | 653 | 535 | 225 | 2.9× → 2.4× | a zone's city from its identifier on the bytes |

(Nanoseconds for one item, release builds; "before" from the morning's runs, "after" under a verify's load, so a
little slow.)

Left, with the reason:
- ISO-2022-JP (3.4× encode, 2.6× decode): 37% of a call is the machine made for it (an existential box and its
  destroy) and the UTF-16 array of the text: the open question of the converters' machines.
- IDNA toASCII (2.5–3.1×): Punycode's loops, the mapping trie and the NFC quick check, as ICU4C's; nothing cheap left.
- Bidi (2.5–2.6×): the reference algorithm's passes over an index array, where ICU4C has one table-driven pass;
  a rewrite of the resolver, not done in an unattended run.
- StringPrep nameprep (2.5×): a lookup in each of several structures for each code point, where ICU4C has one trie;
  a hint for the Unicode 3.2 set would save about 13% for a new function in every app with properties: not done.
- A faster binary search of Core's string lists: 8–11% on zone names for +312 bytes in every app: not kept.

Later on day 5, kept: zone names (z, zzzz, VVVV) 9–18% faster by one search of the zone's canonical identifier and
the GMT pattern read on bytes (+1.3 KB in apps with zones); ISO-2022-JP decoding 15% faster (no array per
character). Tried and not kept (no gain in an A/B run back to back): IDNA's ASCII path writing its units in one go;
the bidi resolver's direct path for a paragraph with one level and no isolates (3%, within the noise: the runs and
sequences are not where bidi's time goes).

## Day 7 (2026-11-29): IDNA and bidi, on the user's instruction

The user: IDNA "wins without adding the code to every app" (an inlinable trie lookup in Core is out); bidi "worth
trying several approaches to see if we can close the gap". Each approach measured by an A/B run and for size; the
ones that cost more bytes than they gave were not kept (rows of QUESTIONS.md, 2026-11-29).

| Row | Before | After | ICU4C | Ratio before → after |
|---|---:|---:|---:|---|
| idna.toascii.de | 135 | 92 | 40 | 3.1× → 2.3× |
| idna.toascii.ru | 710 | 596 | 256 | 2.7× → 2.3× |
| idna.toascii.ja | 608 | 507 | 210 | 2.8× → 2.4× |
| idna.tounicode.de | 129 | 79 | 41 | 2.9× → 1.9× |
| bidi.reorder.he | ~1,090 | ~750 | 388 | 2.65× → 1.9× |
| bidi.reorder.ar | 1,146 | 825 | 440 | 2.5× → 1.9× |

Kept: IDNA's ASCII path with no array (the name written into the String, or returned as it is), a kept NFC label
returned without its arrays, Punycode's prefix and code points (+3.2 KB in IDNA apps only); bidi's UTF-8 decoded once
with values and offsets kept, the rules on a contiguous buffer and left out without their classes, bracket keys made on
demand, the reordered line written as UTF-8, the paragraphs made when read (+1.6 KB in bidi apps). Not kept: the trie
lookup emitted into its callers (IDNA 3–5% for 3.5 KB; bidi no gain), temporary memory for bidi's line levels and
paragraph types (6% for 2.4 KB, 2.5% for 1.9 KB), the runs joined in place (1% for 2 KB), types in the levels' bytes
(2–3% for 368 bytes).

## Day 7, evening (2026-11-29): after the code review

Nanoseconds for one operation; the bar is ICU4C as a Swift app calls it (with the conversion). "Before": the benchmark
of bf9ea29 (this afternoon) for StringPrep, of 4438e80 (after StringPrep, before the IDNA steps) for IDNA; "after": the
A/B runs of the evening (the same output hashes), against the bar of the same file.

| row | before | after | bar | icu4s/bar |
|---|---:|---:|---:|---|
| stringprep.nameprep.de | 281 | 149 | 144 | 1.95× → 1.03× |
| stringprep.nameprep.ru | 392 | 266 | 156 | 2.51× → 1.71× |
| stringprep.nameprep.ja | 285 | 223 | 145 | 1.98× → 1.54× |
| idna.tounicode.ru | 674 | 603 | 255 | 2.64× → 2.36× |
| idna.tounicode.ar | 696 | 614 | 268 | 2.59× → 2.29× |
| idna.tounicode.ja | 618 | 560 | 248 | 2.49× → 2.26× |

Kept: StringPrep reads the Unicode 3.2 ranges itself, with the range of the last code point kept (+576 bytes in
StringPrep apps; in UnicodeProperties it would be in every app with properties), and reads bidi classes only for a text
with a code point that can be R or AL (+460 bytes; the ranges are checked against the data by a test); IDNA's label
check shares `normalize`'s pre-pass (−1,508 bytes), and Punycode decodes into a buffer on the stack (−198 bytes). Not
kept: decoding an "xn--" label from `dest` without a copy (toUnicode 2–4%, toASCII 2–4% slower).

The benchmark at 4438e80 (`speed-icu4c.txt`, before the IDNA steps): 271 rows, all with ICU4C's outputs the same; median
1.04, 130 at or below ICU4C, 15 over 2×, 1 over 3× (ISO-2022-JP encoding).

What is left over 2× needs a decision of the user: one trie for IDNA's mapping and NFC check (a data change, QUESTIONS
R2); the converters' machines (ISO-2022-JP); for normalization (NFC of decomposed Vietnamese 1.96×, NFKC 2.05×), a
composition search per starter, as ICU4C's lists, or a small cache: more data or more code in every app with
normalization; case mapping (lowercase ru 2.06×) has 14% in the String's own UTF-8 check, which no public initializer of
String skips.

Later in the evening, in modules of their own (A/B, the same hashes): the bidi skeleton's resolver and categories made
once (he −10%, ar −7.5%; +1,104 bytes in its apps); the decimal digits of rule numbers on bytes (Armenian −35%, 830 →
539 ns; −284 bytes); the candidate ends of a unit identifier on the stack (−8.5%; +164 bytes in unit apps). The
benchmark at the end of the day (`speed-icu4c.txt`): 271 rows, all 267 with ICU4C's outputs the same; median 1.02, 132
at or below ICU4C, 12 over 2× (18 this afternoon), 1 over 3× (ISO-2022-JP encoding).

Looked at and not changed: Greek uppercase (the outputs moved from a String's scalars to an array: no gain, reverted);
the alphabetic index's bucket (1.82×: a whole sort key for each name, where ICU4C's compare stops at the first
difference; `Collator.compare` stops early too, but the data has the boundaries only as keys, so it would need a data
change).
