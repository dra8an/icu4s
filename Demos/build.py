"""The demos of icu4s (decision 180): small apps, one for each scenario, and the report of what each costs.

    python3 -I -B Demos/build.py [--shared] [--only NAME ...]

Each demo is a package of its own under Demos/<name>: the app (Sources/<App>/main.swift), its data target
(Sources/<App>Data: the data tool writes it; only a placeholder is in git), and a wrapper target that re-exports the
demo's modules (Sources/<App>Kit), whose product is a dynamic library. Demos/<name>/Shared is a second package with the
same app linked against that library (the same data, in the app). The script writes the packages, runs the data tool
(`icu4s-data update`), builds the app in release and strips it, and with --shared also the library and the shared app;
it runs each app and checks that both print the same. The results go to Demos/results.json; the report to
Verification/demos-report.md. macOS arm64, release, stripped (`strip`; the library with `strip -x`); the Swift runtime
is a system library and not counted. "Content" is the sum of the sections (no padding of segments to 16 KB pages).
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEMOS = os.path.join(ROOT, "Demos")
TOOL = os.path.join(ROOT, ".build", "debug", "icu4s-data")

# Each demo: name, title, the products (icu4s modules) it links, the code, the configuration (icu-data.json), the APIs
# it shows (for the report), and whether it gets the shared-library build.
D = []


def demo(name, title, products, code, apis, config=None, shared=True, group="scenario"):
    # The calendars as values (Gregorian(), Hebrew()) are the product Dates.
    if re.search(r"\b(Gregorian|Hebrew)\(\)", code) and "import Dates" not in code:
        code = re.sub(r"^(import Core\n)?", lambda m: (m.group(1) or "") + "import Dates\n", code.strip(), count=1)
        products = list(products) + ["Dates"]
    D.append(dict(name=name, title=title, products=products, code=code.strip() + "\n", apis=apis,
                  config=config or {"locales": ["de"]}, shared=shared, group=group))


demo("01-date-time", "A date and a time in a locale and a time zone", ["DateTimeFormats"], """
import Core
import DateTimeFormats

// 2025-11-23 13:33:20 UTC
let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDayWeekday(.long).withTime(), locale: .de).format(now))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.short).withTime(), locale: .en).format(now))
print(DateTimeFormatter(TimeFieldSet.time().withZone(.genericLong), locale: .de).format(now))
""", ["ZonedDateTime(secondsSince1970:zone:calendar:)", "DateTimeFormatter(_:locale:)", "DateFieldSet.yearMonthDayWeekday/.yearMonthDay .withTime()", "TimeFieldSet.time().withZone(.genericLong)"],
     config={"locales": ["de", "en"], "keys": {"zone": ["Europe/Berlin"]}})

demo("02-prices", "Prices: currencies, compact numbers, percent", ["Numbers", "Currencies", "CompactNumbers"], """
import Numbers
import Currencies
import CompactNumbers

let price = DecimalNumber("1234.5")!.paddedEnd(-2)
print(CurrencyFormatter(currency: .eur, locale: .de).format(price))
print(CurrencyFormatter(currency: .usd, width: .long, locale: .en).format(price))
print(CompactDecimalFormatter(locale: .en).format(DecimalNumber("1234567")!))
print(CompactDecimalFormatter(locale: .de, long: true).format(DecimalNumber("2500000")!))
print(PercentFormatter(locale: .de).format(DecimalNumber("12.5")!))
""", ["DecimalNumber", "CurrencyFormatter(currency:width:locale:)", "CompactDecimalFormatter(locale:long:)", "PercentFormatter(locale:)"],
     config={"locales": ["de", "en"]})

demo("03-relative", "Relative dates and times", ["RelativeDates"], """
import Numbers
import RelativeDates

print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .en).format(DecimalNumber(-1)))
print(RelativeTimeFormatter(unit: .day, locale: .de).format(DecimalNumber(3)))
print(RelativeTimeFormatter(unit: .hour, width: .short, locale: .de).format(DecimalNumber(-2)))
""", ["RelativeTimeFormatter(unit:width:numeric:locale:)"], config={"locales": ["de", "en"]})

demo("04-units", "Units: conversion and mixed units", ["Units"], """
import Core
import Numbers
import Units

