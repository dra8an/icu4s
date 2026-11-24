# The demos

Small apps that use icu4s, one for each scenario (decision 180), and what each one costs. The report with the numbers is
`Verification/demos-report.md`.

| Folder | What it shows |
|---|---|
| `01-date-time` | a date and a time in a locale and a time zone (`DateTimeFormatter`, field sets, `ZonedDateTime`) |
| `02-prices` | prices: currencies, compact numbers, percent |
| `03-relative` | relative dates and times ("yesterday", "in 3 days") |
| `04-units` | units: conversion and mixed units ("5 ft, 10 in") |
| `05-messages` | messages with plurals, and lists |
| `06-contacts` | a contact list: collation and the alphabetic index |
| `07-search` | search as you type: collation search and normalization |
| `08-bidi` | right-to-left text in display order |
| `09-ascii` | transliteration to ASCII |
| `10-domains` | IDNA and spoof checks |
| `11-words` | segmentation and case mapping |
| `12-languages` | a language picker: display names |
| `13-old-file` | an old file: charset detection and converters |
| `14-properties` | Unicode properties and sets |
| `M1` … `M5` | modules that are not related, mixed: how the size adds up |
| `L1` … `L6` | a growth ladder: each step adds modules |
| `S1` … `SA` | M1 with 1, 5, 20 and all locales |

Each folder is a package with the app (`Sources/Demo…/main.swift`), its data target (`Sources/Demo…Data`: the data tool
writes it; only a placeholder is in git) and a wrapper target (`Sources/Demo…Kit`) that re-exports the demo's modules as a
dynamic library; `Shared/` is the same app linked against that library.

    python3 -I -B Demos/build.py [--shared] [demo ...]     # writes the packages and the data, builds, measures
    python3 -I -B Demos/report.py                          # writes Verification/demos-report.md
    cd Demos/06-contacts && swift run -c release           # after build.py: run one demo

`build.py` holds the demos' code; the packages are written from it.
