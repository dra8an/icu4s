# Text joined from pieces: where icu4s builds a text piece by piece (overnight T32, 2026-12-11)

The user, 2026-12-11: "can you try to find if we are doing the same error with joining pieces elsewhere?" (T31 found it in
`NumberWriter`: a `String` appended for each digit and separator, after swift-foundation PR 2515 wrote its numbers once into
a text of known size).

**How.** Each row of `Tests/Benchmark` that is 10% or more slower than ICU4C (110 rows of
`Verification/benchmarks/speed-icu4c.txt`, after T31) was run alone (`BENCH_LOOP`) and sampled for 2 seconds (`sample`).
The share is the part of the row's samples inside the standard library's text building (`_StringGuts.append` and its
growing, `String.append`, `+`, `joined`, string interpolation), with the icu4s function that called it.
(`joined_pieces_survey.py` in this folder; it reads the committed speed table and the release benchmark.) A static
search for `+=` alone finds hundreds of places, most of them not on a path that runs per call; the profile finds the
ones that cost.

| Share | Row | icu4s / ICU4C | Where (samples) |
|---:|---|---:|---|
| 36.6% | `number.range.ar` | 1.31 | specialized NumberPiecesWriter.range(_:_:_:) (339); icuSimpleFormat(_:_:) (41); specialized NumberPiecesWriter.formatRange(_:_:asIs:collapse:identityFallback:) (24) |
| 28.7% | `segmentation.grapheme.ar` | 1.33 | (the benchmark's own code) |
| 27.1% | `case.upper.el` | 1.94 | CaseMapper.greekUppercase(_:) (393) |
| 26.2% | `date.interval.yMMMd.ar` | 1.30 | DatePatternFormatter.format(_:_:zone:capitalization:) (233); DateIntervalSkeletonFormatter.format(_:_:zone:) (112); DateIntervalSkeletonFormatter.format(fromSecondsSince1970:toSecondsSince1970:in:) (4) |
| 25.8% | `units.meter.short.en` | 1.29 | NumberWriter.withAffixes(_:_:exponent:) (183); icuSimpleFormat(_:_:) (161); NumberWriter.assemble(_:padding:) (17) |
| 23.8% | `segmentation.grapheme.en` | 1.45 | (the benchmark's own code) |
| 23.5% | `units.meter.long.de` | 1.33 | icuSimpleFormat(_:_:) (182); NumberWriter.withAffixes(_:_:exponent:) (139); NumberWriter.assemble(_:padding:) (12) |
| 23.5% | `selector.select` | 1.26 | (the benchmark's own code) |
| 22.8% | `names.name` | 1.26 | CharacterNames.name(of:) (315) |
| 22.6% | `units.meter.short.ja` | 1.36 | NumberWriter.withAffixes(_:_:exponent:) (164); icuSimpleFormat(_:_:) (147); NumberWriter.assemble(_:padding:) (13) |
| 22.2% | `units.meter.long.en` | 1.36 | icuSimpleFormat(_:_:) (161); NumberWriter.withAffixes(_:_:exponent:) (129); NumberWriter.assemble(_:padding:) (24) |
| 22.0% | `units.meter.short.de` | 1.28 | NumberWriter.withAffixes(_:_:exponent:) (155); icuSimpleFormat(_:_:) (136); NumberWriter.assemble(_:padding:) (18) |
| 21.8% | `segmentation.grapheme.th` | 1.24 | (the benchmark's own code) |
| 20.1% | `units.meter.long.ja` | 1.44 | icuSimpleFormat(_:_:) (139); NumberWriter.withAffixes(_:_:exponent:) (135); NumberWriter.assemble(_:padding:) (10) |
| 19.3% | `segmentation.grapheme.ja` | 1.24 | (the benchmark's own code) |
| 19.1% | `segmentation.line.ja` | 1.20 | (the benchmark's own code) |
| 16.1% | `number.options.en` | 1.25 | NumberWriter.withAffixes(_:_:exponent:) (207); NumberWriter.assemble(_:padding:) (23) |
| 15.1% | `number.options.hi` | 1.23 | NumberWriter.withAffixes(_:_:exponent:) (202); NumberWriter.assemble(_:padding:) (13) |
| 15.1% | `message.plural.de` | 1.68 | specialized MessageFormat.format(_:_:_:_:) (82); MessageFormat.format(_:_:_:_:) (70); MessageFormat.format(_:) (60) |
| 15.1% | `date.calendar.japanese.en` | 1.12 | DatePatternFormatter.format(_:_:zone:capitalization:) (208); DatePatternFormatter.format(secondsSince1970:in:) (16) |
| 15.0% | `number.options.ar` | 1.42 | NumberWriter.withAffixes(_:_:exponent:) (194); NumberWriter.assemble(_:padding:) (21) |
| 14.8% | `segmentation.grapheme.zh` | 1.16 | (the benchmark's own code) |
| 14.6% | `number.options.de` | 1.28 | NumberWriter.withAffixes(_:_:exponent:) (189); NumberWriter.assemble(_:padding:) (18) |
| 14.1% | `number.options.ja` | 1.22 | NumberWriter.withAffixes(_:_:exponent:) (181); NumberWriter.assemble(_:padding:) (19) |
| 13.8% | `segmentation.line.zh` | 1.16 | (the benchmark's own code) |
| 13.8% | `message.plural.ar` | 1.12 | specialized MessageFormat.format(_:_:_:_:) (76); MessageFormat.format(_:) (71); MessageFormat.format(_:_:_:_:) (53) |
| 13.6% | `segmentation.grapheme.hi` | 1.19 | (the benchmark's own code) |
| 12.8% | `message.plural.en` | 1.67 | specialized MessageFormat.format(_:_:_:_:) (63); MessageFormat.format(_:_:_:_:) (59); MessageFormat.format(_:) (57) |
| 12.4% | `message.plural.ru` | 1.54 | MessageFormat.format(_:_:_:_:) (60); MessageFormat.format(_:) (60); specialized MessageFormat.format(_:_:_:_:) (54) |
| 11.5% | `date.zone.short.en` | 1.28 | ZoneNameFormat.text(_:_:_:zone:locale:digits:) (82); icuSimpleFormat(_:_:) (61); ZoneNames.localizedGMT(_:short:) (14) |
| 11.0% | `date.zone.short.ja` | 1.35 | ZoneNameFormat.text(_:_:_:zone:locale:digits:) (64); icuSimpleFormat(_:_:) (62); ZoneNames.localizedGMT(_:short:) (25) |
| 9.9% | `date.zone.short.de` | 1.30 | ZoneNameFormat.text(_:_:_:zone:locale:digits:) (66); icuSimpleFormat(_:_:) (54); ZoneNames.localizedGMT(_:short:) (19) |
| 8.0% | `date.zone.location.ja` | 1.48 | icuSimpleFormat(_:_:) (108); DatePatternFormatter.format(_:_:zone:capitalization:) (9); ZoneNames.regionName(_:) (2) |
| 7.8% | `segmentation.word.en` | 1.34 | (the benchmark's own code) |
| 7.6% | `segmentation.line.en` | 1.33 | (the benchmark's own code) |
| 7.6% | `date.zone.location.de` | 1.61 | icuSimpleFormat(_:_:) (96); DatePatternFormatter.format(_:_:zone:capitalization:) (11); ZoneNames.regionName(_:) (4) |
| 7.3% | `translit.any-latin-ascii.ar` | 1.51 | specialized static Chars.string(_:) (94) |
| 7.2% | `segmentation.word.ar` | 1.15 | (the benchmark's own code) |
| 7.0% | `date.zone.location.en` | 1.56 | icuSimpleFormat(_:_:) (84); DatePatternFormatter.format(_:_:zone:capitalization:) (7); ZoneNames.genericLocation(of:index:) (6) |
| 6.9% | `translit.any-latin-ascii.ru` | 1.40 | specialized static Chars.string(_:) (96) |
| 6.5% | `segmentation.line.hi` | 1.16 | (the benchmark's own code) |
| 6.4% | `segmentation.word.hi` | 1.18 | (the benchmark's own code) |
| 6.3% | `segmentation.sentence.zh` | 1.16 | (the benchmark's own code) |
| 6.2% | `segmentation.sentence.ja` | 1.14 | (the benchmark's own code) |
| 6.1% | `relative.day.auto.en` | 1.26 | RelativeTimeFormatter.format(_:) (87) |
| 5.9% | `units.identifier` | 1.89 | MeasureUnitImpl.serialized() (47); SingleUnit.identifier.getter (18); MeasureUnit.identifier.getter (6) |
| 5.9% | `segmentation.sentence.hi` | 1.15 | (the benchmark's own code) |
| 5.9% | `segmentation.line.ar` | 1.13 | (the benchmark's own code) |
| 5.6% | `relative.day.auto.de` | 1.24 | RelativeTimeFormatter.format(_:) (78) |
| 5.4% | `segmentation.sentence.ar` | 1.12 | (the benchmark's own code) |
| 5.2% | `segmentation.sentence.en` | 1.36 | (the benchmark's own code) |
| 5.0% | `date.zone.long.ja` | 1.21 | ZoneNameFormat.text(_:_:_:zone:locale:digits:) (64); DatePatternFormatter.format(_:_:zone:capitalization:) (7); DatePatternFormatter.zoneText(_:_:_:_:) (2) |
| 4.9% | `translit.any-latin-ascii.hi` | 1.52 | specialized static Chars.string(_:) (66) |
| 4.8% | `translit.any-latin-ascii.el` | 1.46 | specialized static Chars.string(_:) (71) |
| 4.7% | `segmentation.sentence.th` | 1.16 | (the benchmark's own code) |
| 4.7% | `relative.day.auto.ja` | 1.36 | RelativeTimeFormatter.format(_:) (64) |
| 4.2% | `segmentation.word.th` | 1.35 | (the benchmark's own code) |
| 4.1% | `segmentation.line.th` | 1.33 | (the benchmark's own code) |
| 3.8% | `segmentation.word.zh` | 1.42 | (the benchmark's own code) |
| 3.8% | `number.rule.en-armn` | 1.50 | specialized static RuleNumbers.scaledDigits(_:fraction:) (35); DecimalQuantity.doubleValue.getter (16); NumberOptionsFormatter.formatChecked(_:asIs:) (3) |
| 3.6% | `segmentation.word.ja` | 1.22 | (the benchmark's own code) |
| 2.3% | `number.rule.ja-jpan` | 1.54 | specialized static RuleNumbers.fractionDigits(_:) (19); DecimalQuantity.doubleValue.getter (13); NumberOptionsFormatter.formatChecked(_:asIs:) (1) |
| 1.9% | `number.rule.zh-hant` | 1.54 | specialized static RuleNumbers.fractionDigits(_:) (18); DecimalQuantity.doubleValue.getter (10) |

**No text building in the samples** (their time is elsewhere): `stringprep.nameprep.ru`, `stringprep.nameprep.ja`, `spoof.skeleton.ru`, `spoof.skeleton.el`, `spoof.bidiskeleton.he`, `spoof.bidiskeleton.ar`, `normalization.nfkd.composed.vi`, `normalization.nfkc.decomposed.vi`, `normalization.nfkc.decomposed.ko`, `normalization.nfkc.decomposed.hi`, `normalization.nfkc.composed.hi`, `normalization.nfd.composed.vi`, `normalization.nfc.decomposed.vi`, `normalization.nfc.decomposed.ko`, `normalization.isnfc.composed.hi`, `idna.tounicode.ru`, `idna.tounicode.ja`, `idna.tounicode.de`, `idna.tounicode.ar`, `idna.toascii.ru`, `idna.toascii.ja`, `idna.toascii.de`, `idna.toascii.ar`, `converter.encode.windows-1252`, `converter.encode.UTF-16LE`, `converter.encode.Shift_JIS`, `converter.encode.ISO-8859-1`, `converter.encode.ISO-2022-JP`, `converter.encode.GB18030`, `converter.encode.EUC-KR`, `converter.encode.Big5`, `converter.decode.ISO-2022-JP`, `collation.sortkey.zh`, `collation.sortkey.ja`, `collation.search.ru`, `case.upper.ru`, `case.lower.tr`, `case.lower.ru`, `case.lower.en`, `case.lower.el`, `case.lower.de`, `bidi.reorder.he`, `bidi.reorder.ar`, `alphaindex.bucket.ru`, `alphaindex.bucket.ja`, `alphaindex.bucket.en`, `alphaindex.bucket.de`.

## What it says

- The shared pieces first: `icuSimpleFormat` (Core's `{0} {1}` filler: units, number ranges, zone names, lists, relative
  dates, locale names, intervals) and `NumberWriter.withAffixes` (every number).
- Then the writers of one component each: `NumberPiecesWriter.range` (37% of a range), `DatePatternFormatter.format`
  (15–26% of an interval or a date in another calendar), `CaseMapper.greekUppercase` (27%), `CharacterNames.name(of:)`
  (23%), `MessageFormat.format` (13–15%), `ZoneNameFormat.text` (10%), the transliterator's `Chars.string` (5–7%),
  `RelativeTimeFormatter.format` (5–6%), `MeasureUnitImpl.serialized` (6%).
- Segmentation's `offsets(_:_:)` and the selector and name rows are the benchmark's own code (it collects the results
  into arrays and strings), not the library.

## The fixes (in the order of what they cost the user)

Each measured against the code before T32 (`Tests/Benchmark`, best of 3; size with `Scripts/app-size.py`, a worktree of
the commit before as the reference), each checked with its component of `Scripts/verify-icu4c.sh` (all as committed).

| Place | What changed | Speed | Size | Kept? |
|---|---|---|---|---|
| `NumberRanges` (`range`, `rangePattern`) | the result joined once into a text of its exact size (with Numbers' `copyUTF8`, out of line once), not with `+` step by step; the range pattern looked up without an array and a lazy map | `number.range` ▲ 1.15× (de, en, ja), ▲ 1.03× (ar); now faster than ICU4C in de, en, ja (523–542 ns against 568–575) | number-range app +1,284 (in line at two places it was +3,012) | **yes** (4f3bef90) |
| `CaseMapper.greekUppercase` | UTF-8 written into a temporary buffer with `encodeUTF8`, as the other languages' fast path does, not a scalar at a time; the body out of line (the buffer's stack and heap paths would each get a copy) | `case.upper.el` ▲ 1.62× (182 → 114 ns; ICU4C 94: was ▼ 1.94×, now ▼ 1.21×) | casemap app +1,232 (+3,740 with the body twice) | **yes** (ec983625) |
| `Transliteration` (`Chars.string`) | a text of valid scalars made with Core's `string(fromScalars:)` (one pass of UTF-8), not a scalar at a time; a text with surrogates from escapes keeps the old path | `translit.any-latin-ascii` ▲ 1.06–1.12× | about +560 (the app also carries the Greek change); normalization, IDNA, spoof, StringPrep unchanged (extending Core's function for surrogates instead added 120 bytes to each of them for nothing) | **yes** (d394020e) |
| `icuSimpleFormat` (Core) | walked as bytes twice (the size, then the text written once), with overloads for 1 and 2 values (no array) | units ▲ 1.08–1.12×, zone locations ▲ 1.04–1.11×, short zone names ▲ 1.03–1.06× | **+1.2 KB in every app** (Core's package code ships in all of them; +1.8 KB at first): the reference app, which formats nothing, 57,682 → 58,892 | **no**: decision 190 forbids code in apps that do not use it. Reserving the room before the old appends instead (+168 bytes) gained nothing (▼ 1.01×). For the user |
| `DatePatternFormatter.format` | (1) the room reserved from the pattern; (2) the pieces written into a 256-byte buffer | (1) ▼ 1.06× (a date that fits a small string was made to allocate); (2) long patterns ▲ 1.02–1.12×, short ones, intervals and zones ▼ 1.02–1.13× | | **no**: slower overall |
| `NumberWriter.withAffixes` | prefix, number, exponent and suffix written into one buffer (T31's first version) | no measurable gain over appending with room reserved | +1 KB in every number app | **no** (T31) |
| `MessageFormat.format`, `ZoneNameFormat.text`, `RelativeTimeFormatter.format` | read: they already reserve their room or join 2–4 pieces | | | not changed: the pattern of the fixes above (many tiny pieces, a digit or a scalar at a time) is not there |
| `CharacterNames.name(of:)` | read: names are already written into a stack buffer; the appends are in the names of the ranges ("CJK UNIFIED IDEOGRAPH-" and hex), a few ns | | | not changed |

**Where else a text is built a scalar at a time** (`String.UnicodeScalarView()`), not in any row's profile, so not
changed: case mapping's slow paths (by code points: a text that is not contiguous UTF-8) and `fold`, title case of a
segment, normalization's slow path, the splitting of marked range patterns, the parsing of number patterns and styles
(made once per formatter), spelled-out rule syntax (made once), StringPrep's spans, person names, display names'
capitalization, the CJ dictionary's fragments.

**What the survey teaches**: writing once into a text of known size pays where a text is made of many tiny pieces (a
digit, a scalar at a time: numbers in T31, Greek, transliteration), not where it is a few medium ones (dates, messages,
zone names), and only when the size is exact (an upper bound above 15 bytes makes short texts allocate). Every such
change must keep its code out of line once (closures inlined at each use, or on both paths of a temporary buffer, cost
1–3 KB) and away from Core (its package code is in every app).
