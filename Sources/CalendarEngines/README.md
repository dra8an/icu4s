# The calendar code

These 5 modules are a copy of the calendar code of the repository `icu-swift` (the folders of the same names in its `Sources`), at its commit 8fb6b3f ("Final Handoff"). Changes since (2026-11-19): `Date` is `PlainDate` (decision 103), made with an overflow option (decision 102), its `dayOfMonth` is `day`; the extended year of the Buddhist and ROC calendars is their own year, as `newDate` takes it and as in ICU4X (it was the ISO year). The packed data of a Chinese or Dangi year that is computed (not in the table) takes a new year before January 19 (it trapped). The Chinese and Korean calendars: the year of the cycle is that of ICU4X for both (ISO 4 is year 1; it counted from each calendar's epoch); the Hong Kong Observatory table is used only for the Chinese calendar (it was used for the Korean one too); the cache of computed years has a key for each variant (Korea and Vietnam shared one) and keeps 64 years (8). That repository is frozen; its README says that the work continues in swift-foundation.

`Sources/ICU4S/CalendarSystem.swift` is the one file that uses them: it turns a day into the fields that date formatting needs (era, year, month, day).

Not copied: the Hindu calendars, the Japanese calendar (ICU4S builds it on its own Gregorian calendar, as ICU4C does), the date arithmetic and the adapter for Foundation.

Since 2026-11-19 (decision 104) the engines are being taken from the user's swift-foundation work instead: `CalendarComplex/Upstream` is written by `Scripts/sync-calendars.py` (do not edit it), `CalendarComplex/FixedMonthCalendars.swift` fits it to the protocol of the engines. Done: the fixed-month calendars. The module `CalendarIslamic` is gone (`.islamic` is Umm al-Qura for now, decision 105).