let kmh = UnitConversion.tables.convert(100, from: "mile-per-hour", to: "kilometer-per-hour")!
print(UnitsFormatter(unit: "kilometer-per-hour", locale: .de).format(DecimalNumber(kmh, precision: .roundTrip)!.rounded(at: -1)))
print(UnitsFormatter(unit: "liter", width: .long, locale: .de).format(DecimalNumber(2)))
print(UnitFormat.tables.format(measures: [(5, "foot"), (10, "inch")], inLocaleIdentifier: "en") ?? "?")
""", ["UnitConversion.tables.convert(_:from:to:)", "UnitsFormatter(unit:width:locale:)", "UnitFormat.tables.format(measures:)"],
     config={"locales": ["de", "en"], "keys": {"unit": ["kilometer-per-hour", "mile-per-hour", "liter", "foot", "inch"]}})

demo("05-messages", "Messages with plurals and lists", ["MessageFormats", "Lists"], """
import MessageFormats
import Lists

let files = try! MessageFormat("{count, plural, one {# Datei} other {# Dateien}} in {folder}", locale: .de)
print(try! files.format(named: ["count": .int(1), "folder": .string("Bilder")]))
print(try! files.format(named: ["count": .int(12), "folder": .string("Dokumente")]))
print(ListPatternFormatter(locale: .de).format(["Anna", "Ben", "Clara"]))
print(ListPatternFormatter(.or, locale: .en).format(["tea", "coffee", "water"]))
""", ["MessageFormat(_:locale:) with plural", "MessageFormat.format(named:)", "ListPatternFormatter(_:width:locale:)"],
     config={"locales": ["de", "en"]})

demo("06-contacts", "A contact list: collation and the alphabetic index", ["Collation", "AlphabeticIndexes"], """
import Collation
import AlphabeticIndexes

let names = ["Zoe", "Ärger", "Bach", "Öztürk", "Abel", "Müller", "Mueller", "Ćosić"]
let collator = Collator(locale: .de)
print(names.sorted(by: collator.areInIncreasingOrder).joined(separator: ", "))
for section in AlphabeticIndex(locale: .de).sections(of: names, name: { $0 }) where !section.items.isEmpty {
    print(section.label, section.items.sorted(by: collator.areInIncreasingOrder))
}
""", ["Collator(locale:)", "Collator.areInIncreasingOrder", "AlphabeticIndex(locale:)", "AlphabeticIndex.sections(of:name:)"])

demo("07-search", "Search as you type: collation search and normalization", ["Collation", "CollationSearch", "Normalization"], """
import Collation
import CollationSearch
import Normalization

let text = ComposingNormalizer.nfc().normalize("Herr Mu\\u{308}ller und Frau Müller-Lüdenscheidt")
let collator = Collator(locale: .de, options: Collator.Options(strength: .primary))
for query in ["muller", "MÜLLER", "ludensch"] {
    print(query, collator.ranges(of: query, in: text).map { String(text[$0]) })
}
""", ["ComposingNormalizer.nfc().normalize", "Collator(locale:options:) primary strength", "Collator.ranges(of:in:)"])

demo("08-bidi", "Bidi: right-to-left text in display order", ["Bidi"], """
import Bidi

let text = "Order שלום 123 done"
let bidi = BidiResolver().resolve(text, direction: .leftToRight)
let line = text.startIndex..<text.endIndex
print(bidi.reordered(line))
print(bidi.runs(line).map { "\\($0.isRightToLeft ? "RTL" : "LTR"): \\(text[$0.range])" })
""", ["BidiResolver().resolve(_:direction:)", "BidiText.reordered(_:)", "BidiText.runs(_:)"], config={"locales": []})

demo("09-ascii", "Transliteration to ASCII", ["Transliteration"], """
import Transliteration

let toASCII = try! Transliterator([.anyLatin, .latinASCII])
for text in ["Ελληνικά", "Москва", "日本語", "Ærøskøbing"] { print(text, "→", toASCII.transliterate(text)) }
""", ["Transliterator([TransliteratorIdentifier])", ".anyLatin, .latinASCII", "Transliterator.transliterate"], config={"locales": []})

demo("10-domains", "IDNA and spoof checks", ["IDNA", "Spoof"], """
import IDNA
import Spoof

