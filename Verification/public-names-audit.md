# Who named each public type and initializer label (overnight T29, 2026-12-10)

For the user's review, one by one (the D4 review, 2026-12-10: `CodeNames` had been named alone in the run of 2026-11-17 and never
asked; the user: "I am worried now that you made similar decisions and I didnt catch them"). **No renames and no name suggestions
here**: the list says who named what, when, and what ICU4C and ICU4X call the same thing.

**In short.** Of the 380 public names (234 types, 146 initializer label lists), **251 were chosen alone** and 183 of those were never
put to you (116 of them are names of my own, 42 only mentioned in a decision of yours about something else, 25 the same name as
ICU4X or ICU4C); 34 are H3's labels and 32 were recorded as chosen alone. You chose or approved 16 names in a decision about the
name, named 9 in your own messages, and approved 28 with a recommendation of mine that had them in it. The first section is
the one to go through: 116 names of my own (63 types, 53 initializers) that you were never asked about. The scripts that made
this list are in `/tmp/overnight-2026-12-10/t29/` (not kept).

**Corrected 2026-12-11.** The first version (2026-12-10) did not look in your `icu-swift`, where icu4s's calendar code comes from:
76 names (49 types, 27 initializers) that it listed as chosen alone are already there, in your code or your plan, and are now
in their own section, "From your icu-swift". Of them, 40 had been in the first section ("a name of my own").

## The review with the user (from 2026-12-11)

| Name | The user's answer |
|---|---|
| `DateStatus` (from icu-swift) | "I still dont like that name DateStatus" → "delete it": deleted with `dateStatus(_:)` and `alternativeDate(_:)` (decision 239) |
| `FixedMonthDateInner`, `GregorianDateInner` | kept ("fair enough, keep them"), after the comparison with ICU4X's one stored date type per calendar |
| `AlphabeticIndex.LabelType`, `BidiDirection`, `DetectedLanguage` | kept |
| `PlainTime.Error` | hidden: internal (decision 240) |

Where the review stopped (2026-12-11 17:00): batch 1 of the first section done (AlphabeticIndexes, Bidi, CalendarEngines,
CharsetDetection); batch 2 shown, not answered: `ConversionCallback`, `ConversionError`, `ConversionEscape`, `ConverterType`,
`ConverterUnicodeSet`, `UnicodeSetKind`, `PluralOperandsConvertible`, `DateStyle`, `SkeletonOptions` (all needed by public API:
keep or rename). Then the rest of the first section's types (DateTimeFormats on), its initializers, and sections 2–11.

## How it was made

- **The names**: the compiler's symbol graphs of every module (`swift package dump-symbol-graph --minimum-access-level public`,
  2026-12-10, at the commit of this file): every public struct, enum, class, protocol and type alias (234) and every public
  initializer (146 label lists; an initializer with a form for `LocaleIdentifier` and one for `String` is one row), in the
  modules of the products (not DataKit, TestSupport, the tools). All of them are public: an app sees them. `package` declarations
  are not listed (an app does not see them; decision 237: they ship like public code). Then the 162 data C types that an app
  sees through Core's `@_exported import CData` (D4 question 1), apart at the end.
- **When**: the first commit with the declaration (`git log -G` on `struct|enum|class|protocol|typealias Name`, any kind; for an
  initializer, its line as it is now, `git log -S`); a rename is followed back (the commit that removed the old declaration and
  added the new one) to the old name's first commit. **Your last message before it**: from the session's transcript, your own
  typed messages only (732), the time of the last one before the name's first commit, and how long before.
