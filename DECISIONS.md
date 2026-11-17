# Decisions made without the user

Each entry: the date, the decision, the reason, and how to change it. The user was away; these are for review.

## 2026-11-16

1. **The repository is the folder `icu4s`, with the experiments inside it.** The package is at the root, so an app depends on the repository itself. The experiments stay as the record of how each decision was reached; their `work` folders (builds of ICU4C, copies of CLDR) are not in git. *To change:* move `experiments` to its own repository; nothing in the package reads it, except the two scripts that use the ICU4C build of experiment 02 by default.

2. **The app-side tool is a port of the Python tool, line by line, and it writes the same bytes.** I checked this with `diff` on the manifest and all data files of the example app before the next decision changed the data. The Python tool stays in `experiments/08-locale-list` and is no longer used. The data build stays in Python: only the maintainers of the data run it.

3. **Tests have 2 levels.** `swift test` needs nothing but the repository. It holds samples of ICU4C output for 30 locales (`Tests/Golden`, 1.5 MB). The comparison for every locale needs a build of ICU4C, so it is a script (`Scripts/verify-icu4c.sh`); its last result is in `Verification/results.txt`. *Reason:* the full output of ICU4C is 50 MB for the date names alone.

4. **A locale identifier has one form everywhere: BCP 47 with a variant in small letters** (`en-US-posix`, not `en-US-POSIX`). This is the form that the manifest format already specifies. The data used the form of the CLDR file names, so a lookup of `en-US-posix` found no locale and fell back to `en-US`. A test found it. The symbol is `icu4s_locale_en_US_posix`.

5. **The library can read a data set that is loaded at run time** (`Sources/ICU4STestSupport`). Tests and the comparison need the full data and many cuts in one program. This is not a product for apps yet; the design names "a data file" as the third form, and this is its start.

6. **"Cover ALL tests in ICU4C".** The test suites of ICU4C for the 5 components are tens of thousands of lines of C and C++. I do it in this order for each component: first the comparison of every locale with ICU4C itself (this covers the data), then the data-driven test files of ICU (they need only a reader), then the test functions of the C++ suites, ported one file at a time. `Verification/icu4c-tests.md` lists each test file of ICU4C with its state: ported, not applicable, or open.
