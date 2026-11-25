# Separable code (overnight H0, 2026-11-24)

What each small app keeps but never calls, for every area, and which cuts would let an app stop carrying it. Made by
`python3 -I -B Scripts/separable-code.py --build` (one package `work/separable` with one executable per case, built in
release as it ships and once with `-internalize-at-link` as a measuring aid only; a function of the first binary that
is not in the second is code the app keeps and never calls). Sizes are machine code (`__text`); an app's file also
carries metadata and pages, so the savings in a file are larger than these numbers, in steps of 16 KB.

## The measurements (31 small apps, each with the data of `de`)

| App | Code | Never called | Where (KB) |
|---|---:|---:|---|
| units (`UnitsFormatter`) | 351.2 | 157.4 | Units 51.7, NumberSkeletons 43.6, Numbers 19.2, Currencies 11.0, Core 10.3 |
| utf8 (`Converter.utf8.decode`) | 317.0 | 137.6 | Converters 103.0, Core 23.7 |
| alphaindex | 214.5 | 91.1 | Collation 51.9, Core 21.2, Normalization 12.9 |
| skeleton (the lower layer) | 240.5 | 85.1 | NumberSkeletons 26.2, Numbers 19.3, Currencies 11.0, Core 10.8, CompactNumbers 10.1 |
| collation | 208.4 | 70.4 | Collation 29.6, Core 21.2, Normalization 12.8 |
| date, zoned | 349 | 70 | DatePatterns 26, DateTimeFormats 14, Dates 9, CalendarCore 7, Core 5 |
| message | 425.3 | 69.1 | Numbers 20.5, DatePatterns 18.8, NumberSkeletons 12.9 |
| converter-table (windows-1252 by name) | 317.1 | 68.3 | Converters 36.6, Core 23.0 |
| decimal, percent, scientific | 124 | 41–45 | Numbers 21–26, Core 17.2 |
| currency, compact | 157 | 45–51 | Numbers 22, Core 17.2 |
| plaindate (Gregorian, arithmetic) | 151.4 | 44.0 | Core 23.7, CalendarCore 5.9, Dates 3.3, CalendarComplex 2.3 |
| the Unicode apps (nfc, bidi, segmentation, case, property, idna, spoof, charset, list) | 69–135 | 29–61 | **Core 21–23 in each**, their own module 1–17 |
| reference (a region name only) | 58.7 | 30.7 | Core 23.7 |

"(emitted by several modules)": 2–11 KB in each app are specializations of the standard library that several modules
emit again (B4); the linker keeps one copy, so they are counted once and left out of the table.

### Why code that nothing calls stays (even with the measuring flag)

Two roots keep code alive, and only the first is lifted by `-internalize-at-link`:

1. **Every external symbol is "no dead strip"** (public, `package`, `@usableFromInline`): the "never called" column.
2. **Every protocol conformance is kept** (the linker keeps the conformance records that the runtime reads), and with it
   the witness table and every method it names. A type that conforms to a protocol is kept whole, whatever calls it.
   This is why the converter families and the calendar engines stay in apps that never use them, flag or no flag: the
   numbers below show code that is "called" only in this sense. Only a module that the app does not link removes it.

## Core (H1)

