// The library on a data set that is loaded at run time, not linked into the program.
// An app links its data (see Examples/DemoApp). Tests and the comparison with ICU4C use this:
// they need the full data, and many different cuts, in one program.

import Foundation
import Core
import Lists
import Normalization
import Segmentation
import CaseMapping
import Collation
import Bidi
import IDNA
import Spoof
import AlphabeticIndexes
import CharsetDetection
import Genders
import StringPrep
import Transliteration
import MessageFormats
import UnicodeProperties
import UnicodeNames
import DatePatterns
import DataKit
import UnicodePropertySource

public final class LoadedData: @unchecked Sendable {
    public let data: DataSet
    private let list: UnsafeMutablePointer<UInt8>
    private var tables: [String: UnsafeMutablePointer<UInt8>] = [:]

    /// The root of the checkout that this file was compiled in.
    public static let checkout: String = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
    public static let fullPackPath = checkout + "/Data/full.pack"

    private static func copy(_ bytes: [UInt8]) -> UnsafeMutablePointer<UInt8> {
        let pointer = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
        pointer.initialize(from: bytes, count: bytes.count)
        return pointer
    }

    /// The bytes stay in memory for the life of the program: values of the library point into them.
    public init(_ data: DataSet) throws {
        self.data = data
        list = LoadedData.copy(data.locales.bytes())
        for (kind, table) in data.tables { tables[kind] = LoadedData.copy(try table.bytes(data.locales)) }
        // The kind collation with ICU4C's other root (decision 168), as the cut of an app that asks for it gives it.
        if let collation = data.tables["collation"], let root = data.tables["collation/implicithan"]?.entries["und"]?[0] {
            tables["collation+implicithan"] = LoadedData.copy(try collation.withCollationRoot(root).bytes(data.locales))
        }
        // A data set with no region preferences has the empty table that an app gets when it lists no regions.
        // A data set without dictionaries has the empty table that an app gets when its locales have none (overnight T6).
        if tables["segmentation/dictionaries"] == nil {
            tables["segmentation/dictionaries"] = LoadedData.copy(try Table(kind: "segmentation/dictionaries").bytes(data.locales))
        }
        if tables["regions/preferences"] == nil {
            tables["regions/preferences"] = LoadedData.copy(try Table(kind: "regions/preferences").bytes(data.locales))
        }
    }

    public convenience init(packPath: String = LoadedData.fullPackPath) throws {
        try self.init(try Tool.readPack(packPath))
    }

    // Decision 177.
    /// The full data of the checkout, read once.
    /// The full data, with its character names installed.
    public static let full: LoadedData = {
        let data = try! LoadedData()
        data.characterNames.install()
        return data
    }()

    // Decision 177.
    /// The character names of the data.
    public var characterNames: CharacterNames {
        let (table, locales) = table("properties/na")
        return CharacterNames(table, locales, kind: 207, name: "properties/na")
    }