let idna = DomainNameConverter()
print(idna.toASCII("bücher.example").text, idna.toUnicode("xn--mnchen-3ya.de").text)
let spoof = SpoofChecker()
print(!spoof.areConfusable("paypal", "\\u{440}\\u{430}\\u{443}\\u{440}\\u{430}l").isEmpty, spoof.skeleton("ℌello"))
print(spoof.check("Ελληνικάlatin").checks.isEmpty ? "passes" : "fails the checks")
""", ["DomainNameConverter().toASCII/toUnicode", "SpoofChecker().areConfusable", "SpoofChecker.skeleton", "SpoofChecker.check"],
     config={"locales": []})

demo("11-words", "Segmentation and case mapping", ["Segmentation", "CaseMapping"], """
import Segmentation
import CaseMapping

let text = "the quick ĳsselmeer fox. it jumps!"
let words = WordSegmenter(locale: .nl)
print(words.segments(text).filter { $0.type != .none }.map { String(text[$0.range]) })
print(CaseMapper().uppercase("Straße und Fluss", locale: "de"))
print(TitlecaseMapper().titlecase(text, boundaries: words.segment(text), locale: "nl"))
print(LineSegmenter(locale: .en).segment(text).count, "line break opportunities")
""", ["WordSegmenter(locale:).segments", "LineSegmenter(locale:)", "CaseMapper().uppercase(_:locale:)", "TitlecaseMapper().titlecase(_:boundaries:locale:)"],
     config={"locales": ["nl", "en", "de"]})

demo("12-languages", "A language picker: display names", ["DisplayNames", "LocaleNames"], """
import Core
import DisplayNames
import LocaleNames

let languages = CodeNames(languages: DisplayNameOptions(), locale: .de)
for code in ["en", "fr", "ja", "sw"] { print(code, languages.name(for: code) ?? "?") }
let locales = LocaleNamesFormatter(locale: .de)
for identifier in ["zh-Hant-TW", "en-GB", "pt-BR"] { print(identifier, locales.localeDisplayName(identifier) ?? "?") }
""", ["CodeNames(languages: DisplayNameOptions(), locale:)", "CodeNames.name(for:)", "LocaleNamesFormatter(locale:)", "LocaleNamesFormatter.localeDisplayName"])

demo("13-old-file", "An old file: charset detection and converters", ["CharsetDetection", "TableConverters"], """
import Core
import CharsetDetection
import TableConverters

let bytes: [UInt8] = Array("Grüße aus Köln, schöne Äpfel und Bären. Ça va? Où est la gare?".unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
let match = CharsetDetector().detect(bytes)!
print(match.name, match.language?.code ?? "", match.confidence)
let converter = Converter(named: match.name)!
print(try! converter.decode(bytes))
""", ["CharsetDetector().detect", "CharsetMatch.charset/.language", "Converter(named:)", "Converter.decode"],
     # The name is known only at run time: the converters listed are the 8-bit charsets of Europe that the detector
     # reports (else every table ships, about 5 MB; question 52).
     config={"locales": [], "keys": {"converter": ["ISO-8859-1", "ISO-8859-2", "ISO-8859-5", "ISO-8859-7", "ISO-8859-9",
                                                   "windows-1250", "windows-1251", "windows-1252", "windows-1253",
                                                   "windows-1254", "KOI8-R"]}})

demo("14-properties", "Unicode properties and sets", ["UnicodeProperties", "UnicodeSets"], """
import UnicodeProperties
import UnicodeSets

let greekCapitals = try! UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]")
print(greekCapitals.count, greekCapitals.contains("Ω"))
print(EnumeratedProperty.script.value("α") == .greek, BinaryProperty.alphabetic.contains("7"))
print(try! UnicodeSet(pattern: "[[:L:]-[:Latin:]&[\\\\u0000-\\\\u00FF]]").pattern)
""", ["UnicodeSet(pattern:)", "UnicodeSet.count/contains/pattern", "EnumeratedProperty.script.value", "BinaryProperty.alphabetic.contains"],
     config={"locales": []})

# Mixed demos: modules that are not related, to see how the size adds up.
M1 = """
import Core
import DateTimeFormats
import DisplayNames
import Collation
import Numbers
import Currencies