- **Who**, in this order:
  0. **from your icu-swift** (added 2026-12-11, after the user found `DateStatus` there): the same declaration (a nested
     name inside the same parent) or the same initializer label list of the same type in the code of `~/Projects/dra8an/icu-swift`
     in any of its 59 commits (2026-03-27 to 2026-04-23), or, for three names, in its plan (`Docs/Swift_Implementation_Plan.md`).
     icu4s took the calendar code from it on 2026-11-16. A name that was otherwise "chosen alone" is listed here instead; a
     name you named or decided keeps that row, with the icu-swift origin in its records;
  1. **you named it**: one of your messages has the name (an initializer: `Type(firstLabel:`) before the commit that made it
     (check the quote: it may be a question about a name I had proposed, "only DecimalParser?", or the plain word, "Gregorian
     calendar");
  2. **chosen alone (H3 labels)**: made by the H3 commits of 2026-11-24 (the 63 one-form initializers, decision 187, whose labels
     were chosen alone: `Verification/public-api-h3.md`);
  3. **in a decision of yours about the name**, **approved by you with a recommendation that named it**, or **chosen alone;
     only mentioned in a decision of yours about something else**: every row that a decision recording your answer names was
     read by hand (108 rows, 2026-12-10, against the decision's text): the decision is about the name (you chose or approved it:
     17), you approved a recommendation of mine that had the name in it ("yes, go with your recommendation", "go with 1 and 2":
     29; the name itself was not the question), or the decision only mentions it while deciding something else (62: in
     practice chosen alone, so listed second). The decision numbers are in each row;
  4. **chosen alone, recorded as such**: a decision says near the name, or in its title, that it was chosen alone ("chosen
     alone", "made alone", "mine", "for the user's review");
  5. **chosen alone; you used it later**: none of the above, but a later message of yours has the name;
  6. **chosen alone, never asked**: none of the above: no message of yours has the name, no decision of yours names it;
     split in two: **a name of my own**, and **the same name as ICU4X or ICU4C** (the last part of the name is that library's
     name for the same thing, or a name in one of your swift-foundation branches, not in Foundation's main). Initializers are
     all in the first (labels: no such check).
- **ICU4C, ICU4X**: the type that does the same job (each name checked in the clones `~/Projects/dra8an/icu` and
  `~/Projects/dra8an/icu4x`; "none" when there is none). For an initializer, see its type's row.

## Counts

| Who | Types | Initializers | All |
|---|---:|---:|---:|
| chosen alone, never asked (a name of my own) | 63 | 53 | 116 |
| chosen alone; only mentioned in a decision of yours about something else | 39 | 3 | 42 |
| chosen alone, never asked (the same name as ICU4X or ICU4C) | 25 | 0 | 25 |
| chosen alone (H3 labels, decision 187) | 0 | 34 | 34 |
| chosen alone, recorded as such | 18 | 14 | 32 |
| chosen alone; you used it later | 0 | 2 | 2 |
| approved by you with a recommendation that named it | 17 | 11 | 28 |
| in a decision of yours about the name | 16 | 0 | 16 |
| you named it | 6 | 2 | 8 |
| you named it (its old name) | 1 | 0 | 1 |
| from your icu-swift (the same name in its code, or in its plan, before icu4s had it) | 49 | 27 | 76 |
| **all** | **234** | **146** | **380** |

By module (types and initializers): never asked / chosen alone, recorded (H3 and others) / you used it later / in a decision of yours / you named it / from your icu-swift.

| Module | never asked | recorded alone | used later | your decision | you named | your icu-swift | all |
|---|---:|---:|---:|---:|---:|---:|---:|
| AlphabeticIndexes | 2 | 2 | 0 | 0 | 0 | 0 | 4 |
| Bidi | 6 | 0 | 0 | 0 | 0 | 0 | 6 |
| CalendarEngines | 7 | 0 | 0 | 2 | 2 | 69 | 80 |
| CaseMapping | 2 | 3 | 0 | 0 | 0 | 0 | 6 |
| CharsetDetection | 1 | 4 | 0 | 0 | 0 | 0 | 5 |
| Collation | 9 | 2 | 0 | 0 | 0 | 0 | 11 |
| CompactNumbers | 1 | 0 | 0 | 1 | 0 | 0 | 2 |
| Converters | 7 | 0 | 0 | 0 | 0 | 0 | 9 |
| Core | 3 | 0 | 0 | 0 | 0 | 0 | 3 |
| Currencies | 2 | 0 | 0 | 1 | 0 | 0 | 3 |
| CurrencyParsing | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| DateIntervals | 2 | 2 | 0 | 0 | 0 | 0 | 5 |
| DateParsing | 3 | 0 | 0 | 0 | 0 | 0 | 3 |
| DatePatternParsing | 3 | 1 | 0 | 0 | 0 | 0 | 4 |
| DatePatterns | 4 | 11 | 0 | 0 | 1 | 2 | 19 |
| DateTimeFormats | 18 | 1 | 0 | 2 | 0 | 0 | 21 |
| DateTimeParsing | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| Dates | 0 | 0 | 0 | 0 | 0 | 4 | 4 |
| DisplayNames | 3 | 0 | 0 | 3 | 0 | 0 | 9 |
| Durations | 2 | 0 | 0 | 0 | 0 | 0 | 5 |
| Genders | 3 | 0 | 0 | 1 | 0 | 0 | 5 |
| IDNA | 4 | 0 | 0 | 0 | 1 | 0 | 7 |
| Lists | 3 | 0 | 0 | 0 | 1 | 0 | 4 |
| LocaleNames | 0 | 1 | 0 | 1 | 0 | 0 | 2 |
| Locales | 3 | 0 | 0 | 0 | 1 | 0 | 4 |
| MeasureUnits | 2 | 1 | 0 | 0 | 0 | 0 | 4 |
| MessageFormats | 1 | 2 | 0 | 0 | 0 | 0 | 4 |
| Normalization | 1 | 2 | 0 | 0 | 0 | 0 | 4 |
| NumberParsing | 3 | 0 | 0 | 0 | 1 | 0 | 4 |
| NumberRanges | 2 | 0 | 0 | 0 | 0 | 0 | 2 |
| NumberSkeletons | 8 | 11 | 0 | 0 | 0 | 0 | 21 |
| Numbers | 11 | 0 | 2 | 4 | 1 | 0 | 18 |
| PersonNames | 9 | 0 | 0 | 0 | 0 | 0 | 9 |
| Plurals | 2 | 1 | 0 | 0 | 0 | 0 | 3 |
| RelativeDateStyles | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| RelativeDates | 10 | 1 | 0 | 0 | 0 | 1 | 12 |
| Segmentation | 2 | 8 | 0 | 0 | 0 | 0 | 11 |
| SentenceAbbreviations | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| SpelledOutNumbers | 7 | 0 | 0 | 0 | 0 | 0 | 8 |
| Spoof | 5 | 1 | 0 | 0 | 0 | 0 | 6 |
| SpoofBidi | 0 | 0 | 0 | 0 | 0 | 0 | 1 |
| StringPrep | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| TableConverters | 3 | 0 | 0 | 0 | 1 | 0 | 4 |
| Transliteration | 7 | 0 | 0 | 0 | 0 | 0 | 7 |
| UnicodeNames | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| UnicodeProperties | 7 | 0 | 0 | 0 | 0 | 0 | 11 |
| UnicodePropertyNames | 1 | 0 | 0 | 0 | 0 | 0 | 2 |
| UnicodePropertySource | 1 | 1 | 0 | 0 | 0 | 0 | 2 |
| UnicodeSets | 3 | 1 | 0 | 0 | 0 | 0 | 5 |
| UnicodeSetsRegex | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| Units | 2 | 5 | 0 | 1 | 0 | 0 | 8 |
| ZonedDateParsing | 1 | 0 | 0 | 0 | 0 | 0 | 1 |

Of the 209 names chosen alone, 96 were first committed while you were away (no message of yours in the hour before).

## 1. Chosen alone, never asked (a name of my own) (63 types, 53 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| AlphabeticIndexes | `AlphabeticIndex.LabelType` | enum | 88967eec 2026-11-20 20:06 M5: the alphabetic index in the module AlphabeticIndexes, IC |  | 2026-11-20 19:01, 1.1 h before |  | UAlphabeticIndexLabelType | none |  |
| Bidi | `BidiDirection` | enum | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio |  | 2026-11-20 19:01, 0.2 h before |  | UBiDiDirection | unicode_bidi::Direction (crate unicode-bidi, not ICU4X) |  |
| CalendarEngines | `FixedMonthDateInner` | struct | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w |  | 2026-11-19 16:29, 0.3 h before |  | none | none (internal) |  |
| CalendarEngines | `GregorianDateInner` | struct | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati |  | 2026-11-19 16:29, 0.6 h before |  | none | none (internal) |  |
| CalendarEngines | `PlainTime.Error` (internal, decision 240) | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | none (RangeError) |  |
| CharsetDetection | `DetectedLanguage` | enum | 7c973d04 2026-11-23 18:42 CharsetDetection: typed results of plain values (decision 17 |  | 2026-11-23 17:21, 1.4 h before | decisions 172 | none (a language string) | none |  |
| Converters | `ConversionCallback` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConversionCallback (64c6424a) | 2026-11-16 17:02, 10.6 h before |  | UConverterToUCallback / FromUCallback | none |  |
| Converters | `ConversionError` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConversionError (64c6424a) | 2026-11-16 17:02, 10.6 h before |  | UErrorCode (U_INVALID_CHAR_FOUND, ...) | none |  |
| Converters | `ConversionEscape` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConversionEscape (64c6424a) | 2026-11-16 17:02, 10.6 h before |  | UCNV_ESCAPE_* (the escape callbacks' contexts) | none |  |
| Converters | `ConverterType` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConverterType (64c6424a) | 2026-11-18 09:21, 1.5 h before |  | UConverterType | none |  |
| Converters | `ConverterUnicodeSet` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConverterUnicodeSet (64c6424a) | 2026-11-18 09:21, 1.2 h before |  | none (ucnv_getUnicodeSet's result) | none |  |
| Converters | `UnicodeSetKind` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUUnicodeSetKind (64c6424a) | 2026-11-18 09:21, 1.2 h before |  | UConverterUnicodeSet | none |  |
| Core | `PluralOperandsConvertible` | protocol | dc4e7052 2026-11-20 16:23 Split the core: DatePatterns and Plurals out of Core (decisi |  | 2026-11-20 16:17, 0.1 h before | decisions 123 | none | none (Into<PluralOperands>) |  |
| DatePatterns | `DateStyle` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUDateStyle (64c6424a) | 2026-11-16 17:02, 0.5 h before |  | DateFormat::EStyle | none (field set lengths) |  |
| DatePatterns | `SkeletonOptions` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUSkeletonOptions (64c6424a) | 2026-11-16 17:02, 1.8 h before |  | UDateTimePatternMatchOptions | none |  |
| DateTimeFormats | `FieldSet` | protocol | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | DateTimeMarkers (trait) |  |
| DateTimeFormats | `FieldSetAlignment` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | Alignment |  |
| DateTimeFormats | `FieldSetLength` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | Length |  |
| DateTimeFormats | `FieldSetSpec` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | builder::FieldSetBuilder |  |
| DateTimeFormats | `FormatsPlainDate` | protocol | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | none (GetField traits) |  |
| DateTimeFormats | `FormatsPlainDateTime` | protocol | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | none (GetField traits) |  |
| DateTimeFormats | `FormatsPlainTime` | protocol | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | none (GetField traits) |  |
| DateTimeFormats | `ZonedFieldSet` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | ZoneFieldSet / CompositeDateTimeFieldSet |  |
| DisplayNames | `DisplayNameCapitalization` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUDisplayNameCapitalization (64c6424a) | 2026-11-16 17:02, 9.7 h before |  | UDisplayContext (capitalization) | none (Style::Menu) |  |
| DisplayNames | `DisplayNameOptions` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUDisplayNameOptions (64c6424a) | 2026-11-16 17:02, 9.7 h before |  | UDisplayContext[] (createInstance's contexts) | DisplayNamesOptions |  |
| Durations | `DurationFormatter.Style` | enum | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende |  | 2026-11-20 19:01, 1.3 h before |  | UMeasureFormatWidth | BaseStyle (experimental) |  |
| Genders | `ListGender.Style` | enum | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende |  | 2026-11-20 19:01, 1.3 h before |  | none (GenderInfo's internal style) | none |  |
| IDNA | `DomainNameConverter.Options` | struct | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before | decisions 153 | UIDNA_* option flags | none |  |
| Lists | `ListPatternFormatter.ListType` | enum | d193a29a 2026-11-20 17:07 Lists: the kind lists and the module Lists (decision 124) |  | 2026-11-20 16:54, 0.2 h before |  | UListFormatterType | none (the constructor: try_new_and, _or, _unit) |  |
| Lists | `ListPatternFormatter.Width` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | UListFormatterWidth | ListLength |  |
| Locales | `LocaleParseError` | enum | 2f79ee66 2026-12-06 13:49 L1: Locale, a BCP 47 identifier read into its parts, and its |  | 2026-12-06 13:42, 0.1 h before |  | UErrorCode (U_ILLEGAL_ARGUMENT_ERROR) | ParseError |  |
| MeasureUnits | `MeasureUnit.Complexity` | enum | 44d45906 2026-11-18 15:30 U5 done: ICUMeasureUnit, the operations on units (decision 7 |  | 2026-11-18 09:21, 6.1 h before |  | UMeasureUnitComplexity | none |  |
| MeasureUnits | `MeasureUnit.Prefix` | struct | 44d45906 2026-11-18 15:30 U5 done: ICUMeasureUnit, the operations on units (decision 7 |  | 2026-11-18 09:21, 6.1 h before |  | UMeasurePrefix | SiPrefix (experimental) |  |
| Normalization | `FCDNormalizer` | struct | 8a7df966 2026-11-23 18:31 Normalization: FCD and FCC (decision 171, overnight B4, ques |  | 2026-11-23 17:21, 1.2 h before | decisions 171 | Normalizer2 (FCD) | none |  |
| NumberParsing | `PercentParser` | struct | f194567c 2026-12-06 19:53 T21 step 1: NumberParsing, ICU4C's strict greedy number pars |  | 2026-12-06 15:53, 4.0 h before | decisions 218, 228 | NumberFormat::parse (percent) | none |  |
| NumberRanges | `RangeCollapse` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURangeCollapse (64c6424a) | 2026-11-18 09:21, 6.4 h before | decisions 79, 85 | UNumberRangeCollapse | none |  |
| NumberRanges | `RangeIdentityFallback` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURangeIdentityFallback (64c6424a) | 2026-11-18 09:21, 6.4 h before | decisions 79, 85 | UNumberRangeIdentityFallback | none |  |
| NumberSkeletons | `CurrencyStyle` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUCurrencyStyle (64c6424a) | 2026-11-16 17:02, 5.4 h before |  | none (UNumberUnitWidth for currencies) | none |  |
| NumberSkeletons | `NumberOptions.Unit` | enum | 15ebde75 2026-11-16 20:55 Number formatting: the core, a port of ICU4C's number format |  | 2026-11-16 17:02, 3.9 h before |  | MeasureUnit / CurrencyUnit in a number formatter | none |  |
| Numbers | `NumberGrouping` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNumberGrouping (64c6424a) | 2026-11-16 17:02, 3.9 h before |  | UNumberGroupingStrategy | GroupingStrategy |  |
| Numbers | `NumberPrecision` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNumberPrecision (64c6424a) | 2026-11-16 17:02, 3.9 h before |  | number::Precision | none |  |
| Numbers | `RoundingMode` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURoundingMode (64c6424a) | 2026-11-16 17:02, 3.9 h before | decisions 110 | UNumberFormatRoundingMode | SignedRoundingMode / UnsignedRoundingMode |  |
| PersonNames | `PersonName.PreferredOrder` | enum | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before |  | none (ICU4J only: PersonName.PreferredOrder) | none |  |
| PersonNames | `PersonNameFormatter.DisplayOrder` | enum | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before |  | none (ICU4J only: DisplayOrder) | FormattingOrder (experimental) |  |
| PersonNames | `PersonNameFormatter.Formality` | enum | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before |  | none (ICU4J only: Formality) | FormattingFormality (experimental) |  |
| PersonNames | `PersonNameFormatter.Length` | enum | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before |  | none (ICU4J only: Length) | FormattingLength (experimental) |  |
| PersonNames | `PersonNameFormatter.Usage` | enum | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before |  | none (ICU4J only: Usage) | FormattingUsage (experimental) |  |
| Plurals | `PluralType` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUPluralType (64c6424a) | 2026-11-16 17:02, 4.0 h before |  | UPluralType | PluralRuleType |  |
| RelativeDates | `AbsoluteUnit` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUAbsoluteUnit (64c6424a) | 2026-11-18 09:21, 3.6 h before |  | UDateAbsoluteUnit | none |  |
| RelativeDates | `RelativeCapitalization` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeCapitalization (64c6424a) | 2026-11-18 09:21, 3.6 h before |  | UDisplayContext (capitalization) | none |  |
| RelativeDates | `RelativeDateStyle` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeDateStyle (64c6424a) | 2026-11-18 09:21, 3.6 h before |  | UDateRelativeDateTimeFormatterStyle | none |  |
| RelativeDates | `RelativeDateTimeUnit` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeDateTimeUnit (64c6424a) | 2026-11-18 09:21, 3.6 h before |  | URelativeDateTimeUnit | none |  |
| RelativeDates | `RelativeDirection` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeDirection (64c6424a) | 2026-11-18 09:21, 3.6 h before |  | UDateDirection | none |  |
| RelativeDates | `RelativeTimeFormatter.Unit` | enum | 15ebde75 2026-11-16 20:55 Number formatting: the core, a port of ICU4C's number format |  | 2026-11-16 17:02, 3.9 h before |  | URelativeDateTimeUnit | none (one constructor per unit) |  |
| Segmentation | `LineSegmenter.Strictness` | enum | 868c0ae5 2026-11-20 17:47 Line breaking: LineSegmenter on ICU4C's line rules (decision |  | 2026-11-20 16:54, 0.9 h before |  | none (the keyword lb=) | LineBreakStrictness |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter.Capitalization` | enum | dc5997da 2026-12-06 21:25 T23 step 1: the kind numbers/spellout (CLDR's rbnf spell-out |  | 2026-12-06 15:53, 5.5 h before |  | UDisplayContext (capitalization) | none |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter.Gender` | enum | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende |  | 2026-11-20 19:01, 1.3 h before |  | none (rule set names: %spellout-cardinal-feminine) | none |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter.GrammaticalCase` | enum | dc5997da 2026-12-06 21:25 T23 step 1: the kind numbers/spellout (CLDR's rbnf spell-out |  | 2026-12-06 15:53, 5.5 h before |  | none (rule set names) | none |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter.RuleError` | struct | 44aff43b 2026-12-06 22:16 T23 step 4: SpelledOutNumbers without Numbers (DecimalNumber |  | 2026-12-06 15:53, 6.4 h before |  | UParseError | none |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter.Style` | enum | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende |  | 2026-11-20 19:01, 1.3 h before | decisions 232 | none (rule set names) | none |  |
| Spoof | `SpoofChecker.RestrictionLevel` | enum | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module |  | 2026-11-20 19:01, 0.9 h before |  | URestrictionLevel | none |  |
| Transliteration | `TransliterationDirection` | enum | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit |  | 2026-11-20 19:01, 2.5 h before |  | UTransDirection | none |  |
| UnicodeSetsRegex | `UnicodeSet.RegexOutput` | typealias | 10b3d6ff 2026-11-23 19:54 The regex bridge: a UnicodeSet as a component of Swift's Reg |  | 2026-11-23 17:21, 2.5 h before |  | none | none |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| AlphabeticIndexes | `AlphabeticIndex(addingEnglishLabelsTo:)` | 2 | deeef212 2026-11-23 14:25 AlphabeticIndexes: English labels as data, sections of a lis | 2026-11-23 14:15, 0.2 h before | decisions 155 |
| CalendarEngines | `PlainDate(year:month:day:overflow:)` | 1 | b7393e39 2026-11-24 15:37 PlainDate is Gregorian unless the caller names a calendar (d | 2026-11-24 15:34, 0.1 h before |  |
| CalendarEngines | `PlainDateTime(date:time:)` | 1 | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati | 2026-11-19 17:41, 0.7 h before |  |
| CalendarEngines | `PlainTime(hour:minute:second:nanosecond:overflow:)` | 1 | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati | 2026-11-19 17:41, 0.7 h before |  |
| Collation | `Collator(keyword:)` | 1 | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC | 2026-11-20 16:54, 1.5 h before |  |
| Collation | `Collator(strength:ignoresPunctuation:maxVariable:caseFirst:caseLevel:numeric:backwardSecondary:)` | 1 | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC | 2026-11-20 16:54, 1.5 h before |  |
| CompactNumbers | `CompactDecimalFormatter(locale:long:)` | 2 | 1c32d526 2026-11-20 13:26 Decision 117: number formatting in 4 modules, so that a form | 2026-11-20 13:10, 0.3 h before |  |
| Currencies | `CurrencyFormatter(currency:width:locale:)` | 4 | 1c32d526 2026-11-20 13:26 Decision 117: number formatting in 4 modules, so that a form | 2026-11-20 13:10, 0.3 h before |  |
| CurrencyParsing | `CurrencyParser(currency:locale:)` | 2 | 08cefb7b 2026-12-06 20:09 T21 step 3: CurrencyParser (CurrencyParsing: the formatter's | 2026-12-06 15:53, 4.3 h before | decisions 228 |
| DateIntervals | `DateRangeFormatter(_:calendar:locale:)` | 2 | 042a97e1 2026-11-20 10:10 One form of each call, and fallbacks for data that was not s | 2026-11-20 09:51, 0.3 h before |  |
| DateParsing | `PlainDate(iso8601:calendar:)` | 1 | df44cc6b 2026-12-06 19:33 T20 step 1: DateParsing (PlainDate, PlainTime, PlainDateTime | 2026-12-06 15:53, 3.7 h before | decisions 227 |
| DateParsing | `PlainDateTime(iso8601:calendar:)` | 1 | df44cc6b 2026-12-06 19:33 T20 step 1: DateParsing (PlainDate, PlainTime, PlainDateTime | 2026-12-06 15:53, 3.7 h before | decisions 227 |
| DateParsing | `PlainTime(iso8601:)` | 1 | df44cc6b 2026-12-06 19:33 T20 step 1: DateParsing (PlainDate, PlainTime, PlainDateTime | 2026-12-06 15:53, 3.7 h before | decisions 227 |
| DatePatternParsing | `DatePatternParser(date:time:calendar:locale:twoDigitYearStart:)` | 2 | 64e00a3b 2026-12-06 20:47 T22 step 1: DatePatternParser (DatePatternParsing): ICU4C's  | 2026-12-06 15:53, 4.9 h before |  |
| DatePatternParsing | `DatePatternParser(pattern:calendar:locale:twoDigitYearStart:)` | 1 | 64e00a3b 2026-12-06 20:47 T22 step 1: DatePatternParser (DatePatternParsing): ICU4C's  | 2026-12-06 15:53, 4.9 h before |  |
| DatePatternParsing | `DatePatternParser(skeleton:calendar:locale:twoDigitYearStart:)` | 1 | 64e00a3b 2026-12-06 20:47 T22 step 1: DatePatternParser (DatePatternParsing): ICU4C's  | 2026-12-06 15:53, 4.9 h before |  |
| DatePatterns | `SkeletonOptions(rawValue:)` | 1 | 340506b1 2026-11-16 18:49 Skeletons: the best pattern of a locale for a skeleton | 2026-11-16 17:02, 1.8 h before |  |
| DateTimeFormats | `DateTimeFormatter(_:calendar:locale:)` | 2 | 042a97e1 2026-11-20 10:10 One form of each call, and fallbacks for data that was not s | 2026-11-20 09:51, 0.3 h before |  |
| DateTimeFormats | `ZonedDateTime(_:zone:)` | 2 | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | 2026-11-20 12:38, 0.1 h before |  |
| DateTimeFormats | `ZonedDateTime(secondsSince1970:zone:calendar:)` | 3 | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | 2026-11-20 12:38, 0.1 h before |  |
| DateTimeParsing | `DateTimeParser(_:calendar:locale:twoDigitYearStart:)` | 2 | b6e24c1b 2026-12-06 20:56 T22 step 3: DateTimeParser (DateTimeParsing): the field set' | 2026-12-06 15:53, 5.0 h before |  |
| DisplayNames | `DisplayNameOptions()` | 1 | 1281cec9 2026-11-16 17:10 The package at the root: the library, the data build, and th | 2026-11-16 17:02, 0.1 h before |  |
| Durations | `Duration(years:months:weeks:days:hours:minutes:seconds:milliseconds:microseconds:nanoseconds:)` | 1 | 00f8dc59 2026-12-01 23:37 T10: durations (module Durations: Duration, DurationFormatte | 2026-12-01 17:44, 5.9 h before |  |
| Genders | `ListGender(locale:)` | 2 | e1eb9f5d 2026-11-23 14:46 Genders: the module renamed, ListGender (decision 156, quest | 2026-11-23 14:43, 0.0 h before |  |
| IDNA | `DomainNameConverter(options:)` | 1 | 344a4f7e 2026-11-23 13:51 IDNA: DomainNameConverter, toASCII/toUnicode, a default with | 2026-11-23 13:47, 0.1 h before |  |
| IDNA | `DomainNameConverter(rawValue:)` | 1 | 93196c1b 2026-11-20 19:48 M3a: IDNA (UTS #46) ported from ICU4C in the module IDNA, th | 2026-11-20 19:01, 0.8 h before |  |
| IDNA | `DomainNameErrors(rawValue:)` | 1 | 93196c1b 2026-11-20 19:48 M3a: IDNA (UTS #46) ported from ICU4C in the module IDNA, th | 2026-11-20 19:01, 0.8 h before |  |
| Lists | `ListPatternFormatter(_:width:locale:)` | 2 | d193a29a 2026-11-20 17:07 Lists: the kind lists and the module Lists (decision 124) | 2026-11-20 16:54, 0.2 h before |  |
| Locales | `Locale(_:)` | 1 | 11a8d7d1 2026-12-06 14:34 L2: Locale's likely subtags and canonical forms (LocaleTrans | 2026-12-06 14:18, 0.3 h before |  |
| Locales | `Locale(language:script:region:variants:keywords:)` | 1 | 2f79ee66 2026-12-06 13:49 L1: Locale, a BCP 47 identifier read into its parts, and its | 2026-12-06 13:42, 0.1 h before |  |
| NumberParsing | `DecimalParser(locale:grouping:)` | 2 | f194567c 2026-12-06 19:53 T21 step 1: NumberParsing, ICU4C's strict greedy number pars | 2026-12-06 15:53, 4.0 h before | decisions 228 |
| NumberParsing | `PercentParser(locale:)` | 2 | f194567c 2026-12-06 19:53 T21 step 1: NumberParsing, ICU4C's strict greedy number pars | 2026-12-06 15:53, 4.0 h before | decisions 228 |
| NumberSkeletons | `NumberOptions()` | 1 | 1281cec9 2026-11-16 17:10 The package at the root: the library, the data build, and th | 2026-11-16 17:02, 0.1 h before |  |
| NumberSkeletons | `NumberOptions(pattern:)` | 1 | 197e8273 2026-11-16 22:27 Number styles and patterns, as DecimalFormat of ICU4C | 2026-11-16 17:02, 5.4 h before |  |
| NumberSkeletons | `NumberOptions(skeleton:)` | 1 | 15ebde75 2026-11-16 20:55 Number formatting: the core, a port of ICU4C's number format | 2026-11-16 17:02, 3.9 h before |  |
| Numbers | `PercentFormatter(locale:display:)` | 2 | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | 2026-11-20 12:38, 0.1 h before |  |
| Numbers | `ScientificFormatter(locale:engineering:)` | 2 | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | 2026-11-20 12:38, 0.1 h before |  |
| PersonNames | `PersonName(title:given:givenInformal:given2:surname:surnamePrefix:surnameCore:surname2:generation:credentials:locale:preferredOrder:)` | 1 | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as | 2026-12-01 17:44, 5.6 h before |  |
| PersonNames | `PersonNameFormatter(locale:length:usage:formality:displayOrder:surnameAllCaps:)` | 2 | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as | 2026-12-01 17:44, 5.6 h before | decisions 207 |
| RelativeDates | `RelativeTimeFormatter(unit:width:numeric:locale:)` | 2 | 042a97e1 2026-11-20 10:10 One form of each call, and fallbacks for data that was not s | 2026-11-20 09:51, 0.3 h before |  |
| SentenceAbbreviations | `SentenceSegmenter(locale:breaksAfterAbbreviations:)` | 2 | 35296820 2026-12-01 22:22 T7: no sentence break after abbreviations (product SentenceA | 2026-12-01 17:44, 4.6 h before | decisions 204 |
| SpelledOutNumbers | `SpelledOutNumberFormatter(_:gender:grammaticalCase:capitalization:locale:)` | 2 | dc5997da 2026-12-06 21:25 T23 step 1: the kind numbers/spellout (CLDR's rbnf spell-out | 2026-12-06 15:53, 5.5 h before |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter(rules:set:capitalization:locale:)` | 1 | 44aff43b 2026-12-06 22:16 T23 step 4: SpelledOutNumbers without Numbers (DecimalNumber | 2026-12-06 15:53, 6.4 h before | decisions 230 |
| Spoof | `SpoofChecker(rawValue:)` | 1 | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module | 2026-11-20 19:01, 0.9 h before |  |
| TableConverters | `Converter(ccsid:platform:)` | 1 | 47f8301f 2026-12-06 23:00 T24 step B (decision 221): Converter(named:) for any name, a | 2026-12-06 15:53, 7.1 h before | decisions 221, 231 |
| TableConverters | `ConverterSelector(names:excluding:kind:)` | 1 | 47f8301f 2026-12-06 23:00 T24 step B (decision 221): Converter(named:) for any name, a | 2026-12-06 15:53, 7.1 h before | decisions 231 |
| Transliteration | `Transliterator(_:direction:)` | 3 | e1d601e8 2026-11-23 11:47 Decision 147: typed transliterator identifiers, which the da | 2026-11-23 11:46, 0.0 h before |  |
| Transliteration | `Transliterator(_:direction:data:properties:)` | 1 | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit | 2026-11-20 19:01, 2.5 h before |  |
| Transliteration | `Transliterator(rules:identifier:direction:)` | 1 | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit | 2026-11-20 19:01, 2.5 h before |  |
| Transliteration | `Transliterator(rules:identifier:direction:data:properties:)` | 1 | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit | 2026-11-20 19:01, 2.5 h before |  |
| UnicodeSets | `UnicodeSet(_:)` | 1 | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) | 2026-11-20 19:01, 0.6 h before |  |
| Units | `UnitsFormatter(unit:width:locale:)` | 4 | 042a97e1 2026-11-20 10:10 One form of each call, and fallbacks for data that was not s | 2026-11-20 09:51, 0.3 h before |  |
| ZonedDateParsing | `ZonedDateTime(rfc9557:calendar:)` | 1 | df44cc6b 2026-12-06 19:33 T20 step 1: DateParsing (PlainDate, PlainTime, PlainDateTime | 2026-12-06 15:53, 3.7 h before | decisions 227 |

## 2. Chosen alone; only mentioned in a decision of yours about something else (39 types, 3 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| Bidi | `BidiParagraph` | struct | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio |  | 2026-11-20 19:01, 0.2 h before | your decisions 150 | none (a paragraph of a UBiDi object) | none (unicode-bidi: ParagraphInfo) |  |
| Bidi | `BidiResolver` | struct | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio |  | 2026-11-20 19:01, 0.2 h before | your decisions 151; decisions 131 | UBiDi (ubidi_setPara) | none (CodePointMapData<BidiClass> as the unicode-bidi crate's BidiDataSource) |  |
| Bidi | `BidiRun` | struct | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio |  | 2026-11-20 19:01, 0.2 h before | your decisions 150 | none (ubidi_getVisualRun) | none |  |
| Bidi | `BidiText` | class | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio |  | 2026-11-20 19:01, 0.2 h before | your decisions 150; decisions 131 | UBiDi | none (unicode-bidi: BidiInfo) |  |
| Collation | `Collator` | struct | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before | your decisions 164, 165, 166, 179; decisions 129, 169 | Collator / RuleBasedCollator | Collator | ICU4X, ICU4C |
| Collation | `Collator.Options` | struct | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before | your decisions 164; decisions 129 | none (UColAttribute settings) | CollatorOptions |  |
| Converters | `Converter` | class | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConverter (64c6424a) | 2026-11-16 17:02, 10.6 h before | your decisions 211, 213, 221, 222, 223; decisions 54, 58, 59, 62; you: 2026-12-03: “: ConverterTables.table, the whole set, and plain Converter(named:) ships 5.13 MB. It was the same before T11 ” | UConverter | none (encoding_rs, not ICU4X) |  |
| DateIntervals | `DateRangeFormatter` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 187; decisions 70 | DateIntervalFormat | none |  |
| DatePatterns | `CalendarNames` | struct | 1281cec9 2026-11-16 17:10 The package at the root: the library, the data build, and th |  | 2026-11-16 17:02, 0.1 h before | your decisions 187 | DateFormatSymbols | none (DateSymbols data) |  |
| MessageFormats | `MessageFormat` | struct | a13c65af 2026-11-20 20:30 M8: MessageFormat ported from ICU4C in the module MessageFor |  | 2026-11-20 19:01, 1.5 h before | your decisions 148, 157, 209; decisions 139; you: 2026-11-23: “nk MessageFormat2 was introduced because original MessageFormat was not good. Can you research that? If so, wh” | MessageFormat | none | ICU4C |
| NumberSkeletons | `NumberOptions.CurrencyWidth` | typealias | 3b49b952 2026-11-16 21:43 Amounts of money: currencies, in simple and compact notation |  | 2026-11-16 17:02, 4.7 h before | your decisions 119 | UNumberUnitWidth | none |  |
| NumberSkeletons | `NumberStyle` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNumberStyle (64c6424a) | 2026-11-16 17:02, 5.4 h before | your decisions 209; decisions 42 | UNumberFormatStyle | none |  |
| Numbers | `CurrencyWidth` | enum | 3b49b952 2026-11-16 21:43 Amounts of money: currencies, in simple and compact notation |  | 2026-11-16 17:02, 4.7 h before | your decisions 119 | UNumberUnitWidth | Width (experimental, currency) |  |
| PersonNames | `PersonName` | struct | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before | your decisions 207 | none (ICU4J only: PersonName) | PersonName (trait, experimental) | ICU4X |
| PersonNames | `PersonNameFormatter` | struct | 868a44dd 2026-12-01 23:19 T9: person names (module PersonNames, kind names/person), as |  | 2026-12-01 17:44, 5.6 h before | your decisions 207 | none (ICU4J only: PersonNameFormatter) | PersonNamesFormatter (experimental) |  |
| Plurals | `PluralRuleSet` | struct | 9c33d16d 2026-11-16 21:05 The plural rules: a new kind, and the category of a number |  | 2026-11-16 17:02, 4.0 h before | your decisions 100, 123, 187 | PluralRules | PluralRules |  |
| RelativeDateStyles | `RelativeDateStyleFormatter` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeDateStyleFormatter (64c6424a) | 2026-11-18 09:21, 3.8 h before | your decisions 187; decisions 70 | RelativeDateFormat (internal, DateFormat::kRelative styles) | none |  |
| RelativeDates | `RelativeDateFormatter` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeDateFormatter (64c6424a) | 2026-11-18 09:21, 3.6 h before | your decisions 187; decisions 67 | RelativeDateTimeFormatter (format with direction) | none |  |
| RelativeDates | `RelativeTimeFormatter` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 183 | RelativeDateTimeFormatter | RelativeTimeFormatter (experimental) | ICU4X |
| Segmentation | `LineSegmenter` | struct | 868c0ae5 2026-11-20 17:47 Line breaking: LineSegmenter on ICU4C's line rules (decision |  | 2026-11-20 16:54, 0.9 h before | your decisions 206; decisions 128 | BreakIterator::createLineInstance | LineSegmenter | ICU4X |
| Spoof | `SpoofChecker` | struct | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module |  | 2026-11-20 19:01, 0.9 h before | your decisions 154; decisions 135 | USpoofChecker (uspoof) | none |  |
| Spoof | `SpoofChecker.CheckResult` | struct | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module |  | 2026-11-20 19:01, 0.9 h before | your decisions 154 | USpoofCheckResult | none |  |
| Spoof | `SpoofChecker.Checks` | struct | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module |  | 2026-11-20 19:01, 0.9 h before | your decisions 154; decisions 135 | USpoofChecks | none |  |
| StringPrep | `StringPrepError` | enum | 984c4060 2026-11-20 20:44 M3b: StringPrep (RFC 3454) ported from ICU4C in the module S |  | 2026-11-20 19:01, 1.7 h before | your decisions 158; decisions 141 | UErrorCode (U_STRINGPREP_*) | none |  |
| TableConverters | `ConverterSelector` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUConverterSelector (64c6424a) | 2026-11-18 09:21, 2.2 h before | your decisions 213; decisions 63, 226, 231 | UConverterSelector | none |  |
| Transliteration | `TransliterationError` | struct | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit |  | 2026-11-20 19:01, 2.5 h before | your decisions 159 | UParseError | none |  |
| Transliteration | `Transliterator` | struct | 01a4b5e2 2026-11-20 21:34 M9: transliteration ported from ICU4C in the module Translit |  | 2026-11-20 19:01, 2.5 h before | your decisions 144, 147, 159; decisions 142 | Transliterator | Transliterator (experimental) | ICU4X, ICU4C |
| UnicodeNames | `CharacterNames` | struct | 48d803fd 2026-11-23 19:49 Character names: the module UnicodeNames, \N{...} in sets an |  | 2026-11-23 17:21, 2.5 h before | your decisions 179; decisions 177; you: 2026-11-24: “ication, even I think you covered. This new class CharacterNames seemes very obscure and something that will n” | u_charName | none (unicode names: PropertyNames are for values) |  |
| UnicodeProperties | `BinaryProperty` | enum | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 231; decisions 132 | UProperty (binary) | none (one type per property: Alphabetic, ...) |  |
| UnicodeProperties | `CharacterAges` | struct | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) |  | 2026-11-20 19:01, 0.6 h before | your decisions 151, 212 | u_charAge | none |  |
| UnicodeProperties | `CodePointMap` | struct | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 212; decisions 132, 146, 151, 173 | UCPMap | CodePointMapData |  |
| UnicodeProperties | `CodePointSet` | struct | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 212; decisions 132, 151 | USet (u_getBinaryPropertySet) | CodePointSetData |  |
| UnicodeProperties | `NumericValues` | struct | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 151, 212; decisions 132 | u_getNumericValue | none |  |
| UnicodeProperties | `PropertyMap` | struct | 3dfbf80a 2026-11-23 11:31 Decision 146: typed values of the enumerated properties, as  |  | 2026-11-23 11:31, 0.0 h before | your decisions 212; decisions 146 | UCPMap | PropertyParser / CodePointMapData |  |
| UnicodeProperties | `ScriptExtensions` | struct | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 151, 212; decisions 132, 146 | uscript_getScriptExtensions | ScriptWithExtensions |  |
| UnicodePropertyNames | `PropertyNames` | class | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 151, 212; decisions 132; you: 2026-12-03: “y format for the property names data would shrink PropertyNames' 19 KB of code.” | u_getPropertyName / u_getPropertyValueName | PropertyNamesLong / PropertyNamesShort |  |
| UnicodePropertySource | `PropertySource` | class | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) |  | 2026-11-20 19:01, 0.6 h before | your decisions 144, 212; decisions 133 | none | none |  |
| UnicodeSets | `UnicodeSet` | struct | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) |  | 2026-11-20 19:01, 0.6 h before | your decisions 144, 162, 191, 151, 152; decisions 133, 135, 142, 143; you: 2026-11-29: “e rules parsed on each call, an open question),   UnicodeSet parsing 10× (the cache, an open question), unit i” | UnicodeSet | CodePointInversionListAndStringList | ICU4C |
| UnicodeSets | `UnicodeSetPatternError` | struct | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) |  | 2026-11-20 19:01, 0.6 h before | your decisions 152 | UParseError | ParseError |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| Bidi | `BidiResolver()` | 1 | 98c9113c 2026-11-20 19:15 M1: bidi (UAX #9) in the module Bidi, the kind bidi (decisio | 2026-11-20 19:01, 0.2 h before | your decisions 151; decisions 131 |
| CalendarEngines | `PlainDate(year:month:day:calendar:overflow:)` | 1 | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi | 2026-11-19 16:29, 0.0 h before | your decisions 103 |
| Genders | `ListGender(style:)` | 1 | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende | 2026-11-20 19:01, 1.3 h before | your decisions 156 |

## 3. Chosen alone, never asked (the same name as ICU4X or ICU4C) (25 types, 0 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| CaseMapping | `TitlecaseMapper.LeadingAdjustment` | enum | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust |  | 2026-11-20 16:54, 0.8 h before |  | U_TITLECASE_NO_BREAK_ADJUSTMENT / ADJUST_TO_CASED | LeadingAdjustment | ICU4X |
| CaseMapping | `TitlecaseMapper.TrailingCase` | enum | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust |  | 2026-11-20 16:54, 0.8 h before |  | U_TITLECASE_NO_LOWERCASE | TrailingCase | ICU4X |
| Collation | `Collator.CollationType` | enum | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before |  | none (the keyword co=) | CollationType (a preferences keyword) | ICU4X |
| Collation | `Collator.Options.CaseFirst` | enum | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before |  | UColAttributeValue (UCOL_CASE_FIRST) | CollationCaseFirst (a preferences keyword) | your swift-foundation (port/collation) |
| Collation | `Collator.Options.MaxVariable` | enum | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before |  | UColReorderCode (setMaxVariable) | MaxVariable | ICU4X, your swift-foundation (port/collation) |
| Collation | `Collator.Options.Strength` | enum | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before |  | UCollationStrength | Strength | ICU4X, your swift-foundation (port/collation) |
| Collation | `Collator.Order` | enum | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC |  | 2026-11-20 16:54, 1.5 h before |  | UCollationResult | none (Rust's core::cmp::Ordering) | your swift-foundation (port/collation) |
| Core | `PluralCategory` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUPluralCategory (64c6424a) | 2026-11-16 17:02, 4.0 h before | decisions 123 | none (keyword strings: "one") | PluralCategory | ICU4X |
| Core | `PluralOperands` | struct | 9c33d16d 2026-11-16 21:05 The plural rules: a new kind, and the category of a number |  | 2026-11-16 17:02, 4.0 h before | decisions 123 | FixedDecimal / IFixedDecimal | PluralOperands | ICU4X |
| Currencies | `CurrencyFormatter.Width` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | UNumberUnitWidth | Width (experimental) | ICU4X |
| DateTimeFormats | `CalendarPeriodFieldSet` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | CalendarPeriodFieldSet | ICU4X |
| DateTimeFormats | `DateAndTimeFieldSet` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | DateAndTimeFieldSet | ICU4X |
| DateTimeFormats | `DateFieldSet` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | DateFieldSet | ICU4X |
| DateTimeFormats | `TimeFieldSet` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | decisions 111 | none | TimeFieldSet | ICU4X |
| DateTimeFormats | `TimePrecision` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | TimePrecision | ICU4X |
| DateTimeFormats | `YearStyle` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | YearStyle | ICU4X |
| DateTimeFormats | `ZoneStyle` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | none | builder::ZoneStyle | ICU4X |
| NumberSkeletons | `NumberOptions.Notation` | enum | 15ebde75 2026-11-16 20:55 Number formatting: the core, a port of ICU4C's number format |  | 2026-11-16 17:02, 3.9 h before |  | number::Notation | none | ICU4C |
| Numbers | `DecimalNumber.FloatPrecision` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | none | FloatPrecision | ICU4X |
| Numbers | `DecimalNumber.RoundingIncrement` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | decisions 110 | none (Precision::increment) | RoundingIncrement | ICU4X |
| Numbers | `DecimalNumber.Sign` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | none | Sign | ICU4X |
| Numbers | `PercentFormatter.Display` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | none | Display (experimental) | ICU4X |
| Numbers | `SignDisplay` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUSignDisplay (64c6424a) | 2026-11-16 17:02, 3.9 h before |  | UNumberSignDisplay | SignDisplay | ICU4X |
| RelativeDates | `RelativeTimeFormatter.Numeric` | enum | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before |  | UDateRelativeDateTimeFormatterStyle / formatNumeric | Numeric (experimental) | ICU4X |
| Units | `UnitsFormatter.Width` | enum | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before |  | UMeasureFormatWidth | Width (experimental, units options) | ICU4X |

## 4. Chosen alone (H3 labels, decision 187) (0 types, 34 initializers)

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| DateIntervals | `DateIntervalSkeletonFormatter(skeleton:capitalization:calendarIdentifier:among:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DateIntervals | `DateRangeFormatter(_:calendarIdentifier:among:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `CalendarNames(for:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `CalendarNames(forCalendarIdentifier:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(date:time:calendar:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(date:time:calendarIdentifier:among:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(pattern:calendar:locale:numbering:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(pattern:calendarIdentifier:among:locale:numbering:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(skeleton:options:calendar:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `DatePatternFormatter(skeleton:options:calendarIdentifier:among:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `TimeZoneRules(_:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DatePatterns | `TimeZoneRules(identifier:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| DateTimeFormats | `DateTimeFormatter(_:calendarIdentifier:among:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| LocaleNames | `LocaleNamesFormatter(_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| MeasureUnits | `MeasureUnit(identifier:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(compact:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(currency:_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(currency:compact:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(currencyCode:_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(currencyCode:compact:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(pattern:currencyCode:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(pattern:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(style:currency:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(style:currencyCode:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| NumberSkeletons | `NumberOptionsFormatter(style:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before | your decisions 209 |
| Plurals | `PluralRuleSet(_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| RelativeDateStyles | `RelativeDateStyleFormatter(date:time:capitalization:calendarIdentifier:among:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| RelativeDates | `RelativeDateFormatter(style:capitalization:numberOptions:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| Units | `NumberOptionsFormatter(unit:_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| Units | `NumberOptionsFormatter(unit:compact:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| Units | `NumberOptionsFormatter(unitIdentifier:_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| Units | `NumberOptionsFormatter(unitIdentifier:compact:locale:)` | 1 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |
| Units | `NumberOptionsFormatter(unitIdentifier:usage:_:locale:)` | 2 | 542caea0 2026-11-24 16:44 H3 (D): one-form initializers everywhere, the lower layer pa | 2026-11-24 15:54, 0.8 h before |  |

## 5. Chosen alone, recorded as such (18 types, 14 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| AlphabeticIndexes | `AlphabeticIndex` | struct | 88967eec 2026-11-20 20:06 M5: the alphabetic index in the module AlphabeticIndexes, IC |  | 2026-11-20 19:01, 1.1 h before | decisions 136, 155; you: 2026-11-23: “p, - is this for all apps or only those that uses AlphabeticIndex?” | AlphabeticIndex | none | ICU4C |
| CaseMapping | `CaseMapper` | struct | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust |  | 2026-11-20 16:54, 0.8 h before | decisions 127 | CaseMap (ucasemap) | CaseMapper | ICU4X |
| CharsetDetection | `CharsetDetector` | class | 36b8d9aa 2026-11-20 20:13 M6: charset detection ported from ICU4C in the module Charse |  | 2026-11-20 19:01, 1.2 h before | decisions 137, 172; you: 2026-11-23: “ok CharsetDetector needs more work. tell me how big is data for this. If I remember correctly it is 3-5MB” | CharsetDetector (ucsdet) | none | ICU4C |
| CharsetDetection | `CharsetMatch` | struct | 36b8d9aa 2026-11-20 20:13 M6: charset detection ported from ICU4C in the module Charse |  | 2026-11-20 19:01, 1.2 h before | decisions 137, 172 | CharsetMatch (UCharsetMatch) | none | ICU4C |
| CharsetDetection | `DetectedCharset` | enum | 7c973d04 2026-11-23 18:42 CharsetDetection: typed results of plain values (decision 17 |  | 2026-11-23 17:21, 1.4 h before | decisions 172 | none (a name string) | none |  |
| CurrencyParsing | `CurrencyParser` | struct | 08cefb7b 2026-12-06 20:09 T21 step 3: CurrencyParser (CurrencyParsing: the formatter's |  | 2026-12-06 15:53, 4.3 h before | decisions 218, 219, 228 | none (NumberFormat::parseCurrency) | none |  |
| DatePatternParsing | `DatePatternParser` | struct | 64e00a3b 2026-12-06 20:47 T22 step 1: DatePatternParser (DatePatternParsing): ICU4C's  |  | 2026-12-06 15:53, 4.9 h before | decisions 218, 229 | SimpleDateFormat::parse | none |  |
| DatePatterns | `DateCapitalization` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUDateCapitalization (64c6424a) | 2026-11-18 09:21, 3.8 h before | decisions 75 | UDisplayContext (capitalization) | none |  |
| DateTimeParsing | `DateTimeParser` | struct | b6e24c1b 2026-12-06 20:56 T22 step 3: DateTimeParser (DateTimeParsing): the field set' |  | 2026-12-06 15:53, 5.0 h before | decisions 218, 229 | DateFormat::parse | none |  |
| MessageFormats | `MessageArgument` | enum | a13c65af 2026-11-20 20:30 M8: MessageFormat ported from ICU4C in the module MessageFor |  | 2026-11-20 19:01, 1.5 h before | decisions 139 | Formattable | none |  |
| MessageFormats | `MessageFormatError` | enum | a13c65af 2026-11-20 20:30 M8: MessageFormat ported from ICU4C in the module MessageFor |  | 2026-11-20 19:01, 1.5 h before | decisions 139 | UErrorCode | none |  |
| Normalization | `ComposingNormalizer` | struct | 9fd8da99 2026-11-20 17:20 Normalization: NFC, NFD, NFKC, NFKD from the collation branc |  | 2026-11-20 16:54, 0.4 h before | decisions 125, 170, 171 | Normalizer2 (NFC, NFKC) | ComposingNormalizer | ICU4X |
| Normalization | `DecomposingNormalizer` | struct | 9fd8da99 2026-11-20 17:20 Normalization: NFC, NFD, NFKC, NFKD from the collation branc |  | 2026-11-20 16:54, 0.4 h before | decisions 125, 170 | Normalizer2 (NFD, NFKD) | DecomposingNormalizer | ICU4X |
| Segmentation | `GraphemeClusterSegmenter` | struct | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  |  | 2026-11-20 16:54, 0.6 h before | decisions 126, 179 | BreakIterator::createCharacterInstance | GraphemeClusterSegmenter | ICU4X |
| Segmentation | `SentenceSegmenter` | struct | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  |  | 2026-11-20 16:54, 0.6 h before | decisions 126, 204 | BreakIterator::createSentenceInstance | SentenceSegmenter | ICU4X |
| Segmentation | `WordSegmenter` | struct | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  |  | 2026-11-20 16:54, 0.6 h before | decisions 126, 127, 205 | BreakIterator::createWordInstance | WordSegmenter | ICU4X |
| Segmentation | `WordSegmenter.WordType` | enum | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  |  | 2026-11-20 16:54, 0.6 h before | decisions 126 | UWordBreak (rule status) | WordType | ICU4X |
| StringPrep | `StringPrepProfile` | struct | 984c4060 2026-11-20 20:44 M3b: StringPrep (RFC 3454) ported from ICU4C in the module S |  | 2026-11-20 19:01, 1.7 h before | decisions 141 | UStringPrepProfile | none |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| AlphabeticIndexes | `AlphabeticIndex(locale:)` | 2 | 88967eec 2026-11-20 20:06 M5: the alphabetic index in the module AlphabeticIndexes, IC | 2026-11-20 19:01, 1.1 h before | decisions 136 |
| CaseMapping | `CaseMapper()` | 1 | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust | 2026-11-20 16:54, 0.8 h before | decisions 127 |
| CaseMapping | `TitlecaseMapper()` | 1 | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust | 2026-11-20 16:54, 0.8 h before | decisions 127 |
| CharsetDetection | `CharsetDetector(stripTags:)` | 1 | 7c973d04 2026-11-23 18:42 CharsetDetection: typed results of plain values (decision 17 | 2026-11-23 17:21, 1.4 h before | decisions 137 |
| Collation | `Collator(locale:options:)` | 2 | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC | 2026-11-20 16:54, 1.5 h before | decisions 129 |
| Collation | `Collator(type:locale:options:)` | 2 | 0b07f576 2026-11-20 18:23 N6: collation from the user's swift-foundation branch, on IC | 2026-11-20 16:54, 1.5 h before | decisions 129 |
| Segmentation | `GraphemeClusterSegmenter()` | 1 | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  | 2026-11-20 16:54, 0.6 h before | decisions 126 |
| Segmentation | `LineSegmenter(locale:)` | 2 | 868c0ae5 2026-11-20 17:47 Line breaking: LineSegmenter on ICU4C's line rules (decision | 2026-11-20 16:54, 0.9 h before | decisions 128 |
| Segmentation | `SentenceSegmenter(locale:)` | 2 | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  | 2026-11-20 16:54, 0.6 h before | decisions 126 |
| Segmentation | `WordSegmenter(locale:)` | 2 | cfe67146 2026-11-20 17:30 Segmentation: ICU4C's break rules run by a port of its RBBI  | 2026-11-20 16:54, 0.6 h before | decisions 126, 127 |
| Spoof | `SpoofChecker(checks:restrictionLevel:allowedCharacters:)` | 1 | d76ee6d4 2026-11-20 19:57 M4: spoof checking (UTS #39) ported from ICU4C in the module | 2026-11-20 19:01, 0.9 h before | decisions 135 |
| UnicodeNames | `CharacterNames()` | 1 | 48d803fd 2026-11-23 19:49 Character names: the module UnicodeNames, \N{...} in sets an | 2026-11-23 17:21, 2.5 h before | decisions 177 |
| UnicodePropertySource | `UnicodeSet(pattern:properties:)` | 1 | f1d48e4c 2026-12-02 18:52 T13: the property queries of UnicodeSet patterns behind a ho | 2026-12-02 18:32, 0.3 h before | decisions 133, 212 |
| UnicodeSets | `UnicodeSet()` | 1 | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) | 2026-11-20 19:01, 0.6 h before | decisions 133 |

## 6. Chosen alone; you used it later (0 types, 2 initializers)

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| Numbers | `DecimalNumber(_:)` | 2 | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, | 2026-11-19 17:41, 0.3 h before | you: 2026-11-24: “s  let f = DecimalFormatter(locale: .en) f.format(DecimalNumber(1234))  It looks to me incredible user unfrien” |
| Numbers | `DecimalNumber(_:precision:)` | 1 | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, | 2026-11-19 17:41, 0.3 h before | you: 2026-11-24: “s  let f = DecimalFormatter(locale: .en) f.format(DecimalNumber(1234))  It looks to me incredible user unfrien” |

## 7. Approved by you with a recommendation that named it (17 types, 11 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| CaseMapping | `TitlecaseMapper` | struct | 1d9be372 2026-11-20 17:43 Case mapping: ICU4C's case data and a port of ucase.cpp, ust |  | 2026-11-20 16:54, 0.8 h before | your decisions 205; decisions 127 | CaseMap::toTitle | TitlecaseMapper | ICU4X |
| Converters | `Converter.Decoder` | class | 039988eb 2026-12-06 23:03 T24 step C (decision 222): Converter.Decoder and Converter.E |  | 2026-12-06 15:53, 7.2 h before | your decisions 222, 223; decisions 231 | UConverter (ucnv_toUnicode) | none |  |
| Converters | `Converter.Encoder` | class | 039988eb 2026-12-06 23:03 T24 step C (decision 222): Converter.Decoder and Converter.E |  | 2026-12-06 15:53, 7.2 h before | your decisions 222, 223; decisions 231 | UConverter (ucnv_fromUnicode) | none |  |
| DateIntervals | `DateIntervalSkeletonFormatter` | struct | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | ICUDateIntervalFormatter (32632c91) | 2026-11-18 09:21, 4.4 h before | your decisions 100, 187; decisions 70, 116 | DateIntervalFormat | none |  |
| DatePatterns | `TimeZoneRules` | struct | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | ICUTimeZone (32632c91) | 2026-11-16 17:02, 1.2 h before | your decisions 100, 116, 123, 225, 157; decisions 21, 115 | TimeZone / BasicTimeZone | VariantOffsetsCalculator / TimeZoneInfo |  |
| Durations | `Duration` | struct | 00f8dc59 2026-12-01 23:37 T10: durations (module Durations: Duration, DurationFormatte |  | 2026-12-01 17:44, 5.9 h before | your decisions 208; you: 2026-12-03: “keep it named Duration, Double is OK. I want to keep this name as close to their nature as possible. We discus” | none (Measure[]) | Duration (experimental) | ICU4X |
| Durations | `DurationFormatter` | struct | 00f8dc59 2026-12-01 23:37 T10: durations (module Durations: Duration, DurationFormatte |  | 2026-12-01 17:44, 5.9 h before | your decisions 208; decisions 220 | MeasureFormat::formatMeasures | DurationFormatter (experimental) | ICU4X |
| Genders | `Gender` | enum | 61075a75 2026-11-20 20:17 M7: the gender of lists in the module Gender, the kind gende |  | 2026-11-20 19:01, 1.3 h before | your decisions 156; decisions 138; you: 2026-11-23: “yes, defer it and show me Gender” | UGender | none |  |
| IDNA | `DomainNameErrors` | struct | 344a4f7e 2026-11-23 13:51 IDNA: DomainNameConverter, toASCII/toUnicode, a default with | IDNAErrors (344a4f7e) | 2026-11-20 19:01, 0.8 h before | your decisions 153; decisions 134 | UIDNA_ERROR_* (IDNAInfo) | none |  |
| IDNA | `DomainNameResult` | struct | 344a4f7e 2026-11-23 13:51 IDNA: DomainNameConverter, toASCII/toUnicode, a default with | IDNAResult (344a4f7e) | 2026-11-20 19:01, 0.8 h before | your decisions 153; decisions 134 | IDNAInfo | none |  |
| MeasureUnits | `MeasureUnit` | struct | e8099925 2026-11-17 01:36 Units, step 3: compound units |  | 2026-11-16 17:02, 8.6 h before | your decisions 100, 187; decisions 78, 86 | MeasureUnit | MeasureUnit (experimental) | ICU4X, ICU4C |
| Normalization | `QuickCheckResult` | enum | 3eec27c5 2026-11-23 18:23 Normalization: the quick check and a faster isNormalized (de |  | 2026-11-23 17:21, 1.0 h before | your decisions 203; decisions 170 | UNormalizationCheckResult | none (is_normalized returns bool) |  |
| NumberSkeletons | `NumberOptions` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNumberOptions (64c6424a) | 2026-11-16 17:02, 3.9 h before | your decisions 116, 109, 117, 119; decisions 35, 42, 43, 99; you: 2026-11-20: “Its settings (NumberOptions) are exactly ICU's number skeletons, and that's how it's checked against ICU4C. - ” | number::UnlocalizedNumberFormatter (its settings) | none |  |
| NumberSkeletons | `NumberOptionsFormatter` | struct | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | ICUNumberFormatter (32632c91) | 2026-11-16 17:02, 3.9 h before | your decisions 100, 187, 194, 109, 110; decisions 79 | number::LocalizedNumberFormatter | none |  |
| SpelledOutNumbers | `SpelledOutNumberFormatter` | struct | dc5997da 2026-12-06 21:25 T23 step 1: the kind numbers/spellout (CLDR's rbnf spell-out |  | 2026-12-06 15:53, 5.5 h before | your decisions 220; decisions 230, 232 | RuleBasedNumberFormat (URBNF_SPELLOUT) | none |  |
| SpoofBidi | `SpoofChecker.ParagraphDirection` | enum | 0037d3e4 2026-11-23 14:10 Spoof: Swift names, the module SpoofBidi with bidi skeletons |  | 2026-11-23 13:59, 0.2 h before | your decisions 154 | UBiDiDirection (uspoof_getBidiSkeleton) | none |  |
| UnicodeProperties | `EnumeratedProperty` | enum | a5ab8215 2026-11-20 19:27 M2a: Unicode properties in the module UnicodeProperties, a k |  | 2026-11-20 19:01, 0.4 h before | your decisions 146; decisions 132 | UProperty (enumerated) | none (one type per property) |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| DisplayNames | `LanguageDisplayNames(locale:options:)` | 2 | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp | 2026-12-10 15:31, 0.2 h before | your decisions 236 |
| DisplayNames | `RegionDisplayNames(locale:options:)` | 2 | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp | 2026-12-10 15:31, 0.2 h before | your decisions 236 |
| DisplayNames | `ScriptDisplayNames(locale:options:)` | 2 | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp | 2026-12-10 15:31, 0.2 h before | your decisions 236 |
| Durations | `DurationFormatter(locale:style:)` | 2 | 00f8dc59 2026-12-01 23:37 T10: durations (module Durations: Duration, DurationFormatte | 2026-12-01 17:44, 5.9 h before | your decisions 208 |
| MessageFormats | `MessageFormat(_:locale:calendars:offsetFromUTC:timeZone:)` | 2 | 6481d795 2026-11-23 14:59 MessageFormat: dates in a time zone, a LocaleIdentifier form | 2026-11-23 14:53, 0.1 h before | your decisions 157 |
| Segmentation | `LineSegmenter(strictness:phrases:locale:)` | 2 | 868c0ae5 2026-11-20 17:47 Line breaking: LineSegmenter on ICU4C's line rules (decision | 2026-11-20 16:54, 0.9 h before | your decisions 206; decisions 128 |
| UnicodeProperties | `CharacterAges()` | 1 | 7d154328 2026-11-23 13:34 UnicodeProperties: init() for the other properties, a typed  | 2026-11-23 13:28, 0.1 h before | your decisions 151 |
| UnicodeProperties | `NumericValues()` | 1 | 7d154328 2026-11-23 13:34 UnicodeProperties: init() for the other properties, a typed  | 2026-11-23 13:28, 0.1 h before | your decisions 151 |
| UnicodeProperties | `ScriptExtensions()` | 1 | 7d154328 2026-11-23 13:34 UnicodeProperties: init() for the other properties, a typed  | 2026-11-23 13:28, 0.1 h before | your decisions 151 |
| UnicodePropertyNames | `PropertyNames()` | 1 | 6d554369 2026-12-02 17:40 Prototype (review item 9): UnicodeProperties split along API | 2026-12-02 17:30, 0.2 h before | your decisions 151; decisions 212 |
| UnicodeSets | `UnicodeSet(pattern:)` | 1 | a5e83a21 2026-11-20 19:38 M2b: UnicodeSet in the module UnicodeSets (decision 133) | 2026-11-20 19:01, 0.6 h before | your decisions 144, 152; decisions 133 |

## 8. In a decision of yours about the name (16 types, 0 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| CalendarEngines | `PlainDateTime` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 103, 108; decisions 111, 189, 219, 227 | none (Calendar) | DateTime |  |
| CalendarEngines | `PlainTime` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 103, 108; decisions 111, 219, 227, 229 | none (Calendar) | Time |  |
| CompactNumbers | `CompactDecimalFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 117, 118, 183; you: 2026-11-20: “I was hoping for bigger changes. How come CompactDecimalFormatter still needs 75% of previous code?” | CompactDecimalFormat | CompactDecimalFormatter | ICU4X |
| Currencies | `CurrencyFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 117, 112, 118, 179; you: 2026-11-24: “t is the reason for this to be public? Currencies CurrencyFormatter isComplete” | none (NumberFormatter with a currency) | CurrencyFormatter (experimental) | ICU4X |
| DateTimeFormats | `DateTimeFormatter` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 108, 187; decisions 111, 189, 218; you: 2026-11-24: “DatePatternFormatter (styles and patterns) beside DateTimeFormatter (field sets); - explain” | none (DateFormat with a skeleton) | DateTimeFormatter | ICU4X |
| DateTimeFormats | `ZonedDateTime` | struct | d0219c5e 2026-11-19 18:23 Field sets, the date and time values, date ranges and relati |  | 2026-11-19 17:41, 0.7 h before | your decisions 103, 108, 114, 184, 235; decisions 111, 115, 218, 219 | none (Calendar with a TimeZone) | ZonedDateTime | ICU4X |
| DisplayNames | `LanguageDisplayNames` | struct | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp |  | 2026-12-10 15:31, 0.2 h before | your decisions 236 | LocaleDisplayNames::languageDisplayName | LanguageDisplayNames | ICU4X |
| DisplayNames | `RegionDisplayNames` | struct | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp |  | 2026-12-10 15:31, 0.2 h before | your decisions 236, 237; you: 2026-12-10: “. Even more, why do we have DisplayNames and also RegionDisplayNames etc? Why make that DisplayNames a separat” | LocaleDisplayNames::regionDisplayName | RegionDisplayNames | ICU4X |
| DisplayNames | `ScriptDisplayNames` | struct | 436b86c8 2026-12-10 15:43 Display names: CodeNames is LanguageDisplayNames, ScriptDisp |  | 2026-12-10 15:31, 0.2 h before | your decisions 236 | LocaleDisplayNames::scriptDisplayName | ScriptDisplayNames | ICU4X |
| Genders | `ListGender` | struct | e1eb9f5d 2026-11-23 14:46 Genders: the module renamed, ListGender (decision 156, quest | GenderInfo (e1eb9f5d) | 2026-11-20 19:01, 1.3 h before | your decisions 156; decisions 138 | GenderInfo | none |  |
| LocaleNames | `LocaleNamesFormatter` | struct | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICULocaleNames (64c6424a) | 2026-11-16 17:02, 9.7 h before | your decisions 100, 187; decisions 52, 238 | LocaleDisplayNames | LocaleDisplayNamesFormatter (experimental) |  |
| Numbers | `DecimalFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 112, 117, 118, 183; you: 2026-11-20: “ we can nice compact user experience like ICU4X ( DecimalFormatter(locale:) ) and still be usable by our data ” | DecimalFormat / NumberFormatter | DecimalFormatter | ICU4X |
| Numbers | `DecimalNumber` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 183, 117, 120; decisions 110, 123, 176, 218; you: 2026-11-24: “s  let f = DecimalFormatter(locale: .en) f.format(DecimalNumber(1234))  It looks to me incredible user unfrien” | DecimalQuantity (internal) / number::impl | Decimal (fixed_decimal) |  |
| Numbers | `PercentFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 117, 118, 183; decisions 186 | NumberFormat::createPercentInstance | PercentFormatter (experimental) | ICU4X |
| Numbers | `ScientificFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 117, 118, 183; decisions 110, 186 | ScientificNumberFormatter | none |  |
| Units | `UnitsFormatter` | struct | 82ef448f 2026-11-19 17:57 DecimalNumber and the small number formatters (decision 109, |  | 2026-11-19 17:41, 0.3 h before | your decisions 109, 183; decisions 110, 117, 186 | MeasureFormat / NumberFormatter with a unit | CategorizedFormatter (experimental, units) |  |

## 9. You named it (6 types, 2 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| CalendarEngines | `Gregorian` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | your decisions 103, 105, 123, 184, 235; decisions 8, 15, 16, 31; icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Gregorian.swift; you: 2026-11-16: “hould be able to recognize it only needs data for Gregorian calendar for locale 'de'” | GregorianCalendar | Gregorian | ICU4X |
| CalendarEngines | `PlainDate` | struct | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi |  | 2026-11-19 16:29, 0.0 h before | your decisions 103, 105, 108, 219, 104; decisions 111, 218; you: 2026-11-20: “on, still in development. My proposal is to leave PlainDate<IslamicAstronomical> out until your version is rea” | none (Calendar) | Date |  |
| IDNA | `DomainNameConverter` | struct | 344a4f7e 2026-11-23 13:51 IDNA: DomainNameConverter, toASCII/toUnicode, a default with | UTS46 (344a4f7e) | 2026-11-20 19:01, 0.8 h before | your decisions 153; decisions 134; you: 2026-11-23: “I like the name DomainNameConverter” | IDNA (UTS46) | none (idna crate, not ICU4X) |  |
| Lists | `ListPatternFormatter` | struct | b2366677 2026-11-23 17:00 Lists: ListPatternFormatter, sequences, formatToParts (decis | ItemListFormatter (b2366677) | 2026-11-20 16:54, 0.2 h before | your decisions 167, 179; decisions 124; you: 2026-11-24: “I like ListPatternFormatter, build 2 and 3 and commit” | ListFormatter | ListFormatter |  |
| Locales | `Locale` | class | 2f79ee66 2026-12-06 13:49 L1: Locale, a BCP 47 identifier read into its parts, and its |  | 2026-12-06 13:42, 0.1 h before | your decisions 114, 155, 214, 215, 216; decisions 51, 52, 201; you: 2026-12-06: “go with 1, Locale is only a reader. But I would still put this architecture decision in the "revisit later" bu” | Locale | Locale | ICU4X, ICU4C |
| NumberParsing | `DecimalParser` | struct | f194567c 2026-12-06 19:53 T21 step 1: NumberParsing, ICU4C's strict greedy number pars |  | 2026-12-06 15:53, 4.0 h before | your decisions 218; decisions 228; you: 2026-12-06: “ng to need any other Number parsing class or only DecimalParser? What about Dates?” | DecimalFormat::parse | none |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| Numbers | `DecimalFormatter(locale:grouping:)` | 2 | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | 2026-11-20 12:38, 0.1 h before | you: 2026-11-20: “ have a nice compact user experience like ICU4X ( DecimalFormatter(locale:) ) and still be usable by our data ” |
| TableConverters | `Converter(named:)` | 1 | 099d4643 2026-12-06 22:56 T24 step A (decision 223): Converter a final class of lets;  | 2026-12-06 15:53, 7.1 h before | your decisions 221; decisions 211, 226, 231; you: 2026-12-06: “Converter(named:names:tables:)  - this looks really awkward” |

## 10. You named it (its old name) (1 types, 0 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| DatePatterns | `DatePatternFormatter` | struct | 32632c91 2026-11-20 12:45 Decision 116: no ICU prefix on any type | ICUDateFormatter (32632c91) | 2026-11-16 17:02, 0.5 h before | your decisions 100, 123, 167, 189, 194; decisions 75, 80; you: 2026-11-24: “DatePatternFormatter (styles and patterns) beside DateTimeFormatter (field sets); - explain” | SimpleDateFormat | FixedCalendarDateTimeNames (with a pattern) |  |

## 11. From your icu-swift (the same name in its code, or in its plan, before icu4s had it) (49 types, 27 initializers)

### Types

| Module | Type | Kind | First commit | Renamed from | Your last message before | Records | ICU4C | ICU4X | Same name as |
|---|---|---|---|---|---|---|---|---|---|
| CalendarEngines | `Buddhist` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 15, 16, 72, 98; icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Buddhist.swift; you: 2026-12-02: “have same as ICU4C in the way that  Thai gets the Buddhist calendar, Saudi Arabic the Islamic one?” | BuddhistCalendar | Buddhist | ICU4X |
| CalendarEngines | `CalendarProtocol` | protocol | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Calendar.swift | Calendar (abstract class) | Calendar (trait) |  |
| CalendarEngines | `China` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | none | China | ICU4X |
| CalendarEngines | `Chinese` | typealias | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | your decisions 105, 107, 189, 204; decisions 31, 32, 50, 82; icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift; you: 2026-11-20: “A bug in your Chinese calendar code: near the ends of the supported date range (about year ±271,000) - I think” | ChineseCalendar | ChineseTraditional |  |
| CalendarEngines | `ChineseCalendar` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | your decisions 107; icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | ChineseCalendar | EastAsianTraditional | ICU4C |
| CalendarEngines | `ChineseDateInner` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | none | ChineseDateInner | ICU4X |
| CalendarEngines | `Coptic` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Coptic.swift | CopticCalendar | Coptic | ICU4X |
| CalendarEngines | `CyclicYear` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift | none (UCAL_YEAR in the cycle) | CyclicYear | ICU4X |
| CalendarEngines | `Dangi` | typealias | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 188; icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | DangiCalendar | Dangi (alias) / KoreanTraditional | ICU4X |
| CalendarEngines | `DateNewError` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Errors.swift | none (UErrorCode) | DateNewError | ICU4X |
| CalendarEngines | `DateStatus` (deleted, decision 239) | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift d51a8fc 2026-04-03, Sources/CalendarCore/Calendar.swift | none | none |  |
| CalendarEngines | `EastAsianVariant` | protocol | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | none | none (Rules trait) |  |
| CalendarEngines | `EraYear` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift | none | EraYear | ICU4X |
| CalendarEngines | `Ethiopian` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Ethiopian.swift | EthiopicCalendar | Ethiopian | ICU4X |
| CalendarEngines | `EthiopianAmeteAlem` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift f413cae 2026-04-20, Sources/CalendarComplex/EthiopianAmeteAlem.swift | EthiopicAmeteAlemCalendar | Ethiopian (EthiopianEraStyle::AmeteAlem) |  |
| CalendarEngines | `GregorianArithmetic` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/GregorianArithmetic.swift | none | none (calendrical_calculations) |  |
| CalendarEngines | `Hebrew` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | your decisions 103, 189, 180; decisions 48, 92, 96, 98; icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Hebrew.swift; you: 2026-12-01: “ 1. I also want to check if my implementation for Hebrew and Amete Alem calendars in swift-foundation have pro” | HebrewCalendar | Hebrew | ICU4X |
| CalendarEngines | `HebrewDateInner` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Hebrew.swift | none | HebrewDateInner | ICU4X |
| CalendarEngines | `Indian` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Indian.swift | IndianCalendar | Indian | ICU4X |
| CalendarEngines | `IslamicAstronomical` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 30, 114; icu-swift 7fb6b1d 2026-04-20, Sources/CalendarAstronomical/IslamicAstronomical.swift; you: 2026-11-20: “in development. My proposal is to leave PlainDate<IslamicAstronomical> out until your version is ready, rather” | IslamicCalendar (ASTRONOMICAL) | HijriSimulated |  |
| CalendarEngines | `IslamicCivil` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift a7746d7 2026-04-08, Sources/CalendarAstronomical/IslamicTabular.swift | IslamicCivilCalendar | HijriTabular (Friday epoch) |  |
| CalendarEngines | `IslamicTabular` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/IslamicTabular.swift | IslamicTBLACalendar (islamic-tbla) | HijriTabular (Thursday epoch) |  |
| CalendarEngines | `IslamicUmmAlQura` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1023a62 2026-04-10, Sources/CalendarAstronomical/IslamicUmmAlQura.swift | IslamicUmalquraCalendar | HijriUmmAlQura |  |
| CalendarEngines | `Iso` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 227; icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Iso.swift | none (GregorianCalendar with ISO week rules) | Iso | ICU4X |
| CalendarEngines | `Japanese` | struct | 17add3e4 2026-11-19 17:22 The Japanese calendar for PlainDate (step A2b) |  | 2026-11-19 17:18, 0.1 h before | your decisions 155, 103, 204; decisions 15, 16, 17, 96; icu-swift 12e6128 2026-03-29, Sources/CalendarJapanese/Japanese.swift | JapaneseCalendar | Japanese | ICU4X |
| CalendarEngines | `Julian` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | your decisions 105, 189; decisions 8, 15, 227; icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Julian.swift; you: 2026-11-20: “rote them :))) Foundation's Gregorian switches to Julian before October 1582, as ICU does.  - follow this, not” | none (GregorianCalendar before the change) | Julian | ICU4X |
| CalendarEngines | `JulianArithmetic` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/JulianArithmetic.swift | none | none (calendrical_calculations) |  |
| CalendarEngines | `JulianDateInner` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Julian.swift | none | JulianDateInner | ICU4X |
| CalendarEngines | `Korea` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift | none | Korea | ICU4X |
| CalendarEngines | `Location` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/AstronomicalEngine/Location.swift | none (CalendarAstronomer's observer) | Location (calendrical_calculations) | ICU4X, your swift-foundation (port/islamic-family) |
| CalendarEngines | `Month` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift | none (UCAL_MONTH) | Month | ICU4X |
| CalendarEngines | `MonthCode` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift | none (Calendar::getTemporalMonthCode) | MonthCode | ICU4X |
| CalendarEngines | `MonthInfo` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift | none | MonthInfo | ICU4X, your swift-foundation (port/buddhist) |
| CalendarEngines | `Overflow` | enum | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi |  | 2026-11-19 16:29, 0.0 h before | your decisions 103; icu-swift 86e9b1a 2026-03-29, Sources/DateArithmetic/DateDuration.swift | none | Overflow | ICU4X |
| CalendarEngines | `Persian` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 67, 72, 95, 197; icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Persian.swift | PersianCalendar | Persian | ICU4X |
| CalendarEngines | `RataDie` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/RataDie.swift | none (Julian day: UCAL_JULIAN_DAY) | RataDie (calendrical_calculations) | ICU4X |
| CalendarEngines | `Roc` | struct | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Roc.swift | TaiwanCalendar | Roc | ICU4X |
| CalendarEngines | `Vietnam` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift 4d5ab15 2026-04-20, Sources/CalendarAstronomical/ChineseCalendar.swift | none | none |  |
| CalendarEngines | `Vietnamese` | typealias | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | decisions 170, 176, 195; icu-swift 4d5ab15 2026-04-20, Sources/CalendarAstronomical/ChineseCalendar.swift | none | none |  |
| CalendarEngines | `Weekday` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Weekday.swift | UCalendarDaysOfWeek | Weekday | ICU4X |
| CalendarEngines | `YearAmbiguity` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift | none | YearAmbiguity | ICU4X |
| CalendarEngines | `YearInfo` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift | none | YearInfo | ICU4X |
| CalendarEngines | `YearInput` | enum | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code |  | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift | none | YearInput | ICU4X |
| DatePatterns | `NameContext` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNameContext (64c6424a) | 2026-11-16 17:02, 0.1 h before | icu-swift 49d68dc 2026-03-27, Docs/Swift_Implementation_Plan.md (its plan) | DateFormatSymbols::DtContextType | none |  |
| DatePatterns | `NameWidth` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICUNameWidth (64c6424a) | 2026-11-16 17:02, 0.1 h before | icu-swift 49d68dc 2026-03-27, Docs/Swift_Implementation_Plan.md (its plan) | DateFormatSymbols::DtWidthType | none |  |
| Dates | `DateAddError` | enum | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi |  | 2026-11-19 16:29, 0.0 h before | icu-swift 86e9b1a 2026-03-29, Sources/DateArithmetic/DateDuration.swift | none (UErrorCode) | DateAddError | ICU4X |
| Dates | `DateDuration` | struct | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi |  | 2026-11-19 16:29, 0.0 h before | your decisions 103; icu-swift 86e9b1a 2026-03-29, Sources/DateArithmetic/DateDuration.swift | none (fields of Calendar::add) | DateDuration | ICU4X |
| Dates | `DateDurationUnit` | enum | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi |  | 2026-11-19 16:29, 0.0 h before | your decisions 103; icu-swift 86e9b1a 2026-03-29, Sources/DateArithmetic/DateDuration.swift | UCalendarDateFields | DateDurationUnit | ICU4X |
| RelativeDates | `RelativeUnit` | enum | 64c6424a 2026-11-19 13:29 R2, R3: the type names without the ICU prefix | ICURelativeUnit (64c6424a) | 2026-11-18 09:21, 3.6 h before | icu-swift 49d68dc 2026-03-27, Docs/Swift_Implementation_Plan.md (its plan) | UDateRelativeUnit | none |  |

### Initializers

| Module | Initializer | Forms | First commit | Your last message before | Records |
|---|---|---:|---|---|---|
| CalendarEngines | `Buddhist()` | 1 | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati | 2026-11-19 16:29, 0.6 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Buddhist.swift |
| CalendarEngines | `ChineseCalendar()` | 1 | b8d6c8a1 2026-11-19 16:58 The Chinese, Dangi and Vietnamese calendars from the user's  | 2026-11-19 16:29, 0.5 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/ChineseCalendar.swift |
| CalendarEngines | `Coptic()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Coptic.swift |
| CalendarEngines | `CyclicYear(yearOfCycle:relatedIso:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift |
| CalendarEngines | `EraYear(era:year:extendedYear:ambiguity:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift |
| CalendarEngines | `Ethiopian()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Ethiopian.swift |
| CalendarEngines | `EthiopianAmeteAlem()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift f413cae 2026-04-20, Sources/CalendarComplex/EthiopianAmeteAlem.swift |
| CalendarEngines | `Gregorian()` | 1 | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati | 2026-11-19 16:29, 0.6 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Gregorian.swift |
| CalendarEngines | `Hebrew()` | 1 | 1281cec9 2026-11-16 17:10 The package at the root: the library, the data build, and th | 2026-11-16 17:02, 0.1 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Hebrew.swift |
| CalendarEngines | `Indian()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Indian.swift |
| CalendarEngines | `IslamicAstronomical()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift 7fb6b1d 2026-04-20, Sources/CalendarAstronomical/IslamicAstronomical.swift |
| CalendarEngines | `IslamicCivil()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift a7746d7 2026-04-08, Sources/CalendarAstronomical/IslamicTabular.swift |
| CalendarEngines | `IslamicTabular()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift 1b867a2 2026-04-02, Sources/CalendarAstronomical/IslamicTabular.swift |
| CalendarEngines | `IslamicUmmAlQura()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift 1023a62 2026-04-10, Sources/CalendarAstronomical/IslamicUmmAlQura.swift |
| CalendarEngines | `Iso()` | 1 | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati | 2026-11-19 16:29, 0.6 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Iso.swift |
| CalendarEngines | `Japanese()` | 1 | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati | 2026-11-19 16:29, 0.6 h before | icu-swift 12e6128 2026-03-29, Sources/CalendarJapanese/Japanese.swift |
| CalendarEngines | `Julian()` | 1 | 1281cec9 2026-11-16 17:10 The package at the root: the library, the data build, and th | 2026-11-16 17:02, 0.1 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Julian.swift |
| CalendarEngines | `Location(latitude:longitude:elevation:utcOffset:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift 1b867a2 2026-04-02, Sources/AstronomicalEngine/Location.swift |
| CalendarEngines | `Month(integerLiteral:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift |
| CalendarEngines | `MonthCode(_:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift |
| CalendarEngines | `MonthCode(number:isLeap:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift |
| CalendarEngines | `MonthInfo(ordinal:month:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/Month.swift |
| CalendarEngines | `Persian()` | 1 | 4bc6574c 2026-11-19 16:44 The fixed-month calendars from the user's swift-foundation w | 2026-11-19 16:29, 0.3 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarComplex/Persian.swift |
| CalendarEngines | `RataDie(_:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/RataDie.swift |
| CalendarEngines | `Roc()` | 1 | 4a244c68 2026-11-19 17:05 The Gregorian-based calendars from the user's swift-foundati | 2026-11-19 16:29, 0.6 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarSimple/Roc.swift |
| CalendarEngines | `YearInput(integerLiteral:)` | 1 | 57238d80 2026-11-16 17:50 9 more calendars for date formatting, with the calendar code | 2026-11-16 17:02, 0.8 h before | icu-swift fc44b59 2026-03-27, Sources/CalendarCore/YearInfo.swift |
| Dates | `DateDuration(isNegative:years:months:weeks:days:)` | 1 | d692758c 2026-11-19 16:31 PlainDate and its arithmetic (decisions 102-105), a checkpoi | 2026-11-19 16:29, 0.0 h before | icu-swift 86e9b1a 2026-03-29, Sources/DateArithmetic/DateDuration.swift |

## 12. The data C types that an app sees through Core (162)

Named in the data build (`DataBuild/build.py`, `ICU4S_NAME("...")` in `Sources/CData/include/CData.h`). An app sees them because
Core re-exports CData (D4 question 1, open: hiding them). ICU4C and ICU4X have no type an app holds for its data (ICU4X's nearest
are its data markers); so no counterpart column.

| Who | Count |
|---|---:|
| chosen alone, never asked (a name of my own) | 141 |
| chosen alone; only mentioned in a decision of yours about something else | 12 |
| chosen alone, recorded as such | 6 |
| chosen alone; you used it later | 1 |
| approved by you with a recommendation that named it | 1 |
| in a decision of yours about the name | 1 |

| Name | Who | First commit | Renamed from | Records |
|---|---|---|---|---|
| `AlphabeticIndexData` | chosen alone, never asked (a name of my own) | 88967eec 2026-11-20 20:06 |  |  |
| `AlphabeticIndexEnglishData` | chosen alone, never asked (a name of my own) | deeef212 2026-11-23 14:25 |  |  |
| `BidiData` | chosen alone, never asked (a name of my own) | 98c9113c 2026-11-20 19:15 |  |  |
| `CaseMapData` | chosen alone, never asked (a name of my own) | 1d9be372 2026-11-20 17:43 |  |  |
| `CharsetDetectionData` | chosen alone, never asked (a name of my own) | 36b8d9aa 2026-11-20 20:13 |  |  |
| `CompactCurrencyFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUCompactCurrencyFormat (64c6424a) |  |
| `CompactUnitFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUCompactUnitFormat (64c6424a) |  |
| `CompatibilityNormalization` | chosen alone, never asked (a name of my own) | 9fd8da99 2026-11-20 17:20 |  |  |
| `ConvertedUnitFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUConvertedUnitFormat (64c6424a) |  |
| `CurrencyFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUCurrencyFormat (64c6424a) |  |
| `DateIntervalFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUDateIntervalFormat (64c6424a) |  |
| `GraphemeSegmentation` | chosen alone, never asked (a name of my own) | cfe67146 2026-11-20 17:30 |  |  |
| `IDNAData` | chosen alone, never asked (a name of my own) | 93196c1b 2026-11-20 19:48 |  |  |
| `LineSegmentation` | chosen alone, never asked (a name of my own) | 868c0ae5 2026-11-20 17:47 |  |  |
| `LineStyleSegmentation` | chosen alone, never asked (a name of my own) | 868c0ae5 2026-11-20 17:47 |  |  |
| `LocaleTransformData` | chosen alone, never asked (a name of my own) | 11a8d7d1 2026-12-06 14:34 |  |  |
| `PersonNameData` | chosen alone, never asked (a name of my own) | 868a44dd 2026-12-01 23:19 |  |  |
| `PluralRules` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUPluralRules (64c6424a) |  |
| `PropertyAge` | chosen alone, never asked (a name of my own) | a5e83a21 2026-11-20 19:38 |  |  |
| `PropertyAlphabetic` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyAsciiHexDigit` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBasicEmoji` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBidiClass` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBidiControl` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBidiMirrored` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBidiPairedBracketType` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyBlock` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyCanonicalCombiningClass` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyCaseIgnorable` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyCaseSensitive` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyCased` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenCasefolded` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenCasemapped` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenLowercased` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenNFKCCasefolded` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenTitlecased` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyChangesWhenUppercased` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyDash` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyDecompositionType` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyDefaultIgnorableCodePoint` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyDeprecated` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyDiacritic` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEastAsianWidth` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmoji` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmojiComponent` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmojiKeycapSequence` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmojiModifier` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmojiModifierBase` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyEmojiPresentation` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyExtendedPictographic` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyExtender` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyFullCompositionExclusion` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyGeneralCategory` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyGraphemeBase` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyGraphemeClusterBreak` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyGraphemeExtend` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyGraphemeLink` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyHangulSyllableType` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyHexDigit` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyHyphen` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdCompatMathContinue` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdCompatMathStart` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdContinue` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdStart` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdentifierStatus` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdeographic` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdsBinaryOperator` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdsTrinaryOperator` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIdsUnaryOperator` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIndicConjunctBreak` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIndicPositionalCategory` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyIndicSyllabicCategory` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyJoinControl` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyJoiningGroup` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyJoiningType` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyLeadCanonicalCombiningClass` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyLineBreak` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyLogicalOrderException` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyLowercase` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyMath` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyModifierCombiningMark` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyName` | chosen alone, never asked (a name of my own) | 48d803fd 2026-11-23 19:49 |  |  |
| `PropertyNameData` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfcInert` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfcQuickCheck` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfdInert` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfdQuickCheck` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfkcInert` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfkcQuickCheck` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfkdInert` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNfkdQuickCheck` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNoncharacterCodePoint` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNumericType` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyNumericValue` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPatternSyntax` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPatternWhiteSpace` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPosixAlnum` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPosixBlank` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPosixGraph` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPosixPrint` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPosixXdigit` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyPrependedConcatenationMark` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyQuotationMark` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRadical` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRegionalIndicator` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRgiEmoji` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRgiEmojiFlagSequence` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRgiEmojiModifierSequence` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRgiEmojiTagSequence` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyRgiEmojiZWJSequence` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyScript` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyScriptExtensions` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertySegmentStarter` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertySentenceBreak` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertySentenceTerminal` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertySoftDotted` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyTerminalPunctuation` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyTrailCanonicalCombiningClass` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyUnifiedIdeograph` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyUppercase` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyVariationSelector` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyVerticalOrientation` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyWhiteSpace` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyWordBreak` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyXidContinue` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `PropertyXidStart` | chosen alone, never asked (a name of my own) | a5ab8215 2026-11-20 19:27 |  |  |
| `RelativeDateFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICURelativeDateFormat (64c6424a) |  |
| `RelativeDateStyleFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICURelativeDateStyleFormat (64c6424a) |  |
| `ScriptNames` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUScriptNames (64c6424a) |  |
| `SentenceAbbreviationSegmentation` | chosen alone, never asked (a name of my own) | 35296820 2026-12-01 22:22 |  |  |
| `SentenceSegmentation` | chosen alone, never asked (a name of my own) | cfe67146 2026-11-20 17:30 |  |  |
| `SpelledOutNumberData` | chosen alone, never asked (a name of my own) | dc5997da 2026-12-06 21:25 |  |  |
| `SpoofBidiData` | chosen alone, never asked (a name of my own) | 0037d3e4 2026-11-23 14:10 |  |  |
| `SpoofData` | chosen alone, never asked (a name of my own) | d76ee6d4 2026-11-20 19:57 |  |  |
| `TitleCaseMapData` | chosen alone, never asked (a name of my own) | 1d9be372 2026-11-20 17:43 |  |  |
| `TransliterationData` | chosen alone, never asked (a name of my own) | 01a4b5e2 2026-11-20 21:34 |  |  |
| `TransliteratorIdentifier` | chosen alone, never asked (a name of my own) | e1d601e8 2026-11-23 11:47 |  |  |
| `UnicodeSetPatterns` | chosen alone, never asked (a name of my own) | 18e2273f 2026-11-23 10:48 |  |  |
| `UnitConversion` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUUnitConversion (64c6424a) |  |
| `UnitFormat` | chosen alone, never asked (a name of my own) | 64c6424a 2026-11-19 13:29 | ICUUnitFormat (64c6424a) |  |
| `WordSegmentation` | chosen alone, never asked (a name of my own) | cfe67146 2026-11-20 17:30 |  |  |
| `CalendarIdentifier` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 |  | your decisions 116 |
| `ConverterNames` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICUConverterNames (64c6424a) | your decisions 221 |
| `CurrencyIdentifier` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 |  | your decisions 116 |
| `DateFormat` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICUDateFormat (64c6424a) | your decisions 123 |
| `DateNames` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICUDateNames (64c6424a) | your decisions 123, 187 |
| `GenderData` | chosen alone; only mentioned in a decision of yours about something else | 61075a75 2026-11-20 20:17 |  | your decisions 156 |
| `LanguageNames` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICULanguageNames (64c6424a) | your decisions 187 |
| `LocaleDisplayNames` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICULocaleDisplayNames (64c6424a) | your decisions 236 |
| `NumberFormat` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICUNumberFormat (64c6424a) | your decisions 187, 182; you: 2026-11-20: “NumberFormat.tables.decimalFormatter - uh I don't like this at all. I see your reasoning is I kept our patt |
| `TimeZoneIdentifier` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 |  | your decisions 116 |
| `TimeZones` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 | ICUTimeZones (64c6424a) | your decisions 157, 179 |
| `UnitIdentifier` | chosen alone; only mentioned in a decision of yours about something else | 64c6424a 2026-11-19 13:29 |  | your decisions 116 |
| `CanonicalNormalization` | chosen alone, recorded as such | 9fd8da99 2026-11-20 17:20 |  |  |
| `CollationTables` | chosen alone, recorded as such | 0b07f576 2026-11-20 18:23 |  |  |
| `CollationTypeTables` | chosen alone, recorded as such | 0b07f576 2026-11-20 18:23 |  |  |
| `CompactNumberFormat` | chosen alone, recorded as such | 64c6424a 2026-11-19 13:29 | ICUCompactNumberFormat (64c6424a) |  |
| `ListFormat` | chosen alone, recorded as such | d193a29a 2026-11-20 17:07 |  |  |
| `MessageFormatData` | chosen alone, recorded as such | a13c65af 2026-11-20 20:30 |  |  |
| `ConverterTables` | chosen alone; you used it later | 64c6424a 2026-11-19 13:29 | ICUConverterTables (64c6424a) | you: 2026-12-03: “ames only "windows-1252". The case passes tables: ConverterTables.table, the whole set, and plain Converter |
| `LocaleIdentifier` | approved by you with a recommendation that named it | 32632c91 2026-11-20 12:45 |  | your decisions 116, 157, 215, 236, 216; you: 2026-12-06: “yes. Also name that class Locale and not LocaleIdentifier. I want a clarity what is doing what, and in the  |
| `RegionNames` | in a decision of yours about the name | 64c6424a 2026-11-19 13:29 | ICUDisplayNames (64c6424a) | your decisions 100, 237 |