    public var regions: RegionNames { RegionNames(table: UnsafePointer(tables["names/regions"]!), locales: UnsafePointer(list)) }
    public var dateNames: DateNames { DateNames(table: UnsafePointer(tables["dates/names"]!), locales: UnsafePointer(list)) }
    public var timeZones: TimeZones {
        TimeZones(rules: UnsafePointer(tables["zones/rules"]!), names: UnsafePointer(tables["zones/names"]!), locales: UnsafePointer(list))
    }
    public var pluralRules: PluralRules {
        PluralRules(table: UnsafePointer(tables["plurals"]!), locales: UnsafePointer(list))
    }
    public var compactNumberFormat: CompactNumberFormat {
        CompactNumberFormat(numbers: UnsafePointer(tables["numbers"]!), compact: UnsafePointer(tables["numbers/compact"]!),
                               plurals: UnsafePointer(tables["plurals"]!), locales: UnsafePointer(list))
    }
    public var currencyFormat: CurrencyFormat {
        CurrencyFormat(numbers: UnsafePointer(tables["numbers"]!), currencies: UnsafePointer(tables["currencies"]!),
                          plurals: UnsafePointer(tables["plurals"]!), locales: UnsafePointer(list))
    }
    public var compactCurrencyFormat: CompactCurrencyFormat {
        CompactCurrencyFormat(numbers: UnsafePointer(tables["numbers"]!), currencies: UnsafePointer(tables["currencies"]!),
                                 plurals: UnsafePointer(tables["plurals"]!), compact: UnsafePointer(tables["numbers/compact"]!), locales: UnsafePointer(list))
    }
    public var unitFormat: UnitFormat {
        UnitFormat(numbers: UnsafePointer(tables["numbers"]!), units: UnsafePointer(tables["units"]!),
                      plurals: UnsafePointer(tables["plurals"]!), locales: UnsafePointer(list))
    }
    public var compactUnitFormat: CompactUnitFormat {
        CompactUnitFormat(numbers: UnsafePointer(tables["numbers"]!), units: UnsafePointer(tables["units"]!),
                             plurals: UnsafePointer(tables["plurals"]!), compact: UnsafePointer(tables["numbers/compact"]!), locales: UnsafePointer(list))
    }
    public var unitConversion: UnitConversion {
        UnitConversion(units: UnsafePointer(tables["units"]!), conversion: UnsafePointer(tables["units/conversion"]!), locales: UnsafePointer(list))
    }
    public var convertedUnitFormat: ConvertedUnitFormat {
        ConvertedUnitFormat(numbers: UnsafePointer(tables["numbers"]!), units: UnsafePointer(tables["units"]!),
                               plurals: UnsafePointer(tables["plurals"]!), conversion: UnsafePointer(tables["units/conversion"]!), locales: UnsafePointer(list))
    }
    public var relativeDateFormat: RelativeDateFormat {
        RelativeDateFormat(relative: UnsafePointer(tables["dates/relative"]!), numbers: UnsafePointer(tables["numbers"]!),
                              plurals: UnsafePointer(tables["plurals"]!), locales: UnsafePointer(list))
    }
    public var converterNames: ConverterNames { ConverterNames(table: UnsafePointer(tables["converters/names"]!), locales: UnsafePointer(list)) }
    public var converterTables: ConverterTables { ConverterTables(table: UnsafePointer(tables["converters"]!), locales: UnsafePointer(list)) }
    public var languageNames: LanguageNames { LanguageNames(table: UnsafePointer(tables["names/languages"]!), locales: UnsafePointer(list)) }
    public var listFormat: ListFormat { ListFormat(table: UnsafePointer(tables["lists"]!), locales: UnsafePointer(list)) }
    public var canonicalNormalization: CanonicalNormalization {
        CanonicalNormalization(table: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var graphemeSegmentation: GraphemeSegmentation { GraphemeSegmentation(table: UnsafePointer(tables["segmentation/grapheme"]!), locales: UnsafePointer(list)) }
    public var wordSegmentation: WordSegmentation { WordSegmentation(table: UnsafePointer(tables["segmentation/word"]!), dictionaries: UnsafePointer(tables["segmentation/dictionaries"]!), locales: UnsafePointer(list)) }
    public var lineSegmentation: LineSegmentation { LineSegmentation(table: UnsafePointer(tables["segmentation/line"]!), dictionaries: UnsafePointer(tables["segmentation/dictionaries"]!), locales: UnsafePointer(list)) }
    public var lineStyleSegmentation: LineStyleSegmentation {
        LineStyleSegmentation(line: UnsafePointer(tables["segmentation/line"]!), styles: UnsafePointer(tables["segmentation/line/styles"]!), dictionaries: UnsafePointer(tables["segmentation/dictionaries"]!), locales: UnsafePointer(list))
    }
    public var personNameData: PersonNameData {
        PersonNameData(names: UnsafePointer(tables["names/person"]!), script: UnsafePointer(tables["properties/sc"]!), casemap: UnsafePointer(tables["casemap"]!),
                       title: UnsafePointer(tables["casemap/title"]!), word: UnsafePointer(tables["segmentation/word"]!),
                       dictionaries: UnsafePointer(tables["segmentation/dictionaries"]!), grapheme: UnsafePointer(tables["segmentation/grapheme"]!),
                       locales: UnsafePointer(list))
    }
    public var sentenceAbbreviationSegmentation: SentenceAbbreviationSegmentation {
        SentenceAbbreviationSegmentation(table: UnsafePointer(tables["segmentation/sentence"]!), abbreviations: UnsafePointer(tables["segmentation/sentence/abbreviations"]!), locales: UnsafePointer(list))
    }
    public var sentenceSegmentation: SentenceSegmentation { SentenceSegmentation(table: UnsafePointer(tables["segmentation/sentence"]!), locales: UnsafePointer(list)) }
    /// The table of a kind and the list of locales, for the kinds that have no C value here (the Unicode properties).
    public func table(_ kind: String) -> (table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>) { (UnsafePointer(tables[kind]!), UnsafePointer(list)) }

    public var alphabeticIndexData: AlphabeticIndexData {
        AlphabeticIndexData(buckets: UnsafePointer(tables["alphaindex"]!), collation: UnsafePointer(tables["collation"]!),
                            normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var alphabeticIndexEnglishData: AlphabeticIndexEnglishData {
        AlphabeticIndexEnglishData(buckets: UnsafePointer(tables["alphaindex/english"]!), collation: UnsafePointer(tables["collation"]!),
                                   normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var charsetDetectionData: CharsetDetectionData { CharsetDetectionData(table: UnsafePointer(tables["charsetdetection"]!), locales: UnsafePointer(list)) }
    public var localeTransformData: LocaleTransformData {
        LocaleTransformData(table: UnsafePointer(tables["locales/transforms"]!), locales: UnsafePointer(list))
    }
    public var genderData: GenderData { GenderData(table: UnsafePointer(tables["gender"]!), locales: UnsafePointer(list)) }
    public var messageFormatData: MessageFormatData {
        MessageFormatData(names: UnsafePointer(tables["dates/names"]!), patterns: UnsafePointer(tables["dates/patterns"]!), numbers: UnsafePointer(tables["numbers"]!),
                          regions: UnsafePointer(tables["regions/preferences"]!), currencies: UnsafePointer(tables["currencies"]!),
                          plurals: UnsafePointer(tables["plurals"]!), compact: UnsafePointer(tables["numbers/compact"]!), locales: UnsafePointer(list))
    }
    public var spoofData: SpoofData { SpoofData(spoof: UnsafePointer(tables["spoof"]!), normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list)) }
    public var spoofBidiData: SpoofBidiData { SpoofBidiData(bidi: UnsafePointer(tables["bidi"]!), generalCategory: UnsafePointer(tables["properties/gc"]!), locales: UnsafePointer(list)) }
    public var idnaData: IDNAData { IDNAData(idna: UnsafePointer(tables["idna"]!), normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list)) }
    public var transliterationData: TransliterationData {
        TransliterationData(rules: UnsafePointer(tables["transliteration"]!), canonical: UnsafePointer(tables["normalization"]!),
                            compat: UnsafePointer(tables["normalization/compat"]!), casemap: UnsafePointer(tables["casemap"]!),
                            title: UnsafePointer(tables["casemap/title"]!), word: UnsafePointer(tables["segmentation/word"]!), dictionaries: UnsafePointer(tables["segmentation/dictionaries"]!), locales: UnsafePointer(list))
    }

    /// Every property of the data (as PropertySource.all).
    public var propertySource: PropertySource {
        PropertySource(Registry.propertyKinds.map { row in
            let (table, locales) = table(row.kind)
            return (row.property, row.code, row.kind, row.type, table, locales)
        })
    }

    /// The StringPrep profile of a file of ICU4C (data/sprep/<file>.txt).
    public func stringPrepProfile(_ file: String) -> StringPrepProfile {
        func t(_ kind: String) -> UnsafePointer<UInt8> { UnsafePointer(tables[kind]!) }
        return switch file {
        case "rfc3491": StringPrepRFC3491(profile: t("stringprep/rfc3491"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3530cs": StringPrepRFC3530CS(profile: t("stringprep/rfc3530cs"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3530csci": StringPrepRFC3530CSCI(profile: t("stringprep/rfc3530csci"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3530mixp": StringPrepRFC3530MIXP(profile: t("stringprep/rfc3530mixp"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3722": StringPrepRFC3722(profile: t("stringprep/rfc3722"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3920node": StringPrepRFC3920NODE(profile: t("stringprep/rfc3920node"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc3920res": StringPrepRFC3920RES(profile: t("stringprep/rfc3920res"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc4011": StringPrepRFC4011(profile: t("stringprep/rfc4011"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc4013": StringPrepRFC4013(profile: t("stringprep/rfc4013"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc4505": StringPrepRFC4505(profile: t("stringprep/rfc4505"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc4518": StringPrepRFC4518(profile: t("stringprep/rfc4518"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        case "rfc4518ci": StringPrepRFC4518CI(profile: t("stringprep/rfc4518ci"), unicode32: t("stringprep/unicode32"), bidi: t("properties/bc"), canonical: t("normalization"), compat: t("normalization/compat"), locales: UnsafePointer(list)).profile()
        default: preconditionFailure("no StringPrep profile \(file)")
        }
    }
    public var bidiData: BidiData { BidiData(table: UnsafePointer(tables["bidi"]!), locales: UnsafePointer(list)) }
    public var collationTables: CollationTables {
        CollationTables(collation: UnsafePointer(tables["collation"]!), normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    // Decision 168.
    /// The collation of ICU4C's other root, implicithan.
    public var implicithanCollationTables: CollationTables {
        CollationTables(collation: UnsafePointer(tables["collation+implicithan"]!), normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var implicithanCollationTypeTables: CollationTypeTables {
        CollationTypeTables(types: UnsafePointer(tables["collation/types"]!), collation: UnsafePointer(tables["collation+implicithan"]!),
                            normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var collationTypeTables: CollationTypeTables {
        CollationTypeTables(types: UnsafePointer(tables["collation/types"]!), collation: UnsafePointer(tables["collation"]!),
                            normalization: UnsafePointer(tables["normalization"]!), locales: UnsafePointer(list))
    }
    public var caseMapData: CaseMapData { CaseMapData(table: UnsafePointer(tables["casemap"]!), locales: UnsafePointer(list)) }
    public var titleCaseMapData: TitleCaseMapData {
        TitleCaseMapData(casemap: UnsafePointer(tables["casemap"]!), title: UnsafePointer(tables["casemap/title"]!), locales: UnsafePointer(list))
    }
    public var compatibilityNormalization: CompatibilityNormalization {
        CompatibilityNormalization(canonical: UnsafePointer(tables["normalization"]!), compat: UnsafePointer(tables["normalization/compat"]!), locales: UnsafePointer(list))
    }
    public var scriptNames: ScriptNames { ScriptNames(table: UnsafePointer(tables["names/scripts"]!), locales: UnsafePointer(list)) }
    public var localeDisplayNames: LocaleDisplayNames {
        LocaleDisplayNames(languages: UnsafePointer(tables["names/languages"]!), scripts: UnsafePointer(tables["names/scripts"]!),
                              regions: UnsafePointer(tables["names/regions"]!), names: UnsafePointer(tables["names/locales"]!), locales: UnsafePointer(list))
    }
    public var spelledOutNumberData: SpelledOutNumberData {
        SpelledOutNumberData(rules: UnsafePointer(tables["numbers/spellout"]!), plurals: UnsafePointer(tables["plurals"]!),
                             numbers: UnsafePointer(tables["numbers"]!), locales: UnsafePointer(list))
    }
    public var numberFormat: NumberFormat {
        NumberFormat(numbers: UnsafePointer(tables["numbers"]!), locales: UnsafePointer(list))
    }
    public var dateIntervalFormat: DateIntervalFormat {
        DateIntervalFormat(names: UnsafePointer(tables["dates/names"]!), patterns: UnsafePointer(tables["dates/patterns"]!),
                              numbers: UnsafePointer(tables["numbers"]!), intervals: UnsafePointer(tables["dates/intervals"]!),
                              regions: UnsafePointer(tables["regions/preferences"]!), locales: UnsafePointer(list))
    }
    public var dateFormat: DateFormat {
        DateFormat(names: UnsafePointer(tables["dates/names"]!), patterns: UnsafePointer(tables["dates/patterns"]!),
                      numbers: UnsafePointer(tables["numbers"]!), regions: UnsafePointer(tables["regions/preferences"]!), locales: UnsafePointer(list))
    }
}

/// Every calendar, as a value: for tests and for the comparison with ICU4C, where the data is not linked.
/// An app writes `.gregorian`; that needs the anchor of the calendar in the linked data.
public let allCalendars: [CalendarIdentifier] = {
    let functions: [(String, icu4s_calendar_function)] = [
        ("gregorian", icu4s_fields_gregorian), ("iso8601", icu4s_fields_iso8601), ("generic", icu4s_fields_generic),
        ("buddhist", icu4s_fields_buddhist), ("roc", icu4s_fields_roc), ("japanese", icu4s_fields_japanese),
        ("coptic", icu4s_fields_coptic), ("ethiopic", icu4s_fields_ethiopic), ("ethiopic-amete-alem", icu4s_fields_ethiopic_amete_alem),
        ("indian", icu4s_fields_indian), ("persian", icu4s_fields_persian), ("hebrew", icu4s_fields_hebrew),
        ("islamic-civil", icu4s_fields_islamic_civil), ("islamic-tbla", icu4s_fields_islamic_tbla),
        ("islamic-umalqura", icu4s_fields_islamic_umalqura), ("islamic", icu4s_fields_islamic),
        ("islamic-rgsa", icu4s_fields_islamic_rgsa), ("chinese", icu4s_fields_chinese), ("dangi", icu4s_fields_dangi),
    ]
    return functions.map { CalendarIdentifier(identifier: UnsafePointer(strdup($0.0)!), fields: $0.1) }
}()

/// The names of the sets of date names, as the ICU4C programs print them.
public enum DateNameSets {
    public static let types = ["months", "days", "quarters", "eras", "dayPeriods"]
    public static let contexts = ["format", "stand-alone"]
    public static let widths = ["wide", "abbreviated", "narrow", "short"]

    /// Every set that exists: (type, context, width, name).
    public static let all: [(type: Int, context: NameContext, width: NameWidth, name: String)] = {
        var result: [(Int, NameContext, NameWidth, String)] = []
        for (type, typeName) in types.enumerated() {
            for context in NameContext.allCases where !(typeName == "eras" && context == .standalone) {
                for width in NameWidth.allCases where !(width == .short && typeName != "days") {
                    result.append((type, context, width, "\(typeName)/\(contexts[context.rawValue])/\(widths[width.rawValue])"))
                }
            }
        }
        return result
    }()

    /// The key of a set in the table: calendar * 256 + type * 8 + context * 4 + width.
    public static func group(calendar: Int, type: Int, context: NameContext, width: NameWidth) -> Int {
        calendar << 8 | type << 3 | context.rawValue << 2 | width.rawValue
    }
}

/// The text of a region key: 82 gives "DE", 677 gives "001".
public func regionText(_ key: Int) -> String {
    if key < 676 { return String(UnicodeScalar(UInt8(65 + key / 26))) + String(UnicodeScalar(UInt8(65 + key % 26))) }
    let number = String(key - 676)
    return String(repeating: "0", count: 3 - number.count) + number
}

/// One line of date names in the form of Verification/oracle/icu_dates.cpp:
/// locale, calendar, set, then "item=name" for each name that is not empty, with the separator U+001F.
public func dateNamesLine(_ names: CalendarNames, locale: String, set: (type: Int, context: NameContext, width: NameWidth, name: String)) -> String {
    var line = "\(locale)\t\(names.calendar)\t\(set.name)\t"
    for (item, name) in names.names(type: set.type, set.context, set.width) where !name.isEmpty {
        line += "\u{1F}\(item)=\(name)"
    }
    return line
}

/// The full data, for the tests (LibraryTests and PortedTests).
public let full = LoadedData.full

/// The lines of a file of Tests/Golden, without empty lines.
public func golden(_ name: String) -> [Substring] {
    let text = try! String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/" + name, encoding: .utf8)
    return text.split(separator: "\n", omittingEmptySubsequences: true)
}
