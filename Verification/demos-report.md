# The demos: what each one costs

Made by `python3 -I -B Demos/build.py --shared` and `python3 -I -B Demos/report.py` (decision 180) at ec17e5b, with Apple Swift version 6.4.2 (swiftlang-6.4.2.1.9 clang-2100.4.1.1); macOS arm64, release, stripped. Each demo is a package of its own under `Demos/`; run one with `swift run -c release` in its folder after `Demos/build.py` has written its data.

- **Data**: the bytes the data tool writes into the app (the kinds and the locales the app's code and its `icu-data.json` name).
- **Static app**: the app with icu4s linked into it, stripped: the file / its content (the sum of its sections; the file moves in steps of 16 KB pages). The data is inside it.
- **Shared**: a dynamic library built only for this app (a wrapper target of the demo that re-exports its modules: the `…Kit` product), stripped with `strip -x`, and the app linked against it (with the same data): library content / app content. The library exports all public code of its modules, so it keeps more than the static link, which keeps only what the app reaches.
- The Swift runtime is a system library and is counted in neither. The reference app (only a region's name) is 129.6 KB of file.

## Scenarios and mixed demos

| Demo | APIs used | Modules | Data | Static app (file / content) | Shared: library / app (content) | Shared total |
|---|---|---|---|---|---|---|
| **01-date-time** A date and a time in a locale and a time zone | `ZonedDateTime(secondsSince1970:zone:calendar:)`<br>`DateTimeFormatter(_:locale:)`<br>`DateFieldSet.yearMonthDayWeekday/.yearMonthDay .withTime()`<br>`TimeFieldSet.time().withZone(.genericLong)` | DateTimeFormats, Dates | 14.0 KB (dates/names 5.0 KB, dates/patterns 4.6 KB, numbers 0.6 KB, regions/preferences 0.1 KB, zones/names 1.4 KB, zones/rules 1.1 KB); locales: de, en | 580.2 KB / 481.0 KB | 467.4 KB / 16.5 KB | 483.9 KB |
| **02-prices** Prices: currencies, compact numbers, percent | `DecimalNumber`<br>`CurrencyFormatter(currency:width:locale:)`<br>`CompactDecimalFormatter(locale:long:)`<br>`PercentFormatter(locale:)` | Numbers, Currencies, CompactNumbers | 6.9 KB (currencies 0.3 KB, numbers 0.6 KB, numbers/compact 4.2 KB, plurals 0.3 KB); locales: de, en | 301.3 KB / 229.6 KB | 222.7 KB / 9.0 KB | 231.7 KB |
| **03-relative** Relative dates and times | `RelativeTimeFormatter(unit:width:numeric:locale:)` | RelativeDates | 14.6 KB (dates/relative 12.3 KB, numbers 0.6 KB, plurals 0.3 KB); locales: de, en | 447.7 KB / 360.7 KB | 346.7 KB / 16.1 KB | 362.9 KB |
| **04-units** Units: conversion and mixed units | `UnitConversion.tables.convert(_:from:to:)`<br>`UnitsFormatter(unit:width:locale:)`<br>`UnitFormat.tables.format(measures:)` | Units | 33.3 KB (numbers 0.6 KB, plurals 0.3 KB, units 6.3 KB, units/conversion 24.7 KB); locales: de, en | 578.7 KB / 478.6 KB | 445.6 KB / 35.5 KB | 481.1 KB |
| **05-messages** Messages with plurals and lists | `MessageFormat(_:locale:) with plural`<br>`MessageFormat.format(named:)`<br>`ListPatternFormatter(_:width:locale:)` | MessageFormats, Lists | 16.9 KB (currencies 0.1 KB, dates/names 5.0 KB, dates/patterns 4.6 KB, lists 0.6 KB, numbers 0.6 KB, numbers/compact 4.2 KB, plurals 0.3 KB, regions/preferences 0.1 KB); locales: de, en | 674.5 KB / 573.2 KB | 556.1 KB / 20.0 KB | 576.1 KB |
| **06-contacts** A contact list: collation and the alphabetic index | `Collator(locale:)`<br>`Collator.areInIncreasingOrder`<br>`AlphabeticIndex(locale:)`<br>`AlphabeticIndex.sections(of:name:)` | Collation, AlphabeticIndexes | 625.4 KB (alphaindex 0.4 KB, collation 587.7 KB, normalization 37.2 KB); locales: none | 971.2 KB / 903.7 KB | 266.7 KB / 639.5 KB | 906.2 KB |
| **07-search** Search as you type: collation search and normalization | `ComposingNormalizer.nfc().normalize`<br>`Collator(locale:options:) primary strength`<br>`Collator.ranges(of:in:)` | Collation, CollationSearch, Normalization | 625.0 KB (collation 587.7 KB, normalization 37.2 KB); locales: none | 971.4 KB / 909.7 KB | 284.6 KB / 627.3 KB | 912.0 KB |
| **08-bidi** Bidi: right-to-left text in display order | `BidiResolver().resolve(_:direction:)`<br>`BidiText.reordered(_:)`<br>`BidiText.runs(_:)` | Bidi | 19.1 KB (bidi 19.1 KB); locales: none | 183.5 KB / 127.2 KB | 107.7 KB / 21.5 KB | 129.2 KB |
| **09-ascii** Transliteration to ASCII | `Transliterator([TransliteratorIdentifier])`<br>`.anyLatin, .latinASCII`<br>`Transliterator.transliterate` | Transliteration | 502.9 KB (casemap 31.2 KB, casemap/title 12.7 KB, normalization 37.2 KB, normalization/compat 26.3 KB, properties/gc 22.2 KB, properties/sc 6.9 KB, segmentation/word 19.5 KB, transliteration 346.7 KB); locales: none | 1016.1 KB / 933.2 KB | 429.7 KB / 506.2 KB | 935.9 KB |
| **10-domains** IDNA and spoof checks | `DomainNameConverter().toASCII/toUnicode`<br>`SpoofChecker().areConfusable`<br>`SpoofChecker.skeleton`<br>`SpoofChecker.check` | IDNA, Spoof | 204.9 KB (idna 74.4 KB, normalization 37.2 KB, spoof 93.3 KB); locales: none | 419.2 KB / 357.5 KB | 152.2 KB / 207.3 KB | 359.5 KB |
| **11-words** Segmentation and case mapping | `WordSegmenter(locale:).segments`<br>`LineSegmenter(locale:)`<br>`CaseMapper().uppercase(_:locale:)`<br>`TitlecaseMapper().titlecase(_:boundaries:locale:)` | Segmentation, CaseMapping | 88.0 KB (casemap 31.2 KB, casemap/title 12.7 KB, segmentation/line 24.4 KB, segmentation/word 19.5 KB); locales: none | 246.8 KB / 195.3 KB | 105.9 KB / 91.5 KB | 197.4 KB |
| **12-languages** A language picker: display names | `LanguageNames.table.names(in:)`<br>`CodeNames.name(for:)`<br>`LocaleDisplayNames.tables.names(in:)`<br>`LocaleNamesFormatter.localeDisplayName` | DisplayNames, LocaleNames | 50.1 KB (names/languages 17.4 KB, names/locales 23.4 KB, names/regions 5.8 KB, names/scripts 3.5 KB); locales: de | 330.1 KB / 268.4 KB | 217.5 KB / 52.6 KB | 270.2 KB |
| **13-old-file** An old file: charset detection and converters | `CharsetDetector().detect`<br>`CharsetMatch.charset/.language`<br>`Converter(named:names:tables:)`<br>`Converter.decode` | CharsetDetection, Converters | 5078.5 KB (charsetdetection 12.0 KB, converters 5003.9 KB, converters/names 62.6 KB); locales: none | 5614.8 KB / 5514.5 KB | 433.6 KB / 5083.5 KB | 5517.1 KB |
| **14-properties** Unicode properties and sets | `UnicodeSet(pattern:)`<br>`UnicodeSet.count/contains/pattern`<br>`EnumeratedProperty.script.value`<br>`BinaryProperty.alphabetic.contains` | UnicodeProperties, UnicodeSets | 13.4 KB (properties/Alpha 6.1 KB, properties/sc 6.9 KB, unicodeset/patterns 0.3 KB); locales: none | 259.2 KB / 194.7 KB | 181.0 KB / 16.1 KB | 197.1 KB |
| **M1-date-names-collation-numbers** M1: a date, display names, collation, numbers | `DateTimeFormatter`<br>`RegionNames.regions.names`<br>`LanguageNames.table.names(in:)`<br>`Collator.areInIncreasingOrder`<br>`DecimalFormatter`<br>`CurrencyFormatter` | DateTimeFormats, DisplayNames, Collation, Numbers, Currencies, Dates | 657.7 KB (collation 587.7 KB, currencies 0.2 KB, dates/names 2.7 KB, dates/patterns 3.5 KB, names/languages 17.4 KB, names/regions 5.8 KB, normalization 37.2 KB, numbers 0.5 KB, plurals 0.1 KB, regions/preferences 0.1 KB, zones/names 1.2 KB, zones/rules 1.1 KB); locales: de | 1588.3 KB / 1449.3 KB | 786.5 KB / 666.6 KB | 1453.1 KB |
| **M2-units-relative-lists** M2: units, relative dates, lists | `UnitsFormatter`<br>`UnitConversion.tables.convert`<br>`RelativeTimeFormatter`<br>`ListPatternFormatter` | Units, RelativeDates, Lists | 42.7 KB (dates/relative 7.3 KB, lists 0.3 KB, numbers 0.5 KB, plurals 0.1 KB, units 9.6 KB, units/conversion 24.7 KB); locales: de | 633.4 KB / 541.2 KB | 498.4 KB / 46.0 KB | 544.4 KB |
| **M3-translit-collation-segmentation** M3: transliteration, collation, segmentation | `Transliterator(.cyrillicLatin)`<br>`Collator(locale: .ru)`<br>`WordSegmenter(locale:)` | Transliteration, Collation, Segmentation | 749.0 KB (casemap 31.2 KB, casemap/title 12.7 KB, collation 588.1 KB, normalization 37.2 KB, normalization/compat 26.3 KB, segmentation/word 19.5 KB, transliteration 33.8 KB); locales: ru | 1430.6 KB / 1336.1 KB | 582.7 KB / 756.6 KB | 1339.3 KB |
| **M4-money-messages-hebrew** M4: numbers, currencies, messages, a non-Gregorian calendar | `CurrencyFormatter`<br>`MessageFormat plural`<br>`ZonedDateTime with Hebrew()`<br>`DateTimeFormatter(_:calendar: .hebrew, locale:)` | Numbers, Currencies, MessageFormats, DateTimeFormats, Calendars, Dates | 14.7 KB (currencies 0.2 KB, dates/names 3.8 KB, dates/patterns 4.5 KB, numbers 0.6 KB, numbers/compact 3.9 KB, plurals 0.2 KB, regions/preferences 0.1 KB, zones/names 0.7 KB, zones/rules 0.7 KB); locales: he | 893.5 KB / 776.8 KB | 761.9 KB / 18.6 KB | 780.5 KB |
| **M5-nearly-everything** M5: nearly every module | `one call of each module` | DateTimeFormats, DisplayNames, LocaleNames, Collation, CollationSearch, Numbers, Currencies, CompactNumbers, Units, RelativeDates, Lists, MessageFormats, Normalization, Segmentation, CaseMapping, Bidi, Transliteration, IDNA, Spoof, UnicodeSets, CharsetDetection, Converters, AlphabeticIndexes, Dates | 6100.3 KB (alphaindex 0.4 KB, bidi 19.1 KB, casemap 31.2 KB, casemap/title 12.7 KB, charsetdetection 12.0 KB, collation 587.7 KB, converters 5003.9 KB, converters/names 62.6 KB, currencies 0.1 KB, dates/names 2.7 KB, dates/patterns 3.5 KB, dates/relative 7.3 KB, idna 74.4 KB, lists 0.3 KB, names/languages 17.4 KB, names/locales 23.4 KB, names/regions 5.8 KB, names/scripts 3.5 KB, normalization 37.2 KB, normalization/compat 26.3 KB, numbers 0.5 KB, numbers/compact 3.3 KB, plurals 0.1 KB, regions/preferences 0.1 KB, segmentation/word 19.5 KB, spoof 93.3 KB, transliteration 43.8 KB, unicodeset/patterns 0.3 KB, units 5.6 KB, zones/names 1.2 KB, zones/rules 1.1 KB); locales: de | 8451.9 KB / 8205.5 KB | 2096.7 KB / 6115.1 KB | 8211.9 KB |

## Growth ladder

Each step adds modules to the one before; the app calls one thing of each. Static links only.

| Step | Modules | Data | + data | Static content | + code and data |
|---|---|---|---|---|---|
| L1-numbers | Numbers | 0.6 KB | – | 153.4 KB | – |
| L2-dates | Numbers, DateTimeFormats, Dates | 9.2 KB | +8.6 KB | 560.7 KB | +407.4 KB |
| L3-display-names | Numbers, DateTimeFormats, DisplayNames, Dates | 26.6 KB | +17.4 KB | 603.3 KB | +42.6 KB |
| L4-collation | Numbers, DateTimeFormats, DisplayNames, Collation, Dates | 651.6 KB | +624.9 KB | 1417.7 KB | +814.4 KB |
| L5-transliteration | Numbers, DateTimeFormats, DisplayNames, Collation, Transliteration, Dates | 785.2 KB | +133.6 KB | 1880.0 KB | +462.3 KB |
| L6-bidi-segmentation | Numbers, DateTimeFormats, DisplayNames, Collation, Transliteration, Bidi, Segmentation, Dates | 804.3 KB | +19.1 KB | 1938.6 KB | +58.6 KB |

## M1 with more locales

M1 (a date, display names, collation, numbers and a currency) with the data of 1, 5, 20 and all locales (its code is the same; `icu-data.json` lists the locales).

| Locales | Data | Static file | Static content |
|---|---|---|---|
| 1 locale | 657.7 KB | 1588.3 KB | 1449.2 KB |
| 5 locales | 741.1 KB | 1668.9 KB | 1532.7 KB |
| 20 locales | 1598.4 KB | 2524.7 KB | 2390.0 KB |
| all locales | 5485.0 KB | 6492.3 KB | 6327.8 KB |

## Outputs

What each demo prints (the static and the shared app print the same; checked by Demos/build.py).

**01-date-time**

```
Sonntag, 23. November 2025 um 14:33
11/23/25, 2:33 PM
14:33 Mitteleuropäische Zeit
```

**02-prices**

```
1.234,50 €
1,234.50 US dollars
1.2M
2,5 Millionen
12,5 %
```

**03-relative**

```
yesterday
in 3 Tagen
vor 2 Std.
```

**04-units**

```
160,9 km/h
2 Liter
5 ft, 10 in
```

**05-messages**

```
1 Datei in Bilder
12 Dateien in Dokumente
Anna, Ben und Clara
tea, coffee, or water
```

**06-contacts**

```
Abel, Ärger, Bach, Ćosić, Mueller, Müller, Öztürk, Zoe
A ["Abel", "Ärger"]
B ["Bach"]
C ["Ćosić"]
M ["Mueller", "Müller"]
O ["Öztürk"]
Z ["Zoe"]
```

**07-search**

```
muller ["Müller", "Müller"]
MÜLLER ["Müller", "Müller"]
ludensch ["Lüdensch"]
```

**08-bidi**

```
Order 123 םולש done
["LTR: Order ", "LTR: 123", "RTL: שלום ", "LTR:  done"]
```

**09-ascii**

```
Ελληνικά → Ellenika
Москва → Moskva
日本語 → ri ben yu
Ærøskøbing → AEroskobing
```

**10-domains**

```
xn--bcher-kva.example münchen.de
true Hello
fails the checks
```

**11-words**

```
["the", "quick", "ĳsselmeer", "fox", "it", "jumps"]
STRASSE UND FLUSS
The Quick Ĳsselmeer Fox. It Jumps!
7 line break opportunities
```

**12-languages**

```
en Englisch
fr Französisch
ja Japanisch
sw Suaheli
zh-Hant-TW Chinesisch (Traditionell, Taiwan)
en-GB Englisch (Vereinigtes Königreich)
pt-BR Portugiesisch (Brasilien)
```

**13-old-file**

```
ISO-8859-1 de 45
Grüße aus Köln, schöne Äpfel und Bären. Ça va? Où est la gare?
```

**14-properties**

```
123 true
true false
[µ]
```

**M1-date-names-collation-numbers**

```
23. November 2025 um 14:33
["Deutschland", "Frankreich", "Japan", "Österreich", "Schweiz"]
Französisch
1.234.567,891 19,90 CHF
```

**M2-units-relative-lists**

```
5,2 km, 12 km und 0,8 km
morgen
6.2137119223733395
```

**M3-translit-collation-segmentation**

```
["Kazanʹ", "Moskva", "Novosibirsk", "Sankt-Peterburg"]
10 word boundaries
```

**M4-money-messages-hebrew**

```
3 פריטים: ‏249.90 ‏₪
3 בכסלו 5786
```

**M5-nearly-everything**

```
Sonntag, 23. November 2025
Japanisch Portugiesisch (Brasilien)
["Ofen", "Öl", "Zahl"] true
9,99 € 15.000
3 kg in 2 Wochen
A, B und C
5 Tage
é 4 STRASSE
1 Athḗna
xn--bcher-kva.de paypal
123 UTF-8
€
A
```