let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long).withTime(), locale: .de).format(now))
let countries = LocalizedNames(locale: "de")
let names = ["FR", "AT", "JP", "DE", "CH"].map { countries[$0] ?? $0 }
print(names.sorted(by: Collator(locale: .de).areInIncreasingOrder))
print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: "fr") ?? "?")
print(DecimalFormatter(locale: .de).format(DecimalNumber("1234567.891")!), CurrencyFormatter(currency: .chf, locale: .de).format(DecimalNumber("19.90")!))
"""
demo("M1-date-names-collation-numbers", "M1: a date, display names, collation, numbers",
     ["DateTimeFormats", "DisplayNames", "Collation", "Numbers", "Currencies"], M1,
     ["DateTimeFormatter", "RegionNames.regions.names", "CodeNames(languages: DisplayNameOptions(), locale:)", "Collator.areInIncreasingOrder", "DecimalFormatter", "CurrencyFormatter"],
     config={"locales": ["de"], "keys": {"zone": ["Europe/Berlin"]}}, group="mixed")

demo("M2-units-relative-lists", "M2: units, relative dates, lists", ["Units", "RelativeDates", "Lists"], """
import Core
import Numbers
import Units
import RelativeDates
import Lists

let distances = [DecimalNumber("5.2")!, DecimalNumber("12")!, DecimalNumber("0.8")!].map { UnitsFormatter(unit: "kilometer", locale: .de).format($0) }
print(ListPatternFormatter(locale: .de).format(distances))
print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .de).format(DecimalNumber(1)))
print(UnitConversion.tables.convert(10, from: "kilometer", to: "mile")!)
""", ["UnitsFormatter", "UnitConversion.tables.convert", "RelativeTimeFormatter", "ListPatternFormatter"], group="mixed")

demo("M3-translit-collation-segmentation", "M3: transliteration, collation, segmentation", ["Transliteration", "Collation", "Segmentation"], """
import Transliteration
import Collation
import Segmentation

let cities = ["Москва", "Санкт-Петербург", "Новосибирск", "Казань"]
let latin = try! Transliterator(.cyrillicLatin)
let sorted = cities.sorted(by: Collator(locale: .ru).areInIncreasingOrder)
print(sorted.map { latin.transliterate($0) })
let text = sorted.joined(separator: " ")
print(WordSegmenter(locale: .ru).segment(text).count, "word boundaries")
""", ["Transliterator(.cyrillicLatin)", "Collator(locale: .ru)", "WordSegmenter(locale:)"], config={"locales": ["ru"]}, group="mixed")

demo("M4-money-messages-hebrew", "M4: numbers, currencies, messages, a non-Gregorian calendar",
     ["Numbers", "Currencies", "MessageFormats", "DateTimeFormats", "Calendars"], """
import Core
import Numbers
import Currencies
import MessageFormats
import DateTimeFormats
import Calendars

let total = CurrencyFormatter(currency: .ils, locale: .he).format(DecimalNumber("249.90")!)
let message = try! MessageFormat("{items, plural, one {פריט אחד} other {# פריטים}}: {total}", locale: .he)
print(try! message.format(named: ["items": .int(3), "total": .string(total)]))
let day = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Asia/Jerusalem", calendar: Hebrew())
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), calendar: .hebrew, locale: .he).format(day))
""", ["CurrencyFormatter", "MessageFormat plural", "ZonedDateTime with Hebrew()", "DateTimeFormatter(_:calendar: .hebrew, locale:)"],
     config={"locales": ["he"], "keys": {"zone": ["Asia/Jerusalem"]}}, group="mixed")

demo("M5-nearly-everything", "M5: nearly every module", ["DateTimeFormats", "DisplayNames", "LocaleNames", "Collation", "CollationSearch",
     "Numbers", "Currencies", "CompactNumbers", "Units", "RelativeDates", "Lists", "MessageFormats", "Normalization", "Segmentation",
     "CaseMapping", "Bidi", "Transliteration", "IDNA", "Spoof", "UnicodeSets", "CharsetDetection", "TableConverters", "AlphabeticIndexes"], """
import Core
import DateTimeFormats
import DisplayNames
import LocaleNames
import Collation
import CollationSearch
import Numbers
import Currencies
import CompactNumbers
import Units
import RelativeDates
import Lists
import MessageFormats
import Normalization
import Segmentation
import CaseMapping
import Bidi
import Transliteration
import IDNA
import Spoof
import UnicodeSets
import CharsetDetection
import TableConverters
import AlphabeticIndexes

