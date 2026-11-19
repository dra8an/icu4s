# The calendar code

These 5 modules are a copy of the calendar code of the repository `icu-swift` (the folders of the same names in its `Sources`), at its commit 8fb6b3f ("Final Handoff"), with no change. That repository is frozen; its README says that the work continues in swift-foundation.

`Sources/ICU4S/CalendarSystem.swift` is the one file that uses them: it turns a day into the fields that date formatting needs (era, year, month, day).

Not copied: the Hindu calendars, the Japanese calendar (ICU4S builds it on its own Gregorian calendar, as ICU4C does), the date arithmetic and the adapter for Foundation.
