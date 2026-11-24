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

### Can the Gregorian family stand alone?

(Measurements of the `plaindate` and `date` cases follow below when the build is done.)
