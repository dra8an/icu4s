// The registry: the kinds, their symbols, their keys. The data build has the same lists
// (DataBuild/tables.py and DataBuild/build.py). A code never changes.

import Core

public enum Registry {
    public static let format = 3
    public static let localeListSymbol = "icu4s_locales_v1"
    public static let localeSymbolPrefix = "icu4s_locale_"
    public static let calendarSymbolPrefix = "icu4s_calendar_"
    /// The functions of the calendars. They are code of the library, not data: the tool passes over them.
    public static let calendarFunctionPrefix = "icu4s_fields_"

    public static let kindCodes: [String: Int] = ["names/regions": 1, "dates/names": 2, "numbers": 3, "dates/patterns": 4, "zones/rules": 5, "zones/names": 6, "plurals": 7, "numbers/compact": 8, "currencies": 9, "units": 10, "units/conversion": 11, "names/languages": 12, "names/scripts": 13, "names/locales": 14, "converters": 15, "converters/names": 16, "dates/relative": 17, "dates/intervals": 18, "regions/preferences": 19, "lists": 20, "normalization": 21, "normalization/compat": 22, "segmentation/grapheme": 23, "segmentation/word": 24, "segmentation/sentence": 25, "casemap": 26, "casemap/title": 27, "segmentation/line": 28, "segmentation/line/styles": 29, "collation": 30, "collation/types": 31, "bidi": 32, "idna": 33, "spoof": 34, "alphaindex": 35, "charsetdetection": 36, "gender": 37, "stringprep/rfc3491": 38, "stringprep/rfc3530cs": 39, "stringprep/rfc3530csci": 40, "stringprep/rfc3530mixp": 41, "stringprep/rfc3722": 42, "stringprep/rfc3920node": 43, "stringprep/rfc3920res": 44, "stringprep/rfc4011": 45, "stringprep/rfc4013": 46, "stringprep/rfc4505": 47, "stringprep/rfc4518": 48, "stringprep/rfc4518ci": 49, "stringprep/unicode32": 50, "transliteration": 51, "unicodeset/patterns": 52, "alphaindex/english": 53, "collation/implicithan": 54, "segmentation/dictionaries": 55, "segmentation/sentence/abbreviations": 56, "names/person": 57].merging(propertyKindCodes) { own, _ in own }
    public static let kindNames: [Int: String] = Dictionary(uniqueKeysWithValues: kindCodes.map { ($1, $0) })
    public static let keySizes: [String: Int] = ["names/regions": 2, "dates/names": 4, "numbers": 4, "dates/patterns": 4, "zones/rules": 4, "zones/names": 4, "plurals": 2, "numbers/compact": 4, "currencies": 4, "units": 4, "units/conversion": 4, "names/languages": 4, "names/scripts": 4, "names/locales": 4, "converters": 4, "converters/names": 4, "dates/relative": 4, "dates/intervals": 4, "regions/preferences": 2, "lists": 2, "normalization": 2, "normalization/compat": 2, "segmentation/grapheme": 2, "segmentation/word": 2, "segmentation/sentence": 2, "casemap": 2, "casemap/title": 2, "segmentation/line": 2, "segmentation/line/styles": 2, "collation": 2, "collation/implicithan": 2, "collation/types": 2, "bidi": 2, "idna": 2, "spoof": 2, "alphaindex": 2, "alphaindex/english": 2, "charsetdetection": 2, "gender": 2, "stringprep/rfc3491": 2, "stringprep/rfc3530cs": 2, "stringprep/rfc3530csci": 2, "stringprep/rfc3530mixp": 2, "stringprep/rfc3722": 2, "stringprep/rfc3920node": 2, "stringprep/rfc3920res": 2, "stringprep/rfc4011": 2, "stringprep/rfc4013": 2, "stringprep/rfc4505": 2, "stringprep/rfc4518": 2, "stringprep/rfc4518ci": 2, "stringprep/unicode32": 2, "transliteration": 4, "unicodeset/patterns": 4, "segmentation/dictionaries": 2, "segmentation/sentence/abbreviations": 2, "names/person": 2].merging(propertyKeySizes) { own, _ in own }
    public static let kindSymbols: [String: String] = [
        "names/regions": "icu4s_names_regions_v1",
        "dates/names": "icu4s_dates_names_v1",
        "numbers": "icu4s_numbers_v1",
        "dates/patterns": "icu4s_dates_patterns_v1",
        "zones/rules": "icu4s_zones_rules_v1",
        "zones/names": "icu4s_zones_names_v1",
        "plurals": "icu4s_plurals_v1",
        "numbers/compact": "icu4s_numbers_compact_v1",
        "currencies": "icu4s_currencies_v1",
        "units": "icu4s_units_v1",
        "units/conversion": "icu4s_units_conversion_v1",
        "names/languages": "icu4s_names_languages_v1",
        "names/scripts": "icu4s_names_scripts_v1",
        "names/locales": "icu4s_names_locales_v1",
        "converters": "icu4s_converters_v1",
        "converters/names": "icu4s_converters_names_v1",
        "dates/relative": "icu4s_dates_relative_v1",
        "dates/intervals": "icu4s_dates_intervals_v1",
        "regions/preferences": "icu4s_regions_preferences_v1",
        "lists": "icu4s_lists_v1",
        "normalization": "icu4s_normalization_v1",
        "normalization/compat": "icu4s_normalization_compat_v1",
        "segmentation/grapheme": "icu4s_segmentation_grapheme_v1",
        "segmentation/word": "icu4s_segmentation_word_v1",
        "segmentation/sentence": "icu4s_segmentation_sentence_v1",
        "casemap": "icu4s_casemap_v1",
        "casemap/title": "icu4s_casemap_title_v1",
        "segmentation/line": "icu4s_segmentation_line_v1",
        "segmentation/line/styles": "icu4s_segmentation_line_styles_v1",
        "segmentation/dictionaries": "icu4s_segmentation_dictionaries_v1",
        "segmentation/sentence/abbreviations": "icu4s_segmentation_sentence_abbreviations_v1",
        "names/person": "icu4s_names_person_v1",
        "collation": "icu4s_collation_v1",
        "collation/types": "icu4s_collation_types_v1",
        "bidi": "icu4s_bidi_v1",
        "idna": "icu4s_idna_v1",
        "spoof": "icu4s_spoof_v1",
        "alphaindex": "icu4s_alphaindex_v1",
        "alphaindex/english": "icu4s_alphaindex_english_v1",
        "collation/implicithan": "icu4s_collation_implicithan_v1",
        "charsetdetection": "icu4s_charsetdetection_v1",
        "gender": "icu4s_gender_v1",
        "stringprep/rfc3491": "icu4s_stringprep_rfc3491_v1",
        "stringprep/rfc3530cs": "icu4s_stringprep_rfc3530cs_v1",
        "stringprep/rfc3530csci": "icu4s_stringprep_rfc3530csci_v1",
        "stringprep/rfc3530mixp": "icu4s_stringprep_rfc3530mixp_v1",
        "stringprep/rfc3722": "icu4s_stringprep_rfc3722_v1",
        "stringprep/rfc3920node": "icu4s_stringprep_rfc3920node_v1",
        "stringprep/rfc3920res": "icu4s_stringprep_rfc3920res_v1",
        "stringprep/rfc4011": "icu4s_stringprep_rfc4011_v1",
        "stringprep/rfc4013": "icu4s_stringprep_rfc4013_v1",
        "stringprep/rfc4505": "icu4s_stringprep_rfc4505_v1",
        "stringprep/rfc4518": "icu4s_stringprep_rfc4518_v1",
        "stringprep/rfc4518ci": "icu4s_stringprep_rfc4518ci_v1",
        "stringprep/unicode32": "icu4s_stringprep_unicode32_v1",
        "transliteration": "icu4s_transliteration_v1",
        "unicodeset/patterns": "icu4s_unicodeset_patterns_v1",
    ].merging(propertySymbols) { own, _ in own }
    /// The kinds that a cut can limit to some converters.
    public static let converterKinds: Set<String> = ["converters"]
    // Decision 144.
    /// The kind of the sets of an app's literal patterns, which the data tool computes.
    public static let patternKind = "unicodeset/patterns"
    /// The kinds whose values have a length of 32 bits, not 16 (a converter can be more than 64 KB).
    public static let largeValueKinds: Set<String> = Set(["converters", "converters/names", "normalization", "normalization/compat", "segmentation/grapheme", "segmentation/word", "segmentation/sentence", "casemap", "casemap/title", "segmentation/line", "segmentation/line/styles", "segmentation/dictionaries", "collation", "collation/implicithan", "collation/types", "bidi", "idna", "spoof", "alphaindex", "alphaindex/english", "charsetdetection", "stringprep/rfc3491", "stringprep/rfc3530cs", "stringprep/rfc3530csci", "stringprep/rfc3530mixp", "stringprep/rfc3722", "stringprep/rfc3920node", "stringprep/rfc3920res", "stringprep/rfc4011", "stringprep/rfc4013", "stringprep/rfc4505", "stringprep/rfc4518", "stringprep/rfc4518ci", "stringprep/unicode32", "transliteration", "unicodeset/patterns"]).union(propertyKindSet)

