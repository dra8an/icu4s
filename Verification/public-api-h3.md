# The public API audit (overnight H3, 2026-11-24)

The user's answers for H3 (QUESTIONS.md, H3): `isComplete` leaves the public API; (A) `requestedLocale` and `locale`
the same; (B) the C hooks hidden but linkable; (C) the calendar engines: a proposal only; (D) one-form initializers
everywhere, then the lower layer `package`. Changes an app could see beyond these are questions.

## Done

| Part | What | Commit |
|---|---|---|
| `isComplete` | 18 properties `package`; the demo app and the example check no longer print it; README; decision 112's amendment done | 1ebff5c |
| A | 10 `requestedLocale`/`locale` properties `package` | 1ebff5c |
| B | the 20 C hooks (`icu4sFieldsHebrew` and the other calendars, `icu4sRuleNumbersFormat`) are `@_spi(DataHooks) public`: still public symbols, so the data's C code links them (and a shared library exports them), but a plain `import` does not show them and DocC leaves them out. Size unchanged. (Tried first: `internal`; in a debug build the C symbol of an internal `@_cdecl` function stays external, but in a release build it does not, and the example apps failed to link (`_icu4s_fields_gregorian` undefined); found by `Scripts/check-example.sh`.) | 42aa2d6, (this) |

## D. One-form initializers, then the lower layer `package` (done; each new initializer for the user's review)

The factories on the data's C types (`NumberFormat.tables.formatter(...)`, `DateNames.table.names(for:in:)`, ...) are
now `@usableFromInline package`: an app does not see them, and the initializers (`@_alwaysEmitIntoClient`, compiled into
the app) call them by name, so the data tool still sees which data the app uses and whether its locale comes at run time
(`inLocaleIdentifier:`, `zone(identifier:`, ...). Every initializer calls exactly the factory it replaces, so an app
references the same data tables as before (the number layer's 4 tables stay apart: `compact:` and `currency:` choose
the table, never one initializer for all). Done by a generator from the factories' own declarations and comments
(`/tmp`, not kept: the result is in the sources).

**63 new initializers on 15 types** (2 forms each, a locale the code names and one known at run time, as decision 112):

