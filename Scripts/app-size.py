"""The size of small apps that use properties: what a pattern or a transliterator costs, and which data kinds it ships.

    python3 -I -B Scripts/app-size.py [--label NAME] [--no-exported-symbols] [--map] [case ...]

Each case is a small app under work/appsize/<case>, made as Scripts/bench-numbers.py makes its apps (the locale "de"),
with the configuration of the case (icu-data.json). The data tool writes its data, the app is built clean in release
and stripped. For each case: the app stripped, that less the reference app (which only names a region), the content
(the sum of the sizes of the binary's sections) and that less the reference's, the bytes of data the data tool wrote,
and the kinds of properties among them.

The size of the file moves in steps of 16 KB (on arm64 each segment takes whole pages of 16 KB), so a change of a few
bytes can show as +16 KB in it, when it crosses the edge of a page; the content does not jump (traced on 2026-11-23:
the Greek-Latin app's "+17 KB" was 2,472 bytes of content and one page). Compare the content before and after.

--no-exported-symbols links the apps with -Wl,-no_exported_symbols: a diagnostic only (overnight D13), of how much code
is kept only because Swift exports it (public and @usableFromInline symbols are exported from an executable, so the
linker does not strip them). --map also writes the linker's map of each app and the bytes of each module in it
(Verification/benchmarks/app-size-<label>-modules.txt).

It writes Verification/benchmarks/app-size-<label>.txt (with no --label: the commit of the checkout, "+" after it when
the checkout has changes), so that 2 runs (before and after a change) can be compared line by line.
"""
import glob
import importlib.util
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("bench", os.path.join(ROOT, "Scripts", "bench-numbers.py"))
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
WORK = os.path.join(ROOT, "work", "appsize")