    /// The canonical name of the converter that a name opens, in ICU4C's alias table (findConverter of ucnv_io.cpp; the
    /// same as find_converter_name of DataBuild/tables.py). The table is normalized: its names are stripped for comparison.
    public static func converterName(in aliases: [UInt8], _ name: String) -> String? {
        func u32(_ at: Int) -> Int { Int(aliases[at]) | Int(aliases[at + 1]) << 8 | Int(aliases[at + 2]) << 16 | Int(aliases[at + 3]) << 24 }
        func unit(_ index: Int) -> Int { Int(aliases[2 * index]) | Int(aliases[2 * index + 1]) << 8 }
        func string(_ base: Int, _ index: Int) -> [UInt8] { Array(aliases[(2 * (base + index))...].prefix { $0 != 0 }) }
        let toc = u32(0)
        var offsets: [Int] = [], at = 2 * (toc + 1)
        for section in 1...toc {
            offsets.append(at)
            at += u32(4 * section)
        }
        guard name.utf8.count < 60 else { return nil }
        // ucnv_io_stripASCIIForCompare.
        let bytes = Array(name.utf8)
        var key: [UInt8] = [], afterDigit = false
        for (i, c) in bytes.enumerated() {
            switch c {
            case 0x41...0x5A, 0x61...0x7A: key.append(c | 0x20); afterDigit = false
            case 0x30:
                if !afterDigit && i + 1 < bytes.count && (0x30...0x39).contains(bytes[i + 1]) { continue }
                key.append(c)
            case 0x31...0x39: key.append(c); afterDigit = true
            default: afterDigit = false
            }
        }
        var start = 0, limit = u32(12), last = -1
        while true {
            let mid = (start + limit) / 2
            if mid == last { return nil }
            last = mid
            let other = string(offsets[8], unit(offsets[2] + mid))
            if key.lexicographicallyPrecedes(other) {
                limit = mid
            } else if other.lexicographicallyPrecedes(key) {
                start = mid
            } else {
                let converter = unit(offsets[3] + mid) & 0xFFF
                return converter < u32(4) ? String(decoding: string(offsets[7], unit(offsets[0] + converter)), as: UTF8.self) : nil
            }
        }
    }