| Type | New | Initializers (defaults left out here) |
|---|---:|---|
| `Converter` | 2 | `init?(named name: String)`<br>`init?(named name: String, swapLFNL: Bool)` |
| `LocalizedNames` | 2 | `init(locale: LocaleIdentifier)`<br>`init(locale: String)` |
| `DateIntervalSkeletonFormatter` | 1 | `init?(skeleton: String, capitalization: DateCapitalization, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)` |
| `DateRangeFormatter` | 1 | `init?(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)` |
| `DatePatternFormatter` | 9 | `init(date: DateStyle?, time: DateStyle?, calendar: CalendarIdentifier, locale: LocaleIdentifier)`<br>`init(date: DateStyle?, time: DateStyle?, calendar: CalendarIdentifier, locale: String)`<br>`init?(date: DateStyle?, time: DateStyle?, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: LocaleIdentifier)`<br>`init?(date: DateStyle?, time: DateStyle?, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)`<br>`init(skeleton: String, options: SkeletonOptions, calendar: CalendarIdentifier, locale: LocaleIdentifier)`<br>`init(skeleton: String, options: SkeletonOptions, calendar: CalendarIdentifier, locale: String)`<br>`init?(skeleton: String, options: SkeletonOptions, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)`<br>`init(pattern: String, calendar: CalendarIdentifier, locale: String, numbering: String?)`<br>`init?(pattern: String, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String, numbering: String?)` |
| `CalendarNames` | 4 | `init(for calendar: CalendarIdentifier, locale: LocaleIdentifier)`<br>`init(for calendar: CalendarIdentifier, locale: String)`<br>`init?(forCalendarIdentifier calendar: String, locale: LocaleIdentifier)`<br>`init?(forCalendarIdentifier calendar: String, locale: String)` |
| `TimeZoneRules` | 2 | `init(_ identifier: TimeZoneIdentifier)`<br>`init?(identifier: String)` |
| `DateTimeFormatter` | 1 | `init?(_ fieldSet: FS, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)` |
| `CodeNames` | 6 | `init(languages options: DisplayNameOptions, locale: LocaleIdentifier)`<br>`init(languages options: DisplayNameOptions, locale: String)`<br>`init(scripts options: DisplayNameOptions, locale: LocaleIdentifier)`<br>`init(scripts options: DisplayNameOptions, locale: String)`<br>`init(regions options: DisplayNameOptions, locale: LocaleIdentifier)`<br>`init(regions options: DisplayNameOptions, locale: String)` |
| `LocaleNamesFormatter` | 2 | `init(_ options: DisplayNameOptions), locale: LocaleIdentifier)`<br>`init(_ options: DisplayNameOptions), locale: String)` |
| `MeasureUnit` | 1 | `init?(identifier: String)` |
| `NumberOptionsFormatter` | 27 | `init(currency: CurrencyIdentifier, _ options: NumberOptions), locale: LocaleIdentifier)`<br>`init(currency: CurrencyIdentifier, _ options: NumberOptions), locale: String)`<br>`init(currencyCode: String?, _ options: NumberOptions), locale: LocaleIdentifier)`<br>`init(currencyCode: String?, _ options: NumberOptions), locale: String)`<br>`init(compact options: NumberOptions, locale: LocaleIdentifier)`<br>`init(compact options: NumberOptions, locale: String)`<br>`init(currency: CurrencyIdentifier, compact options: NumberOptions, locale: LocaleIdentifier)`<br>`init(currency: CurrencyIdentifier, compact options: NumberOptions, locale: String)`<br>`init(currencyCode: String?, compact options: NumberOptions, locale: LocaleIdentifier)`<br>`init(currencyCode: String?, compact options: NumberOptions, locale: String)`<br>`init(_ options: NumberOptions), locale: LocaleIdentifier)`<br>`init(_ options: NumberOptions), locale: String)`<br>`init(style: NumberStyle, locale: LocaleIdentifier)`<br>`init(style: NumberStyle, locale: String)`<br>`init?(pattern: String, locale: LocaleIdentifier)`<br>`init?(pattern: String, locale: String)`<br>`init(style: CurrencyStyle, currency: CurrencyIdentifier, locale: LocaleIdentifier)`<br>`init(style: CurrencyStyle, currencyCode: String, locale: String)`<br>`init?(pattern: String, currencyCode: String, locale: String)`<br>`init(unit: UnitIdentifier, _ options: NumberOptions), locale: LocaleIdentifier)`<br>`init(unit: UnitIdentifier, _ options: NumberOptions), locale: String)`<br>`init(unitIdentifier: String?, _ options: NumberOptions), locale: LocaleIdentifier)`<br>`init(unitIdentifier: String?, _ options: NumberOptions), locale: String)`<br>`init(unit: UnitIdentifier, compact options: NumberOptions, locale: LocaleIdentifier)`<br>`init(unitIdentifier: String?, compact options: NumberOptions, locale: String)`<br>`init(unitIdentifier: String?, usage: String?, _ options: NumberOptions), locale: String)`<br>`init(unitIdentifier: String?, usage: String?, _ options: NumberOptions), locale: LocaleIdentifier)` |
| `PluralRuleSet` | 2 | `init(_ type: PluralType, locale: LocaleIdentifier)`<br>`init(_ type: PluralType, locale: String)` |
| `RelativeDateStyleFormatter` | 1 | `init?(date: DateStyle?, time: DateStyle?, capitalization: DateCapitalization, calendarIdentifier: String, among calendars: [CalendarIdentifier], locale: String)` |
| `RelativeDateFormatter` | 2 | `init(style: RelativeDateStyle, capitalization: RelativeCapitalization, numberOptions: NumberOptions?, locale: String)`<br>`init(style: RelativeDateStyle, capitalization: RelativeCapitalization, numberOptions: NumberOptions?, locale: LocaleIdentifier)` |

Labels chosen alone (for review): `CodeNames(languages:locale:)`, `(scripts:locale:)`, `(regions:locale:)` (3 tables,
one result type; the options are required so that the 3 cannot be confused); `NumberOptionsFormatter(compact:locale:)`
and `(currency:compact:locale:)` (the compact tables); `NumberOptionsFormatter(unitIdentifier:usage:_:locale:)` (the
converted units, `usage` required); `CalendarNames(for:locale:)`.

**Factories made `package` whose types had initializers already:** `decimalFormatter`, `percentFormatter`,
`scientificFormatter`, `compactDecimalFormatter`, `currencyFormatter`, `unitsFormatter`, `relativeTimeFormatter`,
`dateTimeFormatter`, `dateRangeFormatter`, `messageFormat`, the collators, the alphabetic indexes, the segmenters, the
bidi resolver, the case mappers, the spoof checker, the domain name converter, the list formatters, the list genders, and
the normalizers (`ComposingNormalizer.nfc()` and the others are the API).

**Found after (S1, 2026-11-24):** StringPrep's 12 `profile()` factories (its data types are named `StringPrepRFC3491` and
so on, which the inventory missed) are `package` too; `StringPrepProfile.nameprep` and the other named profiles are the
API, and the StringPrep page uses them. And a question: `ConverterSelector(names:excluding:kind:converterNames:tables:)`
takes the data types as arguments (`ConverterNames.table`, `ConverterTables.table`): one-form initializers without them,
as `Converter(named:)` has now.

**Public symbols:** 2,742 → 2,622 (`Verification/docs-coverage.txt`; all with a comment).

