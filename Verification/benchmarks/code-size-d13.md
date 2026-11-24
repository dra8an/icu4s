# Code size, measured only (overnight D13, decision 175)

Made by `python3 -I -B Scripts/app-size.py --label d13-normal --map <cases>` and the same with `--no-exported-symbols` (files: `Verification/benchmarks/app-size-d13-*.txt`). Each app is built clean in release, with the data of the locale de, and stripped. *Content* is the sum of the sections of the binary (code and data, without the 16 KB page steps); *file* is the stripped file.

## 1. What `-Wl,-no_exported_symbols` saves

| App | File | File with the flag | Saved | Content | Content with the flag |
|---|---:|---:|---:|---:|---:|
| reference | 132,672 | 127,664 | 5008 | 75,006 | 75,006 |
| nfc | 203,280 | 194,112 | 9168 | 143,571 | 143,571 |
| collation | 959,808 | 941,968 | 17840 | 902,630 | 902,630 |
| list | 152,096 | 146,112 | 5984 | 90,321 | 90,321 |
| idna | 309,584 | 297,680 | 11904 | 246,613 | 246,613 |
| message | 672,176 | 626,768 | 45408 | 571,066 | 571,066 |
| charset | 184,944 | 178,528 | 6416 | 129,632 | 129,632 |
| bidi | 187,600 | 179,504 | 8096 | 135,399 | 135,399 |
| property | 210,576 | 197,632 | 12944 | 146,750 | 146,750 |
| translit-greek | 676,480 | 652,096 | 24384 | 608,441 | 608,441 |
| translit-any | 1,006,768 | 982,336 | 24432 | 936,437 | 936,437 |

**The flag removes only the table of exported symbols** (the export trie in `__LINKEDIT`): 5 to 45 KB of each file, the most in the message app, whose formatters have many public names. **The content is the same to the byte**: no code or data goes away. So the code that an app keeps but does not call is not kept because Swift exports it; the linker's dead stripping already removed what nothing reaches. What remains is reached, mostly through type metadata, witness tables and the initializers of globals (one public conformance or one global table brings its whole closure).

**Why unused public code stays:** the Swift compiler marks every external symbol of a module (public, `package`, `@usableFromInline`) `[no dead strip]` in the module's object file (`nm -m`: 161 such symbols in Normalization.o, among them `appendDecomposition`, `cccAndDecomposition`, `fullDecompositionCount`). The linker must keep them and all they reach, whatever the export table says; in the Greek-Latin app its dead stripping removed only 2.6 KB (1,612 symbols, mostly literal strings). Internal symbols are not marked and go when nothing calls them. Only the frontend flag `-internalize-at-link` (Scripts/bench-numbers.py `--internalize`: a diagnostic, not shippable) lifts the mark. This is why the library keeps optional code out of apps with `@_alwaysEmitIntoClient` (the body is compiled into the app that calls it, and is not an external symbol of the module) and avoids `package` helpers that only optional code uses (decisions 155, 167, 169, 170, 171).

An app can set the flag itself (an executable that no plugin looks into does not need its exports); it is a setting of the app, not of the library, so icu4s's size numbers stay without it (the rule: measure what ships).

## 2. What each module costs in a transliteration app

From the linker's map (`--map`: each symbol's size, by the module of its object file; BenchICUData is the app's data, `other` the Swift runtime glue and the linker's own).

**reference** (content 75,006 bytes):

| Module | Bytes |
|---|---:|
| Core | 65,652 |
| BenchICUData | 5,994 |
| other | 2,764 |
| Bench | 528 |

**translit-greek** (content 608,441 bytes):

| Module | Bytes |
|---|---:|
| BenchICUData | 180,934 |
| Transliteration | 174,915 |
| Core | 65,668 |
| UnicodeSets | 62,003 |
| UnicodeProperties | 45,898 |
| Normalization | 29,979 |
| CaseMapping | 21,598 |
| Segmentation | 16,652 |
| other | 7,592 |
| Bench | 897 |

**translit-any** (content 936,437 bytes):

| Module | Bytes |
|---|---:|
| BenchICUData | 508,946 |
| Transliteration | 174,915 |
| Core | 65,668 |
| UnicodeSets | 62,003 |
| UnicodeProperties | 45,898 |
| Normalization | 29,979 |
| CaseMapping | 21,598 |
| Segmentation | 16,652 |
| other | 7,592 |
| Bench | 895 |

**collation** (content 902,630 bytes):

| Module | Bytes |
|---|---:|
| BenchICUData | 645,936 |
| Collation | 154,652 |
| Core | 65,668 |
| Normalization | 29,963 |
| other | 4,912 |
| Bench | 748 |

**message** (content 571,066 bytes):

| Module | Bytes |
|---|---:|
| DatePatterns | 173,600 |
| NumberSkeletons | 85,975 |
| Numbers | 85,404 |
| Core | 65,708 |
| MessageFormats | 62,060 |
| Currencies | 24,443 |
| Plurals | 23,512 |
| CompactNumbers | 21,289 |
| BenchICUData | 16,531 |
| other | 9,684 |
| Bench | 1,748 |

A transliteration app (Greek-Latin) carries 431 KB of code: Transliteration 175 KB, Core 66 KB, UnicodeSets 62 KB, UnicodeProperties 46 KB, Normalization 30 KB, CaseMapping 22 KB, Segmentation 17 KB; the rules engine needs all of them (sets, properties, normalization, case mapping and word breaks are the building blocks of the rules). Any-Latin adds only data (328 KB: the rules of every script).

## 3. Core in every app: 65 KB

The reference app only names a region by a locale identifier (`RegionNames.regions.names(inLocaleIdentifier:)`), and carries 65,652 bytes of Core: the parsing of identifiers and their keywords (`LocaleKeywords.init` 5 KB, the tables of legacy keys and calendar aliases), the region preferences, and also the digits of numbering systems (`Digits.roman` 1.7 KB, `Digits.hebrew` 1.3 KB, `Digits.byRules`, the list of numbering system names), which naming a region does not need. **A finding for the user's review:** Core could be split so that an app that only names things does not carry the number pieces (about 10 KB by the symbols' names), or the path from the identifier to the numbering systems could be cut; not changed tonight (measured only, as the plan says).