# Each case: the products, the code, the transliterators of the configuration (or the whole icu-data.json, a dict).
CASES = {
    "reference": ([], "", []),
    "pattern-literal": (["UnicodeSets"], '''import UnicodeSets
print(try! UnicodeSet(pattern: "[[:L:]&[:Greek:]]").count)
''', []),
    # Overnight T13: a pattern made at run time needs the product UnicodePropertySource for its property queries.
    "pattern-runtime": (["UnicodeSets", "UnicodePropertySource"], '''import UnicodeSets
let pattern = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "[:Lu:]"
print(try! UnicodeSet(pattern: pattern).count)
''', []),
    "property": (["UnicodeProperties"], '''import UnicodeProperties
print(BinaryProperty.whiteSpace.contains(" "), EnumeratedProperty.generalCategory.value("A") == .uppercaseLetter)
''', []),
    "bidi": (["Bidi"], '''import Bidi
let string = "abc \\u{05D0}\\u{05D1} (1)"
let text = BidiResolver().resolve(string, direction: .auto)
print(text.reordered(string.startIndex..<string.endIndex))
''', []),
    "property-names": (["UnicodeProperties", "UnicodePropertyNames"], '''import UnicodeProperties
import UnicodePropertyNames
print(NumericValues().value(0xBD) ?? 0, PropertyNames().property(named: "gc") == .generalCategory, ScriptExtensions().scripts(0x64B)?.count ?? 0)
''', []),
    "idna": (["IDNA"], '''import IDNA
print(DomainNameConverter().toASCII("Bücher.example").text)
''', []),
    "spoof": (["Spoof"], '''import Spoof
print(SpoofChecker().areConfusable("paypal", "p\\u{430}ypal"))
''', []),
    "spoof-bidi": (["SpoofBidi"], '''import Spoof
import SpoofBidi
print(SpoofChecker().areBidiConfusable("J-2", "J\\u{200F}2\\u{2013}\\u{200F}", direction: .leftToRight))
''', []),
    "alphaindex": (["AlphabeticIndexes"], '''import AlphabeticIndexes
print(AlphabeticIndex(locale: "de").label(of: "Ärger"))
''', []),
    "alphaindex-english": (["AlphabeticIndexes"], '''import AlphabeticIndexes
print(AlphabeticIndex(addingEnglishLabelsTo: "de").label(of: "Ärger"))
''', []),
    "alphaindex-sections": (["AlphabeticIndexes"], '''import AlphabeticIndexes
let index = AlphabeticIndex(locale: "de")
for section in index.sections(of: ["Ärger", "Zoe", "Bach"], name: { $0 }) where !section.items.isEmpty { print(section.label, section.items) }
''', []),
    "casemap": (["CaseMapping"], '''import CaseMapping
let mapper = CaseMapper()
print(mapper.lowercase(CommandLine.arguments.last!, locale: "tr"), mapper.uppercase("straße"))
''', []),
    "relative": (["RelativeDates"], '''import RelativeDates
print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: CommandLine.arguments.last!).format(-1))
''', []),
    # Overnight T11: the 3 apps of the split of the converters (UTF-8 only; windows-1252 by name; ISO-2022-JP by name).
    "converter-utf8": (["Converters", "UnicodeConverters"], '''import Converters
import UnicodeConverters
print(try! Converter.utf8.decode(Array(CommandLine.arguments.last!.utf8)))
''', []),
    "converter-1252": (["TableConverters"], '''import TableConverters
import Core
let converter = Converter(named: "windows-1252")!
print(try! converter.decode(Array(CommandLine.arguments.last!.utf8)))
''', []),
    "converter-iso2022jp": (["TableConverters", "StatefulConverters"], '''import TableConverters
import StatefulConverters
import Core
let converter = Converter(named: "ISO-2022-JP")!
print(try! converter.encode(CommandLine.arguments.last!))
''', []),
    "words-loop": (["Segmentation", "SegmentationDictionaries", "SegmentationDictionariesCJ"], '''import Segmentation
let segmenter = CommandLine.arguments[1] == "th" ? WordSegmenter(locale: .th) : WordSegmenter(locale: .ja)
let text = CommandLine.arguments[2]
var total = 0
for _ in 0..<Int(CommandLine.arguments[3])! { total &+= segmenter.segment(text).count }
print(total)
''', []),
    "idna-loop": (["IDNA"], '''import IDNA
let idna = DomainNameConverter()
let names = CommandLine.arguments[2].split(separator: " ").map { String($0) + ".example" }
let ascii = names.map { idna.toASCII($0).text }
var total = 0
for _ in 0..<Int(CommandLine.arguments[3])! {
    if CommandLine.arguments[1] == "a" { for n in names { total &+= idna.toASCII(n).text.utf8.count } }
    else { for n in ascii { total &+= idna.toUnicode(n).text.utf8.count } }
}
print(total)
''', []),
    "case-loop": (["CaseMapping"], '''import CaseMapping
let mapper = CaseMapper()
let lines = CommandLine.arguments[2].split(separator: "|").map(String.init)
var total = 0
for _ in 0..<Int(CommandLine.arguments[3])! {
    for l in lines { total &+= (CommandLine.arguments[1] == "l" ? mapper.lowercase(l, locale: "ru") : mapper.uppercase(l, locale: "el")).utf8.count }
}
print(total)
''', []),
    # Overnight T12 (2026-12-02): a date app that shows no zone (its pattern has none; no TimeZoneRules), and one that
    # shows the short name of a zone: what the zone code costs an app without zones.
    # Overnight T22: the date formatters without and with their parsers (DatePatternParsing, DateTimeParsing).
    "datepattern-format": (["DatePatterns"], '''import DatePatterns
print(DatePatternFormatter(date: .medium, time: .medium, calendar: .gregorian, locale: "de").format(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000))
''', []),
    "datepattern-parse": (["DatePatterns", "DatePatternParsing"], '''import DatePatterns
import DatePatternParsing
print(DatePatternParser(date: .medium, time: .medium, calendar: .gregorian, locale: "de").parse(CommandLine.arguments.last!) as Any)
''', []),
    "datetime-format": (["Dates", "DateTimeFormats"], '''import Dates
import DateTimeFormats
let date = try! PlainDate(year: .extended(Int32(CommandLine.arguments.count) + 2023), month: .new(1), day: 5, calendar: Gregorian())
print(DateTimeFormatter(.yearMonthDay(.long), locale: "de").format(date))
''', []),
    "datetime-parse": (["Dates", "DateTimeFormats", "DateTimeParsing"], '''import Dates
import DateTimeFormats
import DateTimeParsing
print(DateTimeParser(.yearMonthDay(.long), locale: "de").parse(CommandLine.arguments.last!, calendar: Gregorian()) as Any)
''', []),
    # Overnight T21: the number formatters without and with their parsers (NumberParsing, CurrencyParsing).
    "decimal-format": (["Numbers"], '''import Numbers
print(DecimalFormatter(locale: "de").format(DecimalNumber(CommandLine.arguments.last!) ?? DecimalNumber(1234)))
''', []),
    "decimal-parse": (["Numbers", "NumberParsing"], '''import Numbers
import NumberParsing
print(DecimalParser(locale: "de").parse(CommandLine.arguments.last!) as Any)
''', []),
    "percent-parse": (["Numbers", "NumberParsing"], '''import Numbers
import NumberParsing
print(PercentParser(locale: "de").parse(CommandLine.arguments.last!) as Any)
''', []),
    "currency-format": (["Numbers", "Currencies"], '''import Numbers
import Currencies
print(CurrencyFormatter(currency: "EUR", locale: "de").format(DecimalNumber(CommandLine.arguments.last!) ?? DecimalNumber(1234)))
''', []),
    "currency-parse": (["Numbers", "Currencies", "NumberParsing", "CurrencyParsing"], '''import Numbers
import Currencies
import CurrencyParsing
print(CurrencyParser(currency: "EUR", locale: "de").parse(CommandLine.arguments.last!) as Any)
''', []),
    # Overnight T23: spelled-out numbers (SpelledOutNumbers), on the engine of RuleNumbers.
    "spellout": (["SpelledOutNumbers"], '''import SpelledOutNumbers
print(SpelledOutNumberFormatter(.cardinal, locale: "de")!.format(Int(CommandLine.arguments.last!) ?? 1234))
''', []),
    "spellout-ordinal": (["SpelledOutNumbers"], '''import SpelledOutNumbers
print(SpelledOutNumberFormatter(.ordinal, gender: .feminine, locale: "es")!.format(Int(CommandLine.arguments.last!) ?? 21))
''', {"locales": ["es"]}),
    # Overnight T25: only the rule sets of the styles that the code names ship; "*" ships all of them (as before T25).
    "spellout-ru": (["SpelledOutNumbers"], '''import SpelledOutNumbers
print(SpelledOutNumberFormatter(.cardinal, locale: "ru")!.format(Int(CommandLine.arguments.last!) ?? 1234))
''', {"locales": ["ru"]}),
    "spellout-ru-all": (["SpelledOutNumbers"], '''import SpelledOutNumbers
print(SpelledOutNumberFormatter(.cardinal, locale: "ru")!.format(Int(CommandLine.arguments.last!) ?? 1234))
''', {"locales": ["ru"], "keys": {"spellout-style": ["*"]}}),
    "spellout-all": (["SpelledOutNumbers"], '''import SpelledOutNumbers
print(SpelledOutNumberFormatter(.cardinal, locale: "de")!.format(Int(CommandLine.arguments.last!) ?? 1234))
''', {"locales": ["de"], "keys": {"spellout-style": ["*"]}}),
    # Overnight T20: the date values without and with their machine forms (DateParsing, ZonedDateParsing).
    "plaindate": (["Dates"], '''import Dates
let date = try! PlainDate(year: .extended(Int32(CommandLine.arguments.count) + 2023), month: .new(1), day: 5, calendar: Gregorian())
print(date.weekday, date.dayOfYear)
''', []),
    # Overnight T33: the Hebrew calendar, as a PlainDate and in date formatting.
    "plaindate-hebrew": (["Dates"], '''import Dates
let date = PlainDate.fromRataDie(RataDie(Int64(CommandLine.arguments.count) + 739_160), calendar: Hebrew())
print(date.extendedYear, date.month.ordinal, date.day, date.dayOfYear, date.daysInMonth)
''', []),
    "date-hebrew": (["DatePatterns", "Calendars"], '''import DatePatterns
import Calendars
print(DatePatternFormatter(date: .long, calendar: .hebrew, locale: "de").format(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000))
''', []),
    # Overnight T32: a range of numbers.
    "number-range": (["Numbers", "NumberRanges"], '''import Numbers
import NumberRanges
print(DecimalFormatter(locale: "de").formatRange(DecimalNumber(CommandLine.arguments.count + 2), DecimalNumber(1234)))
''', []),
    "plaindate-iso": (["Dates", "DateParsing"], '''import Dates
import DateParsing
let date = PlainDate(iso8601: CommandLine.arguments.last!, calendar: Gregorian())
print(date?.weekday as Any, date?.dayOfYear as Any)
''', []),
    "zoned": (["Dates", "DateTimeFormats"], '''import Dates
import DateTimeFormats
let zoned = ZonedDateTime(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000, zone: "Europe/Berlin", calendar: Gregorian())
print(zoned.dateTime, zoned.offsetSeconds)
''', []),
    "zoned-rfc9557": (["Dates", "DateTimeFormats", "ZonedDateParsing"], '''import Dates
import DateTimeFormats
import ZonedDateParsing
let zoned = ZonedDateTime(rfc9557: CommandLine.arguments.last!, calendar: Gregorian())
print(zoned?.dateTime as Any, zoned?.offsetSeconds as Any)
''', []),
    "date-plain": (["DatePatterns"], '''import DatePatterns
let formatter = DatePatternFormatter(pattern: "d. MMMM y, HH:mm", calendar: .gregorian, locale: "de")
print(formatter.format(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000, offsetFromUTC: 3600))
''', []),
    "date-zone": (["DatePatterns"], '''import DatePatterns
let formatter = DatePatternFormatter(pattern: "d. MMMM y, HH:mm z", calendar: .gregorian, locale: "de")
print(formatter.format(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000, in: TimeZoneRules(identifier: "Europe/Berlin")!))
''', []),
    "zone-loop": (["DatePatterns"], '''import DatePatterns
let zones = ["Europe/Berlin", "America/New_York", "America/Los_Angeles", "Asia/Kolkata", "Australia/Sydney", "America/Sao_Paulo",
             "Africa/Cairo", "America/Indiana/Knox"].map { TimeZoneRules(identifier: $0)! }
let formatter = DatePatternFormatter(pattern: CommandLine.arguments[1], calendar: .gregorian, locale: "de")
let moments: [Double] = (0..<125).map { 631_152_000 + Double($0) * 1_580_123.0 }
var total = 0
for _ in 0..<Int(CommandLine.arguments[2])! { for zone in zones { for m in moments { total &+= formatter.format(secondsSince1970: m, in: zone).utf8.count } } }
print(total)
''', []),
    # Overnight T17: the same apps with the names of zones (the product TimeZoneNames); without it a zone is its offset.
    "date-zone-names": (["DatePatterns", "TimeZoneNames"], '''import DatePatterns
import TimeZoneNames
let formatter = DatePatternFormatter(pattern: "d. MMMM y, HH:mm z", calendar: .gregorian, locale: "de")
print(formatter.format(secondsSince1970: Double(CommandLine.arguments.last!) ?? 1_700_000_000, in: TimeZoneRules(identifier: "Europe/Berlin")!))
''', []),
    "zone-loop-names": (["DatePatterns", "TimeZoneNames"], '''import DatePatterns
import TimeZoneNames
let zones = ["Europe/Berlin", "America/New_York", "America/Los_Angeles", "Asia/Kolkata", "Australia/Sydney", "America/Sao_Paulo",
             "Africa/Cairo", "America/Indiana/Knox"].map { TimeZoneRules(identifier: $0)! }
let formatter = DatePatternFormatter(pattern: CommandLine.arguments[1], calendar: .gregorian, locale: "de")
let moments: [Double] = (0..<125).map { 631_152_000 + Double($0) * 1_580_123.0 }
var total = 0
for _ in 0..<Int(CommandLine.arguments[2])! { for zone in zones { for m in moments { total &+= formatter.format(secondsSince1970: m, in: zone).utf8.count } } }
print(total)
''', []),
    "sortkey-loop": (["Collation"], '''import Collation
let collator = CommandLine.arguments[1] == "ja" ? Collator(locale: .ja) : Collator(locale: .zh)
let lines = CommandLine.arguments[2].split(separator: "|").map(String.init)
var total = 0
for _ in 0..<Int(CommandLine.arguments[3])! { for l in lines { total &+= collator.sortKey(l).count } }
print(total)
''', []),
    "nfc-loop": (["Normalization"], '''import Normalization
let nfc = ComposingNormalizer.nfc(), nfd = DecomposingNormalizer.nfd()
let lines = CommandLine.arguments[1].split(separator: "|").map { nfd.normalize(String($0)) }
var total = 0
for _ in 0..<Int(CommandLine.arguments[2])! { for l in lines { total &+= nfc.normalize(l).utf8.count } }
print(total)
''', []),
    "bidi-loop": (["Bidi"], '''import Bidi
let resolver = BidiResolver()
let lines = CommandLine.arguments[1].split(separator: "|").map { "Item \\($0) (code 2025) end" }
var total = 0
for _ in 0..<Int(CommandLine.arguments[2])! { for l in lines { total &+= resolver.resolve(l, direction: .leftToRight).reordered(l.startIndex..<l.endIndex).utf8.count } }
print(total)
''', []),
    "message-loop": (["MessageFormats"], '''import MessageFormats
let message = try! MessageFormat("{count, plural, one {# file} other {# files}} in {folder}", locale: CommandLine.arguments[1])
var total = 0
for _ in 0..<Int(CommandLine.arguments[2])! { for count in 0..<1_000 { total &+= (try! message.format(named: ["count": .int(count), "folder": .string("Pictures")])).utf8.count } }
print(total)
''', []),
    "converter-loop": (["TableConverters", "StatefulConverters"], '''import TableConverters
import StatefulConverters
import Core
let converter = Converter(named: CommandLine.arguments[1])!
var lines: [String] = []
var line = ""
for c in CommandLine.arguments[2].unicodeScalars { line.unicodeScalars.append(c) }
for k in 0..<20 { lines.append(line + String(k)) }
var total = 0
for _ in 0..<Int(CommandLine.arguments.last!)! { for l in lines { total &+= (try? converter.encode(l))?.count ?? 0 } }
print(total)
''', []),
    # Question 25 (decisions 214–216): a locale read into its parts; and with its likely subtags and canonical form.
    "locale-parse": (["Locales"], '''import Locales
let locale = try! Locale(CommandLine.arguments.last!)
print(locale.language, locale.region ?? "", locale.keyword("ca") ?? "")
''', []),
    "locale-transforms": (["Locales", "LocaleTransforms"], '''import Locales
import LocaleTransforms
let locale = try! Locale(CommandLine.arguments.last!)
print(locale.maximized(), locale.minimized(), locale.canonicalized())
''', []),
    # The code review of 2026-12-02: a converter with states by name with the names only (no tables): UTF-7.
    # Overnight T24 (decision 221): one Converter(named:); a name made at run time ships every table unless
    # icu-data.json lists the converters, here UTF-7 (no table).
    "converter-utf7-names": (["AllConverters"], '''import AllConverters
import Core
let converter = Converter(named: CommandLine.arguments.last!)
print(converter.map { (try? $0.encode("a+b")) ?? [] } ?? [0])
''', {"keys": {"converter": ["UTF-7"]}}),
    # Overnight T15: a name made at run time, with the converters listed in icu-data.json: only that table ships.
    "converter-listed": (["TableConverters"], '''import TableConverters
let converter = Converter(named: CommandLine.arguments.last!)!
print(try! converter.encode("Grüße"), try! converter.decode([0x47, 0x72, 0xFC]))
''', {"locales": ["de"], "keys": {"converter": ["windows-1252"]}}),
    "converter": (["TableConverters"], '''import TableConverters
let converter = Converter(named: CommandLine.arguments.last!)!
print(try! converter.encode("Grüße"), try! converter.decode([0x47, 0x72, 0xFC]))
''', []),
    "words": (["Segmentation"], '''import Segmentation
print(WordSegmenter(locale: "en").segment(CommandLine.arguments.last!).count)
''', []),
    "script-only": (["UnicodeProperties"], '''import UnicodeProperties
print(EnumeratedProperty.script.value(CommandLine.arguments.last!.unicodeScalars.first!).rawValue)
''', []),
    # Overnight T10: durations (the 10 units of a duration, the list patterns of units).
    "durations": (["Durations"], '''import Durations
let duration = Duration(hours: 1, minutes: 5, seconds: Double(CommandLine.arguments.last!) ?? 47)
print(DurationFormatter(locale: .en, style: .long).format(duration))
print(DurationFormatter(locale: .en, style: .digital).format(duration))
''', []),
    "units-hours": (["Units"], '''import Units
print(UnitsFormatter(unit: .hour, width: .long, locale: .en).format(Double(CommandLine.arguments.last!) ?? 5))
''', []),
    # Overnight T9: person names in English (CLDR's personNames, as ICU4J's PersonNameFormatter).
    "person-names": (["PersonNames"], '''import PersonNames
let name = PersonName(given: "Mary Sue", surname: CommandLine.arguments.last!, locale: "en")
print(PersonNameFormatter(locale: .en, length: .medium).format(name))
''', []),
    # Overnight T8: title case of a whole text by the words of the locale (u_strToTitle without a break iterator).
    "titlecase-text": (["CaseMapping", "Segmentation", "Titlecasing"], '''import CaseMapping
import Titlecasing
print(TitlecaseMapper().titlecase(CommandLine.arguments.last!, locale: .nl))
''', []),
    "titlecase-segment": (["CaseMapping"], '''import CaseMapping
print(TitlecaseMapper().titlecaseSegment(CommandLine.arguments.last!, locale: "nl"))
''', []),
    # Overnight T7: sentences, and sentences with no break after the abbreviations of en (ICU4C's ss=standard).
    "sentences": (["Segmentation"], '''import Segmentation
print(SentenceSegmenter(locale: .en).segment(CommandLine.arguments.last!).count)
''', []),
    "sentences-abbreviations": (["Segmentation", "SentenceAbbreviations"], '''import Segmentation
import SentenceAbbreviations
print(SentenceSegmenter(locale: .en, breaksAfterAbbreviations: false).segment(CommandLine.arguments.last!).count)
''', []),
    # Overnight T6: Thai words with ICU4C's dictionary (the data tool ships it for the locale th, and the hook links
    # the product SegmentationDictionaries).
    "words-thai": (["Segmentation", "SegmentationDictionaries"], '''import Segmentation
import SegmentationDictionaries
print(WordSegmenter(locale: .th).segment(CommandLine.arguments.last!).count)
''', []),
    # Overnight T6 step 2: Japanese words with ICU4C's cjdict (and the tables of NFKC, which its engine needs).
    "words-japanese": (["Segmentation", "SegmentationDictionaries", "SegmentationDictionariesCJ"], '''import Segmentation
import SegmentationDictionaries
import SegmentationDictionariesCJ
print(WordSegmenter(locale: .ja).segment(CommandLine.arguments.last!).count)
''', []),
    "interval": (["DateIntervals", "DatePatterns"], '''import DateIntervals
import DatePatterns
let formatter = DateIntervalSkeletonFormatter(skeleton: "yMMMd", among: [.gregorian], locale: CommandLine.arguments.last!)!
print(formatter.format(fromSecondsSince1970: 0, toSecondsSince1970: 259_200, in: TimeZoneRules(.gmt)))
''', []),
    "locale-names": (["LocaleNames", "DisplayNames"], '''import LocaleNames
import DisplayNames
var options = DisplayNameOptions()
options.capitalization = .beginningOfSentence
print(LocaleNamesFormatter(options, locale: CommandLine.arguments.last!).localeDisplayName("sh-u-ms-metric") ?? "-")
''', []),
    "gender": (["Genders"], '''import Genders
print(ListGender(locale: "fr").gender(of: [.female, .male]))
''', []),
    # The code review of 2026-12-02: a relative date style (its capitalization per call).
    "relative-style": (["RelativeDateStyles", "DatePatterns"], '''import Core
import DatePatterns
import RelativeDateStyles
let formatter = RelativeDateStyleFormatter(date: .long, time: .short, among: [.gregorian], locale: "en")!
let now = 1_763_904_800.0
print(formatter.format(secondsSince1970: now - 86_400 * (Double(CommandLine.arguments.last!) ?? 1), in: TimeZoneRules(.europe_berlin), now: now))
''', []),
    "message": (["MessageFormats"], '''import MessageFormats
print(try! MessageFormat("{n, plural, one {# file} other {# files}}", locale: "en").format(named: ["n": .int(3)]))
''', []),
    "message-zone": (["MessageFormats", "DatePatterns"], '''import MessageFormats
import DatePatterns
let zone = TimeZoneRules(.america_los_angeles)
print(try! MessageFormat("{0, time, short}", locale: "en", timeZone: zone).format([.date(secondsSince1970: 1_690_000_000)]))
''', []),
    "saslprep": (["StringPrep"], '''import StringPrep
print((try? StringPrepProfile.saslprep.prepare("I\\u{AD}X")) ?? "error")
''', []),
    "collation": (["Collation"], '''import Collation
print(Collator(locale: "de").compare("Äpfel", "Apfel"))
''', []),
    "collation-search": (["Collation", "CollationSearch"], '''import Collation
import CollationSearch
let collator = Collator(locale: "de")
print(collator.firstRange(of: "apfel", in: "Ein Äpfel und ein Apfel") != nil, collator.contains("APFEL", in: "Äpfel"))
''', []),
    "nfc": (["Normalization"], '''import Normalization
print(ComposingNormalizer.nfc().normalize("Cafe\\u{301}"))
''', None),
    "nfc-check": (["Normalization"], '''import Normalization
let nfc = ComposingNormalizer.nfc()
print(nfc.normalize("Cafe\\u{301}"), nfc.isNormalized("Café"), nfc.quickCheck("e\\u{301}"))
''', None),
    "fcd": (["Normalization"], '''import Normalization
print(FCDNormalizer.fcd().normalize("a\\u{301}\\u{316}"), ComposingNormalizer.fcc().normalize("a\\u{316}\\u{300}"))
''', None),
    "charset-name": (["CharsetDetection"], '''import CharsetDetection
let match = CharsetDetector().detect(Array("Grüße aus Köln".utf8))
print(match?.name ?? "", match?.confidence ?? 0)
''', None),
    "charset": (["CharsetDetection"], '''import CharsetDetection
let match = CharsetDetector().detect(Array("Grüße aus Köln".utf8))
print(match?.charset == .utf8, match?.language?.code ?? "", match?.confidence ?? 0)
''', None),
    "names": (["UnicodeNames"], '''import UnicodeNames
let names = CharacterNames()
print(names.name(of: "é") ?? "", names.scalar(named: "latin small letter sharp s") ?? "?")
''', None),
    "translit-name": (["Transliteration", "UnicodeNames"], '''import Transliteration
import UnicodeNames
CharacterNames().install()
print(try! Transliterator("Any-Name").transliterate("é"))
''', ["Any-Name"]),
    "pattern-name-literal": (["UnicodeSets"], '''import UnicodeSets
print(try! UnicodeSet(pattern: "[\\\\N{LATIN SMALL LETTER A}-\\\\N{LATIN SMALL LETTER Z}]").count)
''', []),
    "regex-set": (["UnicodeSets", "UnicodeSetsRegex"], '''import UnicodeSets
import UnicodeSetsRegex
import RegexBuilder
let greek = try! UnicodeSet(pattern: "[[:Greek:]&[:Letter:]]")
print("Ελληνικά abc".matches(of: Regex { OneOrMore(greek) }).count)
''', []),
    "collation-search": (["Collation", "CollationSearch"], '''import Collation
import CollationSearch
let collator = Collator(locale: "de", options: Collator.Options(strength: .primary))
print(collator.firstRange(of: "muller", in: "Herr Müller") != nil)
''', None),
    "collation-implicithan": (["Collation"], '''import Collation
print(Collator(locale: "de").compare("Äpfel", "Apfel"))
''', {"locales": ["de"], "keys": {"collation-root": ["implicithan"]}}),
    "collation-zh": (["Collation"], '''import Collation
print(Collator(locale: "zh").compare("北京", "上海"))
''', {"locales": ["zh"]}),
    "collation-zh-implicithan": (["Collation"], '''import Collation
print(Collator(locale: "zh").compare("北京", "上海"))
''', {"locales": ["zh"], "keys": {"collation-root": ["implicithan"]}}),
    # Fallback speed work (2026-12-02): the identifiers of the benchmark row units.identifier, in a loop, for samples.
    "unit-identifier-loop": (["MeasureUnits"], '''import MeasureUnits
let identifiers = ["meter", "kilometer-per-hour", "square-meter", "meter-per-square-second", "meter-kilogram-per-square-second", "cubic-centimeter",
                   "liter-per-100-kilometer", "milligram-ofglucose-per-deciliter", "pound-force-foot", "kilowatt-hour-per-100-kilometer", "per-second",
                   "megabyte", "square-kilometer-per-hour", "joule-per-kelvin", "mile-per-gallon-imperial", "nanosecond"]
var total = 0
for _ in 0..<Int(CommandLine.arguments.last!)! { for identifier in identifiers { total &+= MeasureUnit(identifier: identifier)?.identifier.utf8.count ?? 0 } }
print(total)
''', {"locales": ["de"], "keys": {"unit": ["*"]}}),
    "unit-identifier": (["MeasureUnits"], '''import MeasureUnits
print(MeasureUnit(identifier: CommandLine.arguments.last!)?.identifier ?? "-")
''', []),
    "rule-numbers": (["NumberSkeletons", "RuleNumbers"], '''import NumberSkeletons
import RuleNumbers
print(NumberOptionsFormatter(style: .decimal, locale: "zh-u-nu-hant").format(decimal: "1234.5") ?? "")
''', []),
    "list": (["Lists"], '''import Lists
print(ListPatternFormatter(locale: "de").format(["Anna", "Ben", "Clara"]))
''', []),
    "list-parts": (["Lists"], '''import Lists
print(ListPatternFormatter(locale: "de").formatToParts(["Anna", "Ben", "Clara"]).items.count)
''', []),
    "translit-greek": (["Transliteration"], '''import Transliteration
print(try! Transliterator("Greek-Latin").transliterate("Ελληνικά Αθήνα"))
''', ["Greek-Latin"]),
    "translit-typed": (["Transliteration"], '''import Transliteration
print(try! Transliterator(.greekLatin).transliterate("Ελληνικά Αθήνα"))
''', []),
    "translit-typed-compound": (["Transliteration"], '''import Transliteration
print(try! Transliterator([.anyLatin, .latinASCII]).transliterate("Ελληνικά Москва"))
''', []),
    "translit-any": (["Transliteration"], '''import Transliteration
print(try! Transliterator("Any-Latin").transliterate("Ελληνικά Москва"))
''', ["Any-Latin"]),
    "translit-lower": (["Transliteration"], '''import Transliteration
print(try! Transliterator("Any-Lower").transliterate("ΟΔΟΣ"))
''', ["Any-Lower"]),
}


