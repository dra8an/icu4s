# The code review of 2026-12-02 (overnight T16)

`/code-review high 76f384c..HEAD` (everything since the review of 2026-11-29: the run review of 12-01, the night's
T1–T11, the review of 12-02, and tonight's T12–T15), run at 19:29 on 0b4eedc. The reviewer read the diff of
`Sources/`, `DataBuild/`, `Package.swift` and `Scripts/` and the code around each change; it built nothing and ran no
tests. Its findings, as it reported them, then what was done with each (below).

| # | Severity | Where | Finding |
|---|---|---|---|
| 1 | important | Sources/DataKit/Tool.swift:864 | The literal scan takes the string literal at the start of an argument without checking that the argument ends after it: `Converter(named: "windows-" + code)` is read as "windows-", and the app gets no table and no note. The same gap for `UnicodeSet(pattern:)`. |
| 2 | important | Sources/DataKit/Tool.swift:718 | The manifest key `stateful` (the hook of StatefulConverters) is set only when the app's data has the kind converters: an app that links AllConverters and opens UTF-7, SCSU, BOCU-1 or ISCII by name through `ConverterNames` alone (no tables) may get nil, where before T11 it got the converter. |
| 3 | important | Sources/SentenceAbbreviations/SentenceAbbreviations.swift:133 | ICU4C's forward walk ends with USTRINGTRIE_MATCHES (any result but NO_MATCH, NO_VALUE too): when the text ends inside a longer abbreviation ("... a Ph.D" at the end), ICU4C suppresses the break, icu4s keeps it. |
| 4 | nit | Sources/DataKit/Tool.swift:451 | An empty name in `{"keys": {"converter": [""]}}` traps (split gives []). |
| 5 | nit | Sources/DataKit/Tool.swift:723 | `["*", "Shift_JIS"]` ships only Shift_JIS ("*" mixed with names is taken as a name). |
| 6 | nit | Sources/RelativeDateStyles/RelativeDateStyle.swift:130 | Setting `DatePatternFormatter.capitalization` builds a new DatePatternState (an allocation) on every format with a time part; the same for `NumberOptionsFormatter.format(_:asIs:)` when `writesAsIs` differs. |
| 7 | nit | Sources/icu4s-data/Hooks.swift:24 | The new hook was put between a `///` comment and its function: the comment now describes the wrong function. |

## What was done

| # | Done | Check |
|---|---|---|
| 1 | Fixed: a literal counts only as the whole argument (white space, then "," or ")"); `Tool.stringLiteral(_:wholeArgument:)`, for converter names and patterns alike. | New cases in `theScanOfTheAppsSources` and `theScanOfTheConvertersThatTheAppNames` (`"windows-" + code` is not literal: all tables). |
| 2 | Real (the data of an app with only `ConverterNames.table` has no kind converters, so the key `stateful` was never set): the key is set on converters/names too, and the hook is written when either kind says so. | New size case `converter-utf7-names` (AllConverters, `Converter(named:names:)` with no tables): UTF-7 and SCSU open; its manifest has converters/names with stateful on. |
| 3 | Real, checked against ICU4C 80 (a small program, `BreakIterator::createSentenceInstance("en@ss=standard")`): "He is a Ph.D" has no break after "Ph.". The forward walk now ends as ICU4C's: an exception unless the last code point read matched nothing. | New test `abbreviationAtTheEndOfTheText` with ICU4C's boundaries of 5 texts; `verify-icu4c.sh segmentation` as committed (its 63,630 sentence lines had no such text). |
| 4 | Fixed: the name's base is read without trapping; an empty name is "not a converter of the data". | — |
| 5 | Fixed: "*" among the names ships all. | — |
| 6 | Real: both per-call paths now pass the setting as a parameter (`format(fields, zone, capitalization:)`; `writesAsIs` through `pieces`/`round` as `asIs`), with a copy kept only for a formatter with a conversion of units, which reads the setting through the formatter it hands the conversion. | Benchmark A/B (`number`, `date.relative`, `relative`, `units` rows, 56): numbers 0.93–1.01 of before (most 0.94–0.98), relative.day.auto de 0.88, en 0.90; size +152 bytes in a units or message app, +238 in a relative style app (decision 190: well over 5% per KB); `verify-icu4c.sh numbers units messageformat` as committed. |
| 7 | Fixed: each hook its own `///` comment. | — |

Tests after the fixes: DataKitTests 31, the number, unit, relative-date and segmentation suites (264 + 67), all pass.