let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDayWeekday(.long), locale: .de).format(now))
print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: "ja") ?? "", LocaleNamesFormatter(locale: .de).localeDisplayName("pt-BR") ?? "")
let collator = Collator(locale: .de)
print(["Öl", "Ofen", "Zahl"].sorted(by: collator.areInIncreasingOrder), Collator(locale: .de, options: Collator.Options(strength: .primary)).contains("ol", in: "Speiseöl"))
print(CurrencyFormatter(currency: .eur, locale: .de).format(DecimalNumber("9.99")!), CompactDecimalFormatter(locale: .de).format(DecimalNumber(15000)))
print(UnitsFormatter(unit: "kilogram", locale: .de).format(DecimalNumber(3)), RelativeTimeFormatter(unit: .week, locale: .de).format(DecimalNumber(2)))
print(ListPatternFormatter(locale: .de).format(["A", "B", "C"]))
print(try! MessageFormat("{n, plural, one {# Tag} other {# Tage}}", locale: .de).format(named: ["n": .int(5)]))
print(ComposingNormalizer.nfc().normalize("e\\u{301}"), WordSegmenter(locale: .de).segment("Guten Tag").count, CaseMapper().uppercase("straße", locale: "de"))
print(BidiResolver().resolve("abc שלום").paragraphs.count, try! Transliterator(.greekLatin).transliterate("Αθήνα"))
print(DomainNameConverter().toASCII("bücher.de").text, SpoofChecker().skeleton("paypal"))
print(try! UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]").count, CharsetDetector().detect(Array("Grüße".utf8))?.name ?? "")
print(try! Converter(named: "windows-1252")!.decode([0x80]))
print(AlphabeticIndex(locale: .de).label(of: "Ärger"))
""", ["one call of each module"], config={"locales": ["de"], "keys": {"zone": ["Europe/Berlin"]}}, group="mixed")

# The growth ladder: each step adds a module to the one before (static only).
LADDER = [("L1-numbers", ["Numbers"], ["import Numbers"], ["print(DecimalFormatter(locale: .de).format(DecimalNumber(\"1234.5\")!))"]),
          ("L2-dates", ["DateTimeFormats"], ["import Core", "import DateTimeFormats"],
           ["print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), locale: .de).format(ZonedDateTime(secondsSince1970: 1_763_904_800, zone: \"Europe/Berlin\", calendar: Gregorian())))"]),
          ("L3-display-names", ["DisplayNames"], ["import DisplayNames"], ["print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: \"fr\") ?? \"?\")"]),
          ("L4-collation", ["Collation"], ["import Collation"], ["print([\"Öl\", \"Ofen\"].sorted(by: Collator(locale: .de).areInIncreasingOrder))"]),
          ("L5-transliteration", ["Transliteration"], ["import Transliteration"], ["print(try! Transliterator(.greekLatin).transliterate(\"Αθήνα\"))"]),
          ("L6-bidi-segmentation", ["Bidi", "Segmentation"], ["import Bidi", "import Segmentation"],
           ["print(BidiResolver().resolve(\"abc שלום\").paragraphs.count, WordSegmenter(locale: .de).segment(\"Guten Tag\").count)"])]
products, imports, lines = [], [], []
for name, p, i, l in LADDER:
    products += p
    imports += [x for x in i if x not in imports]
    lines += l
    demo(name, "Growth ladder: " + " + ".join(n.split("-", 1)[1] for n, *_ in LADDER[:LADDER.index((name, p, i, l)) + 1]), list(products),
         "\n".join(imports) + "\n\n" + "\n".join(lines), ["+ " + name.split("-", 1)[1]], config={"locales": ["de"], "keys": {"zone": ["Europe/Berlin"]}},
         shared=False, group="ladder")

# M1 with more locales (static only).
TWENTY = ["de", "en", "fr", "es", "it", "pt", "nl", "sv", "da", "nb", "fi", "pl", "cs", "ru", "uk", "tr", "ja", "zh", "ko", "ar"]
for count, locales in [(1, ["de"]), (5, TWENTY[:5]), (20, TWENTY), ("all", ["*"])]:
    demo("S%s-M1-%s-locales" % (count if count != "all" else "A", count), "M1 with %s locale%s" % (count, "" if count == 1 else "s"),
         ["DateTimeFormats", "DisplayNames", "Collation", "Numbers", "Currencies"] + (["RuleNumbers"] if count == "all" else []), M1, ["M1's"], config={"locales": locales, "keys": {"zone": ["Europe/Berlin"]}}, shared=False,
         group="locales")


def camel(name):
    return "Demo" + "".join(p[:1].upper() + p[1:] for p in re.split(r"[^A-Za-z0-9]", name) if p)


def run(command, cwd, log):
    with open(log, "a") as f:
        f.write("$ " + " ".join(command) + "\n")
        result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        f.write(result.stdout)
    return result


def content(path):
    out = subprocess.run(["size", "-m", path], capture_output=True, text=True, check=True).stdout
    return sum(int(m) for m in re.findall(r"^\s*Section \S+: (\d+)", out, re.M))


def write(d):
    folder = os.path.join(DEMOS, d["name"])
    app = camel(d["name"])
    deps = ", ".join('.product(name: "%s", package: "icu4s")' % p for p in ["Core"] + [p for p in d["products"] if p != "Core"])
    os.makedirs(os.path.join(folder, "Sources", app), exist_ok=True)
    os.makedirs(os.path.join(folder, "Sources", app + "Data"), exist_ok=True)
    os.makedirs(os.path.join(folder, "Sources", app + "Kit"), exist_ok=True)
    with open(os.path.join(folder, "Package.swift"), "w") as f:
        f.write('''// swift-tools-version: 6.0
// %s (Demos/build.py writes this file; decision 180).
import PackageDescription

let icu4s: [Target.Dependency] = [%s]

let package = Package(
    name: "%s",
    platforms: [.macOS("27.0")],
    products: [
        // The demo's modules as a shared library built only for this app (Demos/%s/Shared links it).
        .library(name: "%sKit", type: .dynamic, targets: ["%sKit"]),
        .library(name: "%sData", type: .static, targets: ["%sData"]),
    ],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(name: "%s", dependencies: icu4s + ["%sData"]),
        .target(name: "%sData"),
        // The library leaves the symbols of the data to the app that loads it.
        .target(name: "%sKit", dependencies: icu4s, linkerSettings: [.unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"])]),
    ]
)
''' % (d["title"], deps, d["name"], d["name"], app, app, app, app, app, app, app, app))
    with open(os.path.join(folder, "Sources", app, "main.swift"), "w") as f:
        f.write("// %s (Demos/build.py; decision 180).\n" % d["title"] + d["code"])
    os.makedirs(os.path.join(folder, "Sources", app + "Data", "include"), exist_ok=True)
    with open(os.path.join(folder, "Sources", app + "Data", "include", app + "Data.h"), "w") as f:
        f.write("// The data of the app has no declarations of its own: the library's CData.h declares its symbols.\n")
    placeholder = os.path.join(folder, "Sources", app + "Data", "placeholder.c")
    if not os.path.exists(placeholder):
        with open(placeholder, "w") as f:
            f.write("// The data tool writes the data of the app here: python3 -I -B Demos/build.py.\n")
    modules = sorted(set(re.findall(r"^import (\w+)$", d["code"], re.M)))
    with open(os.path.join(folder, "Sources", app + "Kit", "Exports.swift"), "w") as f:
        f.write("// The demo's modules, re-exported: the shared library of Demos/%s/Shared.\n" % d["name"])
        f.write("".join("@_exported import %s\n" % m for m in modules))
    with open(os.path.join(folder, "icu-data.json"), "w") as f:
        json.dump(d["config"], f)
        f.write("\n")
    # The same app against the shared library.
    shared = os.path.join(folder, "Shared")
    os.makedirs(os.path.join(shared, "Sources", app + "Shared"), exist_ok=True)
    with open(os.path.join(shared, "Package.swift"), "w") as f:
        f.write('''// swift-tools-version: 6.0
// %s, linked against the shared library of its modules (Demos/build.py; decision 180).
import PackageDescription

let package = Package(
    name: "%sShared",
    platforms: [.macOS("27.0")],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(name: "%sShared",
                          dependencies: [.product(name: "%sKit", package: "%s"), .product(name: "%sData", package: "%s")],
                          // The app keeps the symbols of the data for the library (-undefined dynamic_lookup there).
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-export_dynamic"])]),
    ]
)
''' % (d["title"], app, app, app, d["name"], app, d["name"]))
    code = re.sub(r"^import \w+\n", "", d["code"], flags=re.M)
    with open(os.path.join(shared, "Sources", app + "Shared", "main.swift"), "w") as f:
        f.write("// %s: the app of ../Sources/%s, against the shared library (Demos/build.py).\nimport %sKit\n" % (d["title"], app, app) + code)
    return folder, app


def build(d, shared):
    folder, app = write(d)
    log = os.path.join(folder, "build.log")
    if os.path.exists(log):
        os.remove(log)
    result = {"name": d["name"], "title": d["title"], "group": d["group"], "products": d["products"], "apis": d["apis"], "config": d["config"]}
    for path in glob.glob(os.path.join(folder, "Sources", app + "Data", "*.c")):
        if not path.endswith("placeholder.c"):
            os.remove(path)
    update = run([TOOL, "update", "--package", folder, "--data-target", app + "Data"], folder, log)
    if update.returncode != 0:
        result["error"] = "data tool: " + update.stdout[-600:]
        return result
    result["data"] = [line for line in update.stdout.split("\n") if line.startswith("data: ")]
    kinds = {}
    for path in glob.glob(os.path.join(folder, "Sources", app + "Data", "*.c")):
        for symbol, size in re.findall(r"const uint8_t (\w+)\[(\d+)\]", open(path).read()):
            kinds[symbol] = int(size)
    result["data_bytes"] = sum(kinds.values())
    result["kinds"] = sorted(k for k in kinds)
    built = run(["swift", "build", "-c", "release", "--product", app], folder, log)
    if built.returncode != 0:
        result["error"] = "build: " + "\n".join(l for l in built.stdout.split("\n") if "error:" in l)[:1500]
        return result
    binary = run(["swift", "build", "-c", "release", "--show-bin-path"], folder, log).stdout.strip().split("\n")[-1]
    stripped = os.path.join(folder, ".build", app + ".stripped")
    subprocess.run(["strip", "-o", stripped, os.path.join(binary, app)], check=True)
    result["static"] = {"file": os.path.getsize(stripped), "content": content(stripped)}
    result["output"] = subprocess.run([os.path.join(binary, app)], capture_output=True, text=True).stdout
    if shared and d["shared"]:
        lib = run(["swift", "build", "-c", "release", "--product", app + "Kit"], folder, log)
        if lib.returncode != 0:
            result["shared_error"] = "library: " + "\n".join(l for l in lib.stdout.split("\n") if "error" in l)[:1500]
            return result
        dylib = os.path.join(binary, "lib%sKit.dylib" % app)
        stripped_lib = os.path.join(folder, ".build", "lib%sKit.stripped.dylib" % app)
        subprocess.run(["strip", "-x", "-o", stripped_lib, dylib], check=True)
        shared_folder = os.path.join(folder, "Shared")
        sb = run(["swift", "build", "-c", "release"], shared_folder, log)
        if sb.returncode != 0:
            result["shared_error"] = "shared app: " + "\n".join(l for l in sb.stdout.split("\n") if "error" in l)[:1500]
            return result
        shared_bin = run(["swift", "build", "-c", "release", "--show-bin-path"], shared_folder, log).stdout.strip().split("\n")[-1]
        shared_app = os.path.join(shared_bin, app + "Shared")
        stripped_app = os.path.join(shared_folder, ".build", app + "Shared.stripped")
        subprocess.run(["strip", "-o", stripped_app, shared_app], check=True)
        out = subprocess.run([shared_app], capture_output=True, text=True)
        result["shared"] = {"library_file": os.path.getsize(stripped_lib), "library_content": content(stripped_lib),
                            "app_file": os.path.getsize(stripped_app), "app_content": content(stripped_app),
                            "same_output": out.stdout == result["output"]}
    return result


def main():
    args = sys.argv[1:]
    shared = "--shared" in args
    only = [a for a in args if not a.startswith("--")]
    path = os.path.join(DEMOS, "results.json")
    results = json.load(open(path)) if os.path.exists(path) else {}
    for d in D:
        if only and d["name"] not in only:
            continue
        print(d["name"], flush=True)
        results[d["name"]] = build(d, shared)
        r = results[d["name"]]
        print("   ", r.get("error") or r.get("shared_error") or "static %s" % r.get("static"), r.get("shared", ""), flush=True)
        with open(path, "w") as f:
            json.dump(results, f, indent=1, ensure_ascii=False)


if __name__ == "__main__":
    main()
