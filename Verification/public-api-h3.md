# The public API audit (overnight H3, 2026-11-24)

The user's answers for H3 (QUESTIONS.md, H3): `isComplete` leaves the public API; (A) `requestedLocale` and `locale`
the same; (B) the C hooks hidden but linkable; (C) the calendar engines: a proposal only; (D) one-form initializers
everywhere, then the lower layer `package`. Changes an app could see beyond these are questions.

## Done

| Part | What | Commit |
|---|---|---|
| `isComplete` | 18 properties `package`; the demo app and the example check no longer print it; README; decision 112's amendment done | 1ebff5c |
| A | 10 `requestedLocale`/`locale` properties `package` | 1ebff5c |
| B | the 20 C hooks (`icu4sFieldsHebrew` and the other calendars, `icu4sRuleNumbersFormat`) `internal`: an internal `@_cdecl` function keeps its external C symbol (`nm -m`: "external [no dead strip]"), so the data's C code and a shared library still link it; it is gone from the Swift API and the docs. No size change (the C symbol was and is kept). | 42aa2d6 |

## C. The calendar engines: a proposal (not changed)

The engines are the user's design (icu-swift, then swift-foundation; decisions 103–105). They have 297 public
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
