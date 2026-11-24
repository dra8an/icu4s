# The benchmarks for every component: the plan (overnight S1)

The user, 2026-11-24: "we need benchmarks for everything", in a new directory `Tests/Benchmark`; this plan was shown to the
user the same day and put on the overnight list ("can you add that to the night plan?"). The rules of the measuring are
S0's `Tests/Benchmark/method.md`; the bar is ICU4C called as a Swift app would call it, with the conversion from and to
UTF-8 (the user's answer, 2026-11-24).

## Layout: `Tests/Benchmark/`

A package of its own, like the demos, with icu4s by path. Not a target of icu4s's `Package.swift`: `swift test` builds
in debug, where timings mean nothing, and the benchmarks need ICU4C linked.

```
Tests/Benchmark/
  Package.swift          release build; icu4s by path; the data written by the data tool, as an app gets it
  Sources/Benchmark/     the Swift side: one file per component
  Sources/BenchmarkData/ the app's data (written by icu4s-data, not in git)
  ICU4C/                 the C++ side: one file per component, the same loops, built against ICU4C 80
  Corpora/               the inputs, shared by both sides
  run.sh                 builds both, best of N, writes Verification/benchmarks/speed-icu4c.txt
  method.md              the rules (S0)
```

Each row of the table: icu4s's time; ICU4C with the conversion from and to UTF-8 (the bar); ICU4C on its best path
(context); icu4s against the bar and against the best path; and a check that both sides gave the same outputs (a hash
of every output, not a sum). Creating an object (a collator, a formatter) is timed apart from using it.

Inputs: real text in about 10 scripts (Latin: en, de, vi; Greek, Cyrillic, Arabic, Hebrew, Devanagari, Thai, Japanese,
Chinese, Korean), from ICU4C's test data and CLDR, made once and committed. For collation also the 5 corpora of the
user's swift-foundation branch `port/collation` (ascii, latin, cjk, paths, thai): whether to copy them into icu4s was
asked on 2026-11-24 and not answered, so `run.sh` reads them from that repository with `git archive` into `work/` (a
read; nothing of them committed) until the user says.

## The benchmarks, about 110 rows

| Component | icu4s operations | ICU4C counterpart |
|---|---|---|
| Collation (en, de, sv, ja, zh) | compare, sort key, creating a collator, search (first match, all matches, primary strength) | `ucol_strcollUTF8`, `ucol_getSortKey`, `usearch` |
| Normalization | NFC, NFD, NFKC, NFKD on composed and on decomposed text; `isNormalized`, `quickCheck`, FCD | `Normalizer2` (`normalizeUTF8` where it exists) |
| Segmentation | grapheme clusters, words, lines, sentences, over each script | `BreakIterator` on UTF-8 text (`utext_openUTF8`) |
| Case mapping | upper, lower, title, fold (and Turkish, Greek) | `ucasemap_utf8To*` |
| Bidi | levels and reordering on Arabic and Hebrew text mixed with Latin | `ubidi_setPara`, `ubidi_writeReordered` |
| Properties, sets | property lookups (script, category, binary) over the code points of the texts; `UnicodeSet(pattern:)`; `contains` | `u_getIntPropertyValue`, `u_hasBinaryProperty`, `UnicodeSet` |
| Character names | the name of a code point, the code point of a name | `u_charName`, `u_charFromName` |
| IDNA | `toASCII`, `toUnicode` on a list of domains | `uidna_nameToASCII_UTF8` / `ToUnicode_UTF8` |
| Spoof | skeleton, `areConfusable`, `check` | `uspoof_*UTF8` |
| StringPrep | prepare with the NamePrep profile | `usprep_prepare` |
| Transliteration | Latin-ASCII, Any-Latin on Cyrillic and Greek, Greek-Latin, creating a transliterator | `Transliterator` |
| Converters | decode and encode: ISO-8859-1, windows-1252, Shift_JIS, EUC-KR, GB18030, Big5, ISO-2022-JP, UTF-16 | `ucnv_toUChars`, `ucnv_fromUChars` |
| Converter selector (group D point 63; the user, 2026-11-24) | which converters can encode a text: all converters and a few, short and long texts, opening the selector apart | `ucnvsel_open`, `ucnvsel_selectForString`, `ucnvsel_selectForUTF8` (ICU4C's trie of bit vectors against icu4s's ranges) |
| Charset detection | detection on samples in several charsets | `ucsdet_detect` |
| Numbers (en, de, ar, hi, ja) | decimal, currency, percent, compact short and long, scientific, skeleton, range, spelled out, ordinal | `LocalizedNumberFormatter`, `LocalizedNumberRangeFormatter`, `RuleBasedNumberFormat` |
| Plurals | the plural category of numbers, in several locales | `PluralRules::select` |
| Units | a measure, mixed units ("5 ft, 10 in"), conversion | `MeasureFormat`, units conversion |
| Dates | pattern formatting, the pattern generator (the best pattern for a skeleton), field sets, zone names (generic, specific), intervals, relative time ("in 3 days"), relative dates ("yesterday"); the Gregorian, Hebrew, Japanese and Chinese calendars | `SimpleDateFormat`, `DateTimePatternGenerator`, `DateIntervalFormat`, `RelativeDateTimeFormatter`, `Calendar` |
| Lists | 3 and 5 items: and, or, unit | `ListFormatter` |
| Display names | a language, a region, a whole locale | `LocaleDisplayNames` |
| Messages | plural and select: parsing, and formatting | `MessageFormat` |
| Alphabetic index | the buckets of 1,000 names | `AlphabeticIndex` |
| Genders | the gender of a list | `GenderInfo` |

## Range lists against tries (decision 173; the user, 2026-11-24)

13 enumerated properties are stored as lists of ranges, not tries, to save 82 KB of data (Block, Script, Bidi_Class,
the combining classes, East_Asian_Width, the four quick-check properties and others); a lookup is a binary search,
8–12 ns against 2.7 ns for a trie. The user: "For the time being, lets keep size improvement over the speed here", and
"We may need to make decision here if we can't reach the ICU4C numbers." So:

- S1 has a row for each of the 13 properties alone (a lookup over the code points of the texts, against
  `u_getIntPropertyValue`), and the same lookups of a trie property (General_Category) as the reference.
- In S2, for each component that reads one of them per character (StringPrep: Bidi_Class; transliteration: Script;
  others the profile shows), measure how much of its time the lookups take. If the component cannot reach ICU4C's time
  because of them, do not change the storage: write it as a question for the user, with the bytes a trie would add
  (for example Script: about +16 KB) and the nanoseconds it would save, measured.

Estimate: 3–4 hours; the first full table is the baseline of S2.
