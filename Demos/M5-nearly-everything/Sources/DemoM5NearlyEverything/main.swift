// M5: nearly every module (Demos/build.py; decision 180).
import Core
import Dates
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
import Converters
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
print(ComposingNormalizer.nfc().normalize("e\u{301}"), WordSegmenter(locale: .de).segment("Guten Tag").count, CaseMapper().uppercase("straße", locale: "de"))
print(BidiResolver().resolve("abc שלום").paragraphs.count, try! Transliterator(.greekLatin).transliterate("Αθήνα"))
print(DomainNameConverter().toASCII("bücher.de").text, SpoofChecker().skeleton("paypal"))
print(try! UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]").count, CharsetDetector().detect(Array("Grüße".utf8))?.name ?? "")
print(try! Converter(named: "windows-1252", names: ConverterNames.table, tables: ConverterTables.table)!.decode([0x80]))
print(AlphabeticIndex(locale: .de).label(of: "Ärger"))