    /// The tables that the converter of a name with options ("ISO_2022,locale=ja,version=2") reads; [] for others.
    /// The same as stateful_tables of DataBuild/tables.py.
    public static func statefulTables(_ name: String) -> [String] {
        let parts = name.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        let base = parts[0]
        var locale = "", version = 0
        for option in parts.dropFirst() {
            if option.hasPrefix("locale=") {
                locale = String(option.dropFirst(7))
            } else if option.hasPrefix("version="), let digit = option.dropFirst(8).first, let value = digit.wholeNumberValue, digit.isASCII {
                version = value
            }
        }
        if base == "HZ" { return ["windows-936-2000"] }
        if base.hasPrefix("LMBCS-") {
            return ["lmb-excp", "ibm-850_P100-1995", "ibm-851_P100-1995", "ibm-9447_P100-2002", "ibm-9448_X100-2005", "ibm-5347_P100-1998",
                    "ibm-852_P100-1995", "ibm-5350_P100-1998", "windows-874-2000", "ibm-943_P15A-2003", "windows-949-2000", "windows-950-2000",
                    "windows-936-2000"]
        }
        if base == "x11-compound-text" {
            return ["icu-internal-compound-s1", "icu-internal-compound-s2", "icu-internal-compound-s3"] + (1...7).map { "icu-internal-compound-d\($0)" }
                + ["icu-internal-compound-t", "ibm-915_P100-1995", "ibm-916_P100-1995", "ibm-914_P100-1995", "ibm-874_P100-1995", "ibm-912_P100-1995",
                   "ibm-913_P100-2000", "iso-8859_14-1998", "ibm-923_P100-1998"]
        }
        guard base == "ISO_2022" else { return [] }
        let lang = Array(locale.prefix(6))
        if lang.count > 2 && lang[2] != "_" { return [] }
        let two = String(lang.prefix(2))
        if (two == "ja" || two == "jp") && version <= 4 {
            var names = ["ibm-943_P15A-2003"]
            if version >= 1 { names.append("jisx-212") }
            if version >= 2 { names += ["ibm-9005_X110-2007", "ibm-5478_P100-1995", "windows-949-2000"] }
            return names
        }
        if (two == "ko" || two == "kr") && version <= 1 { return [version == 1 ? "icu-internal-25546" : "ibm-949_P110-1999"] }
        if (two == "zh" || two == "cn") && version <= 2 { return ["ibm-5478_P100-1995", "cns-11643-1992"] + (version >= 1 ? ["iso-ir-165"] : []) }
        return []
    }