In every app, Core keeps 17–24 KB that is never called (the reference app: 23.7 KB of Core's 47.0 KB):

| File | Never called in the reference app | What |
|---|---:|---|
| `Numbers.swift` | 12.2 KB | digits and numbering systems: Roman and Hebrew numerals, systems by rules, the keyword table |
| `RegionPreferences.swift` | 6.5 KB | region of a locale, hour cycle, calendars, week rules |
| `Table.swift` | 2.2 KB | name hashes, string lists, keywords |
| the rest | 2.6 KB | plural categories, tries, the simple formatter |

H1's cut (digits and numbering systems, and region preferences, in modules of their own) takes about 19 KB of code out
of every app that does not format numbers or dates (all the Unicode apps and the reference); the date and number apps
use them.

## Converters (question 54, question 26)

| App | Converter code shipped | Never called |
|---|---:|---:|
| utf8 (`Converter.utf8` only) | 247.8 KB | 103.0 KB |
| converter-table (windows-1252 by name) | 247.8 KB | 36.6 KB |

Every app that links `Converters` ships all of it (247.8 KB): ISO-2022 34.7, MBCS 29.0, ISCII 13.3, UTF-7/IMAP 11.5,
SCSU 10.7, LMBCS 7.5, compound text 7.3, BOCU-1 6.4, HZ 5.4; the selector 10.2, the converter sets 10.9, the names
16.1. Each family is a pair of types conforming to `ToUnicodeMachine`/`FromUnicodeMachine` (root 2 above), and each
public constant (`Converter.utf7`, `.scsu`, `.bocu1`, ...) names its family (root 1), so no setting inside the module
can drop them.

**Proposal (for the user):** 3 products, no code copied:

| Product | What | For |
|---|---|---|
| `Converters` | the `Converter` type, conversion and callbacks, the Unicode forms (UTF-8/16/32, CESU-8), Latin-1, ASCII | an app that only reads or writes Unicode text: about 60–70 KB instead of 248 KB |
| `TableConverters` | the converters with a mapping table (MBCS), the names and aliases, `ConverterInfo`, the selector, the sets | windows-1252, Shift_JIS, ... by name |
| `StatefulConverters` | ISO-2022, HZ, ISCII, LMBCS, compound text, SCSU, BOCU-1, UTF-7, IMAP | the legacy and special families |

An app that opens converters by a name from outside (question 26) links all 3 (or an umbrella product). The public
constants of the stateful families (`Converter.utf7`, ...) move with their product, so `Converter.utf7` needs
`import StatefulConverters` (a visible change).

## Units (question 23, closed into H0)

The units app ships 351 KB of code, 157 KB never called: Units 51.7, NumberSkeletons 43.6, Numbers 19.2, Currencies 11.0,
CompactNumbers 10.1 (its shipped code: Units 108, NumberSkeletons 73, Numbers 60, Currencies 16, CompactNumbers 13).
`UnitsFormatter` is built on the lower layer (`NumberOptionsFormatter`), and the lower layer links currencies and
compact notation: a units app carries the currency and compact code. The other small formatters (B5) are on the core's
`NumberWriter` and ship 124–158 KB.

**Proposal (for the user):** build `UnitsFormatter` on `NumberWriter` as the others, in a module of its own (product
`UnitsFormatter`, or `Units` keeps the small formatter and the lower-layer `UnitFormat` with usage and conversion moves
to `UnitConversions`); an app of `UnitsFormatter` alone would drop NumberSkeletons, Currencies and CompactNumbers:
about 100 KB of code (an estimate; measured when built). A visible change of products.

## The other areas (the largest parts never called, and the cut that would drop them)

| Area | Never called in the app | What it is | Cut (and who decides) |
|---|---|---|---|
| Numbers (decimal app) | 8.2 KB `DecimalFormatters.swift`, 2.5 KB of `NumberWriter` | `ScientificFormatter` (2.9 KB) and `PercentFormatter` (2.1 KB) with their factories, the writer's scientific path | H2: scientific notation in a module of its own (rarely used); percent stays (common, small) |
| Numbers (message, skeleton apps) | 17.5 KB `NumberStyle.swift`, 11.0 KB `Currency.swift`, 8.1 KB `CompactNotation.swift` | the style formatter (ICU4C's NumberFormat styles) and currency and compact code that the lower layer links | H2 and the units proposal: the lower layer links currencies and compact notation only through the settings that need them |
| Date formatting (date, zoned) | 14.7 KB `DateFormat.swift` (9.7 KB of it the skeleton factories), 3.9 `CalendarTable` | `DatePatternFormatter`'s skeleton and pattern API, which a `DateTimeFormatter` app does not call | H3/D4: the pattern layer (`DatePatternFormatter`, skeletons, preferred calendars) as its own product, the field-set formatter on a smaller core (the user's design: modern API plus a low-level option, kept) |
| Dates in a formatting app | 7.8 KB `DateArithmetic.swift`, 6.5 CalendarCore | the arithmetic (`added`, `until`), linked because the app imports `Dates` for `Gregorian()` | follows from the calendar split: with the Gregorian default in `DateTimeFormats` (question 24c), a formatting app needs no `Dates` |
| Collation (alphaindex) | 24.8 KB `RootCollator.swift`, 11.8 `CollationFastLatin`, 6.3 `CollationElements` | the root-only collator and the fast Latin path, which the tailored collator of an alphabetic index does not use | a proposal: the root collator in its own module, or behind the tailored one (decision 168's opt-in root is related) |
| Collation (a comparison) | 7.4 KB `SortKey.swift`, 5.1 `ScratchBuffers` | sort keys, which a comparison does not make | a proposal: sort keys as their own product (small) |
| Normalization (nfc) | 4.5 KB `Normalizer.swift`, 3.6 `NFDIterator` | the decomposing and compatibility normalizers | small; leave |
| Unicode properties | 11.5 KB `Properties.swift`, 5.3 generated | the property maps and ranges an app that asks one property does not use | H3 (public API audit): which of `PropertySource`'s members need to be public |
| Spoof, case mapping | 7.2 KB, 8.2 KB | the other checks, title casing in a lowercase app | small; leave |

## What H0 does alone, and what goes to the user

- **Done alone, nothing visible:** none of the cuts above is invisible: each moves public symbols to another module (an
  app's imports change) or makes them `package`. So H0 changes no code; H1 (Core) and H2 (Numbers) are the user's
  plan of the night and follow with their own measurements.
- **For the user (the morning summary lists them):** the calendar split (a product for the other calendars, measured
  −52 KB content on a Gregorian app), the converters in 3 products (about −180 KB of code on a UTF-8 app, estimated), the
  units formatter on the core writer (about −100 KB, estimated), the date pattern layer as its own product, the root
  collator and sort keys.

Rule for what H0 does alone: only what no app can see (internal, a move inside the library). A new product, a split of a
product, or a changed public API is a proposal for the user.

## Calendars: can the engines be split? (the user's request: "try to see if calendars can be broken ... I would like to be proven wrong here")

Analysis only; no code was changed.

### What the engines are made of

`CalendarComplex` (12 files) holds 4 families, each an icu4s wrapper over code copied unchanged from the user's
swift-foundation work (`Upstream/`, written by `Scripts/sync-calendars.py`):

| Family | Files | Objects (bytes, all segments) |
|---|---|---:|
| Gregorian, ISO, Buddhist, ROC, Japanese | `GregorianCalendars`, `Upstream/Gregorian`, `Upstream/CalendarEra` | 63,280 + 9,657 + 24,432 |
| Chinese, Dangi (and the Vietnamese variant) | `ChineseCalendars`, `Upstream/ChineseRules` | 69,352 + 40,821 |
| Fixed-month: Coptic, Ethiopian (2), Persian, Indian, Islamic (civil, tabular, Umm al-Qura, astronomical) | `FixedMonthCalendars`, `Upstream/FixedMonthArithmetic` | 60,608 + 22,124 |
| Hebrew | `Hebrew`, `Upstream/HebrewArithmetic` | 38,432 + 21,589 |
| shared | `Upstream/CalendarAstronomy` 29,054; `Upstream/Shims` 11,664; `Upstream/CalendarUtility` 3,280 | |

### What they share (every cross-file use, from the code)

| Shared piece | Used by |
|---|---|
| `_CalendarAstronomy` (solar longitude, new moons, and 2 Gregorian helpers: `gregorianRataDie`, `gregorianYear`) | Chinese (the astronomy and the helpers); fixed-month (only the 2 Gregorian helpers, for the Indian and Persian years) |
| `_CalendarGregorian.isLeapYear` (in `Upstream/Gregorian`, the Gregorian family's file) | fixed-month (the Indian calendar's leap years) |
| `_CalendarUtility.floorDiv` | fixed-month (7 uses), Hebrew (3) |
| `Shims` (`Calendar.Identifier`, `Calendar.SearchDirection`, `GregorianCalendarError`: the names the copied code uses from the rest of Foundation) | eras, Gregorian, Chinese, fixed-month |

The Gregorian family uses nothing of the other families: not the astronomy, not the utility. The dependencies run
one way, from the others to Gregorian pieces.

### The overlap the user means

The same arithmetic exists several times, from different sources:

- **Gregorian days, 4 times:** `CalendarSimple/GregorianArithmetic` (icu-swift, public), `_CalendarGregorian` (swift-foundation),
  `_CalendarAstronomy.gregorianRataDie`/`gregorianYear` (swift-foundation, inside the astronomy), and the core's own
  Gregorian-based calendars for formatting (`DatePatterns`, decision 123).
- **Astronomy, 2 times, and neither is complete for all uses:** `Upstream/CalendarAstronomy` (swift-foundation's, for
  its Chinese engine, with the Hong Kong Observatory table) and `Sources/Calendars/Astronomer.swift` (a port of ICU4C's
  `astro.cpp`, for formatting the Islamic and Chinese calendars exactly as ICU4C does: "another way to compute the moon
  gives another day for some months"). The Islamic astronomical engine in `CalendarComplex` is not the one that
  formatting uses.

### Can the Gregorian family stand alone? Yes: tried in a copy, it builds and saves 52 KB

**Why it matters.** A Gregorian-only app (`plaindate`: a date and one month added) ships 47.6 KB of calendar-engine
code, and only 2.3 KB of it counts as never called: Chinese 12.1 KB, fixed-month 10.7, Hebrew 7.3, astronomy 7.0 are
kept because each calendar is a public type conforming to `CalendarProtocol` (root 2 above). Nothing inside the module
can drop them; only a module the app does not link.

**The attempt** (in a copy of the repository under /tmp, 2026-11-24; the project was not changed): a second module
`CalendarOther` with the Chinese, fixed-month and Hebrew families, the astronomy and `_CalendarUtility`;
`CalendarComplex` keeps the Gregorian family, the eras, `_CalendarGregorian` and the shims; `Calendars` (formatting of
the other calendars) depends on both; `Dates` re-exports `CalendarComplex` only. What it took:

- 4 access words: `Calendar`, `Calendar.Identifier`, `Calendar.SearchDirection` and `GregorianCalendarError` in the
  hand-written `Upstream/Shims.swift` become `package`, and the wrapper `final class _CalendarGregorian` (written by
  `Scripts/sync-calendars.py`, not the copied text) becomes `package`; its `isLeapYear` already was.
- 3 import lines at the top of each moved `Upstream/` file (the script would write them, as it writes the header).
- No line of the copied swift-foundation code changed, nothing copied, no logic touched.

Result: the whole library builds; only the tests that use `Hebrew()` and the others through `Dates` need the new import.

| The Gregorian-only app (same source, same data, clean release, stripped) | File | Content | Code |
|---|---:|---:|---:|
| today | 283,840 | 208,002 | 151.4 KB |
| with the split | 223,952 | 155,782 | 114.7 KB |
| saved | **59,888 (21%)** | **52,220 (25%)** | 36.7 KB |

The calendar engines in that app: 48.3 KB today, 11.7 KB with the split.

**What the user's concern is, and what it is not.** The overlap is real (the Gregorian days computed in 4 places, 2
astronomies, neither complete for every use), and it is a reason to reconcile that code some day; but it does not
block this split, because the dependencies run one way only (the other families use 2 Gregorian helpers and the shims;
the Gregorian family uses nothing of theirs). A finer split is harder: the fixed-month calendars (Indian, Persian) use
the astronomy file's 2 Gregorian helpers, so Chinese and fixed-month stay together unless those helpers move; Hebrew
alone needs only `_CalendarUtility` and could be a third module.

**Proposal (for the user, a visible change):** `Dates` (and so `PlainDate`, `Gregorian`, `Iso`, `Buddhist`, `Roc`,
`Japanese`) without the other engines, and a product for the others (for example `OtherCalendars`: `Hebrew`,
`ChineseCalendar`, `Coptic`, `Persian`, `Indian`, the Islamic calendars), which an app that names them adds; the
formatting product `Calendars` depends on it. `Scripts/sync-calendars.py` writes the moved files to the new folder with
their imports. After that the open part of question 24c can be done without cost: `DateTimeFormats` can depend on the
small `CalendarComplex`, so `ZonedDateTime` gets the Gregorian default too.