def content(path):
    """The sum of the sizes of the sections of a binary (size -m), without the padding of its segments to whole pages."""
    out = subprocess.run(["size", "-m", path], capture_output=True, text=True, check=True).stdout
    return sum(int(m) for m in re.findall(r"^\s*Section \S+: (\d+)", out, re.M))


def data_kinds(folder):
    """The kinds the data tool wrote, with their sizes: the arrays of the data target's C files."""
    kinds = {}
    for path in glob.glob(os.path.join(folder, "Sources", "BenchICUData", "*.c")):
        text = open(path).read()
        for symbol, size in re.findall(r"const uint8_t (\w+)\[(\d+)\]", text):
            kinds[symbol] = int(size)
    return kinds


def module_sizes(path):
    """The bytes of each module in a linker map: the symbols' sizes, by the module of their object file (a .o in
    <Module>.build/; the Swift and C libraries and the rest are "other")."""
    files, sizes, section = {}, {}, None
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith("# Object files:"):
            section = "files"
        elif line.startswith("# Sections:"):
            section = None
        elif line.startswith("# Symbols:"):
            section = "symbols"
        elif line.startswith("# Dead Stripped Symbols:"):
            break
        elif section == "files" and line.startswith("["):
            number, name = line.split("]", 1)
            found = re.search(r"/([A-Za-z0-9_]+)\.build/", name) or re.search(r"/Products/[^/]+/([A-Za-z0-9_]+)\.o$", name.strip())
            files[int(number.strip("[ "))] = found.group(1) if found else "other"
        elif section == "symbols":
            found = re.match(r"^0x[0-9A-Fa-f]+\s+(0x[0-9A-Fa-f]+)\s+\[\s*(\d+)\]", line)
            if found:
                module = files.get(int(found.group(2)), "other")
                sizes[module] = sizes.get(module, 0) + int(found.group(1), 16)
    return sorted(sizes.items(), key=lambda item: -item[1])