    /// The name of the converter whose table an extension-only converter extends, or nil.
    public static func extensionBase(_ value: [UInt8]?) -> String? {
        guard let value, value.count > 136, value[100] == 4 || value[100] == 5, value[124] == 14 else { return nil }
        let header = value[100] == 4 ? 8 : Int(value[132] & 0x3F)
        return String(decoding: value[(100 + 4 * header)...].prefix { $0 != 0 }, as: UTF8.self)
    }

    /// The number of a converter in a key, from ICU4C's name of it ("ibm-1252_P100-2000"): 28 bits.
    /// (FNV-1a over the bytes, folded. The same as name_number28 of DataBuild/tables.py.)
    public static func converterNumber(_ name: String) -> Int {
        let value = TableReader.fnv1a(name)
        return Int((value ^ (value >> 28)) & 0xFFF_FFFF)
    }
    /// The kinds that a cut can limit to some currencies.
    public static let currencyKinds: Set<String> = ["currencies"]
    /// The kinds that a cut can limit to some regions.
    public static let regionKinds: Set<String> = ["regions/preferences"]

    /// regions/preferences: the number of a region in a key ("AA" is 1, "001" is 678); see DataBuild/kind_region_preferences.py.
    /// nil for a text that is not 2 capital letters or 3 digits.
    public static func regionNumber(_ region: String) -> Int? {
        let bytes = Array(region.utf8)
        if bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) { return 1 + (Int(bytes[0]) - 65) * 26 + Int(bytes[1]) - 65 }
        if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) { return 677 + Int(region)! }
        return nil
    }
    public static let currencySymbolPrefix = "icu4s_currency_"

    /// The kinds that a cut can limit to some units of measure.
    public static let unitKinds: Set<String> = ["units"]
    public static let unitSymbolPrefix = "icu4s_unit_"

    /// The number of a unit in a key, from its letters without the category ("meter", "kilometer-per-hour"):
    /// 64 and up. (FNV-1a over the bytes, folded to 16 bits.)
    public static func unitNumber(_ name: String) -> Int {
        let value = TableReader.fnv1a(name)
        return 64 + Int((value ^ (value >> 16)) & 0xFFFF) % 65472
    }

    /// The first of the sets of the kind currencies that have the currency of each region.
    public static let currencyRegionSet = 6

    /// The key of the currency of a region ("DE") in the kind currencies. nil for a region that is not 2 letters.
    public static func currencyRegionKey(_ region: String) -> Int? {
        let bytes = Array(region.uppercased().utf8)
        guard bytes.count == 2, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) else { return nil }
        let number = (Int(bytes[0]) - 65) * 26 + (Int(bytes[1]) - 65)
        return (currencyRegionSet + (number >> 8)) << 8 | number & 255
    }

    /// The number of a currency in a key: 1 + its 3 letters as a number in base 26. nil for a text that is not 3 capital letters.
    public static func currencyCode(_ currency: String) -> Int? {
        let bytes = Array(currency.utf8)
        guard bytes.count == 3, bytes.allSatisfy({ $0 >= 65 && $0 <= 90 }) else { return nil }
        return 1 + (Int(bytes[0]) - 65) * 676 + (Int(bytes[1]) - 65) * 26 + (Int(bytes[2]) - 65)
    }

    public static func currencyName(_ code: Int) -> String {
        let value = code - 1
        return String(decoding: [UInt8(65 + value / 676), UInt8(65 + value / 26 % 26), UInt8(65 + value % 26)], as: UTF8.self)
    }

    /// The kinds that a cut can limit to some time zones.
    public static let zoneKinds: Set<String> = ["zones/rules", "zones/names"]
    // Decision 115.
    /// The year from which a zone of the "recent" zones of a cut keeps its rules (RECENT_ZONE_YEAR of
    /// DataBuild/tables.py).
    public static let recentZoneYear = 2020
    public static let zoneSymbolPrefix = "icu4s_zone_"
    // Decision 147.
    /// The anchor of a transliterator: the prefix and the 8 hexadecimal digits of the key of its identifier
    /// in lower case (`transliterationKey`), as DataBuild/build.py writes the header.
    public static let transliteratorSymbolPrefix = "icu4s_translit_"
    /// The anchor of a transliterator's identifier: "icu4s_translit_" and 8 hexadecimal digits.
    public static func transliteratorSymbol(_ identifier: String) -> String {
        let hex = String(transliterationKey(identifier.lowercased()), radix: 16)
        return transliteratorSymbolPrefix + String(repeating: "0", count: max(0, 8 - hex.count)) + hex
    }

    /// The symbol of a time zone, without the prefix: "Europe/Berlin" gives "Europe_Berlin", "Etc/GMT+5" gives
    /// "Etc_GMT_plus_5", "Etc/GMT-5" gives "Etc_GMT_minus_5". The data build has the same rule (DataBuild/build.py).
    public static func zoneSymbol(_ identifier: String) -> String {
        var out = ""
        let scalars = Array(identifier.unicodeScalars)
        for (index, scalar) in scalars.enumerated() {
            let digitNext = index + 1 < scalars.count && scalars[index + 1].value >= 48 && scalars[index + 1].value <= 57
            let afterGMT = index >= 3 && String(String.UnicodeScalarView(scalars[(index - 3)..<index])) == "GMT"
            if scalar == "+" { out += "_plus_" }
            else if scalar == "-" && digitNext && afterGMT { out += "_minus_" }
            else if scalar == "/" || scalar == "-" { out += "_" }
            else { out.unicodeScalars.append(scalar) }
        }
        return out
    }

    /// The kinds whose keys start with a calendar and a set, and that have the fallbacks of root.
    public static let calendarKinds: Set<String> = ["dates/names", "dates/patterns", "dates/intervals"]
    public static let symbolKinds: [String: String] = Dictionary(uniqueKeysWithValues: kindSymbols.map { ($1, $0) })

    public static let calendars: [String: Int] = [
        "gregorian": 1, "buddhist": 2, "chinese": 3, "coptic": 4, "dangi": 5, "ethiopic": 6,
        "ethiopic-amete-alem": 7, "generic": 8, "hebrew": 9, "indian": 10, "islamic": 11,
        "islamic-civil": 12, "islamic-rgsa": 13, "islamic-tbla": 14, "islamic-umalqura": 15,
        "iso8601": 16, "japanese": 17, "persian": 18, "roc": 19,
    ]
    public static let calendarNames: [Int: String] = Dictionary(uniqueKeysWithValues: calendars.map { ($1, $0) })

    // Decision 91.
    /// The codes of the numbering systems, from 1. The same list as in DataBuild/tables.py.
    /// The hook of the numbering systems written by rules, which the data of every app defines, and the engine of the
    /// product RuleNumbers that it returns. Code of the library, not data.
    public static let ruleNumbersHookSymbol = "icu4s_rule_numbers_hook", ruleNumbersFunctionSymbol = "icu4s_rule_numbers_format"

    public static let numberingSystems: [String: Int] = {
        let names = """
            adlm ahom arab arabext armn armnlow bali beng bhks brah cakm cham cyrl deva diak ethi fullwide gara geor gong
            gonm grek greklow gujr gukh guru hanidays hanidec hans hansfin hant hantfin hebr hmng hmnp java jpan jpanfin
            jpanyear kali kawi khmr knda krai lana lanatham laoo latn lepc limb mathbold mathdbl mathmono mathsanb
            mathsans mlym modi mong mroo mtei mymr mymrepka mymrpao mymrshan mymrtlng nagm newa nkoo olck onao orya osma
            outlined rohg roman romanlow saur segment shrd sind sinh sora sund sunu takr talu taml tamldec telu thai tibt
            tirh tnsa tols vaii wara wcho
            """.split(whereSeparator: { $0 == " " || $0 == "\n" })
        return Dictionary(uniqueKeysWithValues: names.enumerated().map { (String($1), $0 + 1) })
    }()
    /// "islamic_umalqura", as a symbol has it, gives "islamic-umalqura".
    public static let calendarOfSymbol: [String: String] = Dictionary(uniqueKeysWithValues: calendars.keys.map {
        ($0.split(separator: "-").joined(separator: "_"), $0)
    })

    /// The key of a value of the kind transliteration: the FNV-1a hash of its name, 31 bits (tables.transliteration_key).
    public static func transliterationKey(_ name: String) -> Int { TableReader.nameKey(name) }

    /// The collation types of ICU4C, keys 0 to 13 of collation/types (COLLATION_TYPES of DataBuild/tables.py).
    public static let collationTypes = ["standard", "compat", "search", "traditional", "phonebook", "emoji", "eor", "unihan", "searchjl", "phonetic",
                                        "dictionary", "pinyin", "stroke", "zhuyin"]

    /// The kinds of manifest format 1: does the kind depend on the locale, and its keys.
    public static let manifestKinds: [String: (localeDependent: Bool, keys: [String])] = [
        "names/regions": (true, []),
        "names/languages": (true, []),
        "names/scripts": (true, []),
        "names/locales": (true, []),
        "dates/names": (true, ["calendar"]),
        "dates/patterns": (true, ["calendar"]),
        "dates/intervals": (true, ["calendar"]),
        "regions/preferences": (false, ["region", "likely"]),
        "dates/relative": (true, []),
        "numbers": (true, ["numbering-system"]),
        "numbers/spellout": (true, []),
        "plurals": (true, []),
        "numbers/compact": (true, []),
        "currencies": (true, ["currency"]),
        "units": (true, ["unit"]),
        "units/conversion": (false, []),
        "lists": (true, []),
        "normalization": (false, []),
        "normalization/compat": (false, []),
        "segmentation/grapheme": (true, []),
        "segmentation/word": (true, []),
        "segmentation/sentence": (true, []),
        "casemap": (false, []),
        "casemap/title": (false, []),
        "segmentation/line": (true, []),
        "segmentation/line/styles": (true, []),
        "segmentation/dictionaries": (true, []),
        "segmentation/sentence/abbreviations": (true, []),
        "names/person": (true, []),
        "collation/types": (true, ["type"]),
        "bidi": (false, []),
        "idna": (false, []),
        "spoof": (false, []),
        "alphaindex": (true, []),
        "alphaindex/english": (true, []),
        // ICU4C's other root (decision 168): never shipped as itself; the key root of collation brings it.
        "collation/implicithan": (false, []),
        "charsetdetection": (false, []),
        "gender": (true, []),
        "stringprep/rfc3491": (false, []),
        "stringprep/rfc3530cs": (false, []),
        "stringprep/rfc3530csci": (false, []),
        "stringprep/rfc3530mixp": (false, []),
        "stringprep/rfc3722": (false, []),
        "stringprep/rfc3920node": (false, []),
        "stringprep/rfc3920res": (false, []),
        "stringprep/rfc4011": (false, []),
        "stringprep/rfc4013": (false, []),
        "stringprep/rfc4505": (false, []),
        "stringprep/rfc4518": (false, []),
        "stringprep/rfc4518ci": (false, []),
        "stringprep/unicode32": (false, []),
        "transliteration": (false, ["id"]),
        "unicodeset/patterns": (false, ["pattern", "evaluator"]),
        "zones/names": (true, ["zone"]),
        "zones/rules": (false, ["zone", "zone-recent"]),
        // The key type of collation: the collation types of the app; one other than "standard" brings the kind
        // collation/types with those types (decision 129). The key root: "implicithan" gives the kind ICU4C's other root
        // (decision 168).
        "collation": (true, ["type", "root"]),
        "break/rules": (true, []),
        "break/dictionaries": (false, ["script"]),
        "converters": (false, ["encoding", "stateful"]),
        "converters/names": (false, []),
    ].merging(propertyManifestKinds) { own, _ in own }
}
