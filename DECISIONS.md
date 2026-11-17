# Decisions made without the user

Each entry: the date, the decision, the reason, and how to change it. The user was away; these are for review.

## 2026-11-16

1. **The repository is the folder `icu4s`, with the experiments inside it.** The package is at the root, so an app depends on the repository itself. The experiments stay as the record of how each decision was reached; their `work` folders (builds of ICU4C, copies of CLDR) are not in git. *To change:* move `experiments` to its own repository; nothing in the package reads it, except the two scripts that use the ICU4C build of experiment 02 by default.

2. **The app-side tool is a port of the Python tool, line by line, and it writes the same bytes.** I checked this with `diff` on the manifest and all data files of the example app before the next decision changed the data. The Python tool stays in `experiments/08-locale-list` and is no longer used. The data build stays in Python: only the maintainers of the data run it.

3. **Tests have 2 levels.** `swift test` needs nothing but the repository. It holds samples of ICU4C output for 30 locales (`Tests/Golden`, 1.5 MB). The comparison for every locale needs a build of ICU4C, so it is a script (`Scripts/verify-icu4c.sh`); its last result is in `Verification/results.txt`. *Reason:* the full output of ICU4C is 50 MB for the date names alone.

4. **A locale identifier has one form everywhere: BCP 47 with a variant in small letters** (`en-US-posix`, not `en-US-POSIX`). This is the form that the manifest format already specifies. The data used the form of the CLDR file names, so a lookup of `en-US-posix` found no locale and fell back to `en-US`. A test found it. The symbol is `icu4s_locale_en_US_posix`.

5. **The library can read a data set that is loaded at run time** (`Sources/ICU4STestSupport`). Tests and the comparison need the full data and many cuts in one program. This is not a product for apps yet; the design names "a data file" as the third form, and this is its start.

6. **"Cover ALL tests in ICU4C".** The test suites of ICU4C for the 5 components are tens of thousands of lines of C and C++. I do it in this order for each component: first the comparison of every locale with ICU4C itself (this covers the data), then the data-driven test files of ICU (they need only a reader), then the test functions of the C++ suites, ported one file at a time. `Verification/icu4c-tests.md` lists each test file of ICU4C with its state: ported, not applicable, or open.

7. **Date formatting: the API.** `ICUDateFormat.tables.formatter(date: .full, time: .short, calendar: .gregorian, in: .de)`, in the same style as the names. `ICUDateFormat.tables` is one value that refers to 3 tables (date names, date patterns, numbers), so one expression in the app pulls in all the data of date formatting. A point in time is `secondsSince1970` with an offset from UTC; the library does not use Foundation. A layer for `Foundation.Date` can come on top. *To change:* the names are in `DataBuild/build.py` (`VALUES`) and `Sources/ICU4S/DateFormat.swift`.

8. **The Gregorian calendar is the one of ICU4C: the Julian calendar before 15 October 1582.** So the dates are the same as ICU4C for every year.

9. **Two new kinds: `dates/patterns` (code 4) and `numbers` (code 3).** The names are from the list of the manifest format. `numbers` has only its first part: the numbering system of each locale and the digits of each system.

10. **A cut keeps the digits of a numbering system only when something uses the system:** a kept locale has it as its default, or a kept pattern names it, or the manifest names it (key `numbering-system`). Without this, every app with a date would ship the digits of all 78 systems (3.5 KB); with it, the numbers of German are 98 bytes.

11. **The rules of the day periods ("3 in the afternoon") are in the table of date names,** under the calendar 0, which means "no calendar". They are found as ICU4C finds them, by the identifier without its last part, not by the parents of CLDR.

12. **The pattern that joins a date and a time is always the "at time" form,** as in ICU4C (`5. Januar 2024 um 09:07`). CLDR also has a plain form and a "relative" form; they are in the data and not used yet.

13. **Differences from ICU4C that have a known cause are listed in `Verification/known-differences.md`,** and the tests expect exactly them. A new difference fails a test.

14. **The calendar code is a copy of 5 modules of `icu-swift`** (`Sources/Calendars`, with a README that names the commit). `icu-swift` is frozen and has no license file; it is your repository. *Reason:* the package must build on its own, and the calendars there are verified. *To change:* replace `Sources/Calendars` with a dependency (swift-foundation, when its calendars are public), and adapt the one file that uses it, `Sources/ICU4S/CalendarSystem.swift`.

15. **The Gregorian, ISO 8601, Buddhist, ROC and Japanese calendars are not from those modules.** ICU4C builds these 5 on its Gregorian calendar with the Julian calendar before 1582; the modules use the Gregorian calendar for all time. To give the dates of ICU4C, `ICU4S` has its own small Gregorian calendar and builds the other 4 on it.

16. **Every app that formats dates links the code of all calendars** (the choice of a calendar is by its identifier, at run time). The data is cut by calendar; the code is not. This is the open question "identifier values or calendar types" of the design: with calendar types, an app would link only the calendars that it names. I did not decide it; the measured cost is in `Verification/example.txt` (the size of the example app).

17. **The eras of the Japanese calendar are a table in the code** (5 eras with their first days, `CalendarSystem.japaneseEras`). They are data of CLDR (`supplementalData.xml`) and should come from the data, so that a new era needs no new code. Not done yet.