def main():
    args = sys.argv[1:]
    module_lines = []
    label = None
    if "--label" in args:
        i = args.index("--label")
        label = args[i + 1]
        del args[i:i + 2]
    if "--no-exported-symbols" in args:
        args.remove("--no-exported-symbols")
        bench.FLAGS.extend(["-Xlinker", "-no_exported_symbols"])
    with_map = "--map" in args
    if with_map:
        args.remove("--map")
        bench.FLAGS.extend(["-Xlinker", "-map", "-Xlinker", "link.map"])
    names = args or list(CASES)
    if "reference" not in names:
        names = ["reference"] + names
    bench.run(["swift", "build", "--product", "icu4s-data"], cwd=ROOT)
    commit = bench.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT).strip()
    if bench.run(["git", "status", "--porcelain"], cwd=ROOT).strip():
        commit += "+"
    lines = ["# Scripts/app-size.py at %s" % commit,
             "# case\tstripped\tover reference\tcontent\tcontent over reference\tdata bytes\tproperty kinds (bytes)"]
    reference = reference_content = None
    for name in names:
        products, code, transliterators = CASES[name]
        text = bench.TEMPLATE.format(name=name, imports="", body=code)
        folder = os.path.join(WORK, name)
        bench.write_app(folder, products, text)
        # The configuration: a list of transliterators, or the whole icu-data.json.
        configuration = transliterators if isinstance(transliterators, dict) else (
            {"locales": ["de"], "keys": {"transliterator": transliterators}} if transliterators else None)
        if configuration:
            with open(os.path.join(folder, "icu-data.json"), "w") as f:
                json.dump(configuration, f)
            bench.run([bench.TOOL, "update", "--package", folder, "--data-target", "BenchICUData"])
        result = bench.measure("reference", folder)
        stripped = result["stripped"]
        inside = content(os.path.join(folder, "Bench.stripped"))
        if name == "reference":
            reference, reference_content = stripped, inside
        kinds = data_kinds(folder)
        properties = {k: v for k, v in kinds.items() if k.startswith("icu4s_properties_")}
        line = "%s\t%d\t%+d\t%d\t%+d\t%d\t%d kinds, %d bytes" % (name, stripped, stripped - reference, inside, inside - reference_content,
                                                                sum(kinds.values()), len(properties), sum(properties.values()))
        print(line)
        sys.stdout.flush()
        lines.append(line)
        if with_map:
            module_lines.append("# " + name)
            module_lines += ["%s\t%d" % row for row in module_sizes(os.path.join(folder, "link.map"))]
    out = os.path.join(ROOT, "Verification", "benchmarks", "app-size-%s.txt" % (label or commit))
    if with_map:
        with open(out.replace(".txt", "-modules.txt"), "w") as f:
            f.write("# The bytes of each module in the app (the sizes of its symbols in the linker's map, by object file)\n")
            f.write("\n".join(module_lines) + "\n")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("written:", os.path.relpath(out, ROOT))


main()