**Kept public, questions for the user** (not factories: each is a function of its own with no initializer to stand
for it; hiding them takes functionality away):

| Data type | Functions | Note |
|---|---|---|
| `CurrencyFormat` | `currencyCode(ofRegion:)`, `localCurrencyCode(inLocaleIdentifier:)`, `displayName(ofCurrencyCode:inLocaleIdentifier:)` | could be static functions of `CurrencyFormatter` or a `Currency` value |
| `TimeZones` | `hasRules`, `offset`, `totalOffset` | could be members of `TimeZoneRules` |
| `DateFormat` | `calendarIdentifier(ofLocaleIdentifier:)`, `preferredCalendarIdentifiers` | the locale's calendars (decision 71's function) |
| `ConverterNames` | `aliases`, `canonicalName` (2), `isAmbiguous`, `isAmbiguousToOpen`, `standardName`, `standardNames` | ICU4C's ucnv_ name functions |
| `CollationTables` | `compare`, `sortKey`, `areInIncreasingOrder` | shortcuts; `Collator` has them: could go |
| `ListFormat` | `format`, `formatToParts` | shortcuts; `ListPatternFormatter` has them: could go |
| `UnitFormat`, `UnitConversion` | `format`, `formatNumeric`, `displayName`; `convert`, `quantity` | the demos use `convert` and `format` |
| `SpoofBidiData` | `areBidiConfusable`, `bidiSkeleton` | |
| `AlphabeticIndexData` | `bucketIndex`, `label` | |
| `RegionNames` (Core) | `name`, the subscript | |
| the Unicode properties (76) | `PropertyAlphabetic.table.alphabetic`, ... | the property API itself |

## C. The calendar engines: a proposal (not changed)

The engines are the user's design (icu-swift, then swift-foundation; decisions 103–105). They have 277 public
declarations: `CalendarProtocol` and its 16 requirements, the `DateInner` types of each family
(`GregorianDateInner`, `ChineseDateInner`, `FixedMonthDateInner`, `HebrewDateInner`), `YearInfo` and `MonthInfo` with
their parts, `RataDie` with its arithmetic, `Location`, `DateStatus`, `GregorianArithmetic` and `JulianArithmetic`
(11 and 10 functions), and the calendar types.

**What an app needs:** `PlainDate`, `PlainTime`, `PlainDateTime` and their members; the calendar types (`Gregorian`,
`Iso`, `Buddhist`, `Roc`, `Japanese`, `Hebrew`, `ChineseCalendar`, `Coptic`, `Ethiopian`, `Persian`, `Indian`, the
Islamic calendars, `Julian`); `Month`, `Weekday`, `YearInput`, `Overflow`, `DateNewError`; the name `CalendarProtocol`
(as the constraint of `PlainDate<C>`).

**What Swift does not let us hide:** a public generic type's constraint is public, and so are its requirements and
associated types: `CalendarProtocol`'s requirements and the `*DateInner` types stay public as long as `PlainDate<C>` is
generic over it.

**Options, from the least change to the most:**

1. **Hide from the documentation only** with `@_documentation(visibility: internal)` on the requirements, the
   `*DateInner` types, `RataDie`'s arithmetic, `Location`, `DateStatus`: still public (no size change), but not in
   DocC, so an app developer sees the 20-odd symbols above. The engine code does not change.
2. **`package` for what only the library calls:** `GregorianArithmetic` and `JulianArithmetic` (used by
   `CalendarComplex` and the formatters, not by apps): no size change (`package` is kept like public), smaller API.
3. **Underscored requirement names** (`_newDate`, `_toRataDie`, ...): hidden from code completion as well, but a change
   of the user's protocol, and of the copy that `Scripts/sync-calendars.py` keeps in step with swift-foundation.

**Recommendation:** 1 and 2 (no change of the engines' code or of the protocol); 3 only with the user's swift-foundation
work, if it goes that way there too.

## Measured on the demos (after H1, H2 and H3, against the demos of the night before; `Demos/build.py --shared`)

Content in bytes, static app and shared (library + app); every demo prints the same in both builds, so the C hooks as
SPI link from a shared library too.

| Demos | Static | Shared |
|---|---:|---:|
| the Unicode and text apps (06 contacts, 07 search, 08 bidi, 09 ascii, 10 domains, 11 words, 12 languages, 13 old file, 14 properties, M3) | −26,932 to −27,100 each | −26,968 to −27,216 each |
| the number apps (02 prices, 03 relative, 04 units, M2, L1) | −7,458 to −8,566 | −7,450 to −7,919 |
| the date apps (01, 05, M1, M4, M5, L2–L6, S1–SA) | +1,098 to +2,202 | +1,306 to +2,202 |

The gains are H1's (Core); H3 changes no size (hiding is not removing). The date apps pay about 1–2 KB for the two
modules they now link (`NumberingSystems`, `RegionalPreferences`).

