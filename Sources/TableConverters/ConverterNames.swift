// The names of the converters (ICU4C: common/ucnv_io.cpp). The data is ICU4C's alias table (cnvalias.icu after its
// data header), made by DataBuild/gencnval.py from ICU4C's list of names, convrtrs.txt: the kind converters/names.
//
// A converter has a canonical name ("ibm-1252_P100-2000"), and aliases ("windows-1252", "cp1252"). A name is
// compared as ICU4C compares names: in small letters, with letters and digits only, with no zeros before a number
// ("UTF-8", "utf8" and "Utf 08" are the same). A standard (IANA, MIME, WINDOWS, JAVA, IBM, UTR22, ...) lists some
// aliases of a converter, its preferred one first.

import CData
import Converters
import Core

extension ConverterNames: @unchecked @retroactive Sendable {}

/// ICU4C's alias table, in place.
struct AliasTable {
    let raw: RawBytes
    let converterCount: Int, tagCount: Int, aliasCount: Int
    let converterList: Int, tagList: Int, aliasList: Int, untaggedConverters: Int, taggedAliasArray: Int, taggedAliasLists: Int
    let taggedAliasListsSize: Int
    let strings: Int, normalizedStrings: Int

    static let ambiguousBit = 0x8000, converterIndexMask = 0xFFF, hiddenTags = 1, maxNameLength = 60

    init(_ raw: RawBytes) {
        self.raw = raw
        let tocLength = Int(raw.u32(0))
        func size(_ i: Int) -> Int { Int(raw.u32(4 * i)) }
        (converterCount, tagCount, aliasCount) = (size(1), size(2), size(3))
        var offset = 2 * (tocLength + 1)
        converterList = offset; offset += size(1)
        tagList = offset; offset += size(2)
        aliasList = offset; offset += size(3)
        untaggedConverters = offset; offset += size(4)
        taggedAliasArray = offset; offset += size(5)
        taggedAliasLists = offset; offset += size(6)
        taggedAliasListsSize = size(6)
        offset += size(7)
        strings = offset; offset += size(8)
        normalizedStrings = tocLength > 8 && raw.u16(2 * (taggedAliasLists + size(6))) != 0 ? offset : strings
    }

    /// A 16-bit unit of the table.
    func unit(_ at: Int) -> Int { raw.u16(2 * at) }

    func cString(_ base: Int, _ index: Int) -> [UInt8] {
        var out: [UInt8] = []
        var at = 2 * (base + index)
        while raw.u8(at) != 0 {
            out.append(UInt8(raw.u8(at)))
            at += 1
        }
        return out
    }
    func string(_ index: Int) -> String { String(decoding: cString(strings, index), as: UTF8.self) }

    /// ucnv_io_stripASCIIForCompare.
    static func stripped(_ name: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [], afterDigit = false
        for (i, c) in name.enumerated() {
            switch c {
            case 0x41...0x5A, 0x61...0x7A:
                out.append(c | 0x20)
                afterDigit = false
            case 0x30:
                if !afterDigit && i + 1 < name.count && (0x30...0x39).contains(name[i + 1]) { continue }
                out.append(c)
            case 0x31...0x39:
                out.append(c)
                afterDigit = true
            default:
                afterDigit = false
            }
        }
        return out
    }

    static func sameNames(_ a: [UInt8], _ b: [UInt8]) -> Bool { stripped(a) == stripped(b) }

    /// findConverter: the number of the converter that a name opens, and whether more converters have the name.
    func findConverter(_ alias: [UInt8]) -> (converter: Int, ambiguous: Bool)? {
        guard alias.count < AliasTable.maxNameLength else { return nil }
        let key = AliasTable.stripped(alias)
        var start = 0, limit = aliasCount, lastMid = -1
        while true {
            let mid = (start + limit) / 2
            if lastMid == mid { break }
            lastMid = mid
            let other = cString(normalizedStrings, unit(aliasList + mid))
            if key.lexicographicallyPrecedes(other) {
                limit = mid
            } else if other.lexicographicallyPrecedes(key) {
                start = mid
            } else {
                let value = unit(untaggedConverters + mid)
                return (value & AliasTable.converterIndexMask, value & AliasTable.ambiguousBit != 0)
            }
        }
        return nil
    }

    /// getTagNumber.
    func tagNumber(_ standard: String) -> Int? {
        let wanted = Array(standard.utf8).map { $0 >= 0x41 && $0 <= 0x5A ? $0 | 0x20 : $0 }
        for tag in 0..<tagCount where cString(strings, unit(tagList + tag)).map({ $0 >= 0x41 && $0 <= 0x5A ? $0 | 0x20 : $0 }) == wanted {
            return tag
        }
        return nil
    }

    /// The offset of a list of names in taggedAliasLists (0: none).
    func listOffset(tag: Int, converter: Int) -> Int { unit(taggedAliasArray + tag * converterCount + converter) }

    /// The names of a list.
    func names(_ listOffset: Int) -> [Int] {
        guard listOffset != 0 else { return [] }
        return (0..<unit(taggedAliasLists + listOffset)).map { unit(taggedAliasLists + listOffset + 1 + $0) }
    }

    func isInList(_ alias: [UInt8], _ listOffset: Int) -> Bool {
        names(listOffset).contains { $0 != 0 && AliasTable.sameNames(alias, cString(strings, $0)) }
    }

    /// findTaggedAliasListsOffset: the list of a standard for the converter of a name; 0: none, nil: no such
    /// converter or standard.
    func taggedListOffset(_ alias: [UInt8], _ standard: String) -> Int? {
        guard let tag = tagNumber(standard), tag < tagCount - AliasTable.hiddenTags, let (converter, ambiguous) = findConverter(alias),
              converter < converterCount else { return nil }
        let offset = listOffset(tag: tag, converter: converter)
        if offset != 0 && unit(taggedAliasLists + offset + 1) != 0 { return offset }
        if ambiguous {
            // A name of more than one converter: the first list of any standard that has it, whose converter has a
            // preferred name in the standard.
            for index in 0..<(tagCount * converterCount) {
                let list = unit(taggedAliasArray + index)
                if list != 0 && isInList(alias, list) {
                    let other = listOffset(tag: tag, converter: index % converterCount)
                    if other != 0 && unit(taggedAliasLists + other + 1) != 0 { return other }
                }
            }
        }
        return 0
    }

    /// findTaggedConverterNum.
    func taggedConverter(_ alias: [UInt8], _ standard: String) -> Int? {
        guard let tag = tagNumber(standard), tag < tagCount - AliasTable.hiddenTags, let (converter, ambiguous) = findConverter(alias),
              converter < converterCount else { return nil }
        if isInList(alias, listOffset(tag: tag, converter: converter)) { return converter }
        if ambiguous {
            for other in 0..<converterCount where isInList(alias, listOffset(tag: tag, converter: other)) { return other }
        }
        return nil
    }
}

extension ConverterNames {
    var aliasTable: AliasTable {
        let reader = TableReader(table: self.table, locales: self.locales, kind: 16, name: "converters/names")
        let root = LocaleStart(table: reader, kind: "converters/names", identifier: "und").start
        let found = reader.find(from: root, key: 0)!
        return AliasTable(RawBytes(base: reader.largeValue(found.reference).baseAddress!))
    }

    /// The canonical name of the converter that a name opens (ucnv_io_getConverterName): "windows-1252" →
    /// "ibm-5348_P100-1997". A name with "x-" before it is tried without it too. nil: no converter has the name.
    @usableFromInline
    package func canonicalName(of name: String) -> String? {
        let table = aliasTable
        for candidate in [name, name.hasPrefix("x-") ? String(name.dropFirst(2)) : nil].compactMap({ $0 }) where !candidate.isEmpty {
            if let (converter, _) = table.findConverter(Array(candidate.utf8)), converter < table.converterCount {
                return table.string(table.unit(table.converterList + converter))
            }
        }
        return nil
    }

    /// True when the name is a name of more than one converter (ICU4C's U_AMBIGUOUS_ALIAS_WARNING); the name
    /// opens the converter of the standard listed first in ICU4C's list.
    @usableFromInline
    package func isAmbiguous(_ name: String) -> Bool { aliasTable.findConverter(Array(name.utf8))?.ambiguous ?? false }

    /// All names of the converter that a name opens, its canonical name first (ucnv_getAliases).
    @usableFromInline
    package func aliases(of name: String) -> [String] {
        let table = aliasTable
        guard !name.isEmpty, let (converter, _) = table.findConverter(Array(name.utf8)), converter < table.converterCount else { return [] }
        return table.names(table.listOffset(tag: table.tagCount - 1, converter: converter)).map(table.string)
    }

    /// The standards (ucnv_getStandard): "UTR22", "IBM", "WINDOWS", "JAVA", "IANA", "MIME", ..., and last "", the
    /// names that no standard lists.
    @usableFromInline
    package var standards: [String] {
        let table = aliasTable
        return (0..<(table.tagCount - AliasTable.hiddenTags)).map { table.string(table.unit(table.tagList + $0)) }
    }

    /// The preferred name in a standard of the converter that a name opens (ucnv_getStandardName):
    /// ("ibm-5348_P100-1997", "MIME") → "windows-1252". nil: the standard has no preferred name for it.
    @usableFromInline
    package func standardName(of name: String, standard: String) -> String? {
        let table = aliasTable
        guard !name.isEmpty, let offset = table.taggedListOffset(Array(name.utf8), standard), offset > 0, offset < table.taggedAliasListsSize else {
            return nil
        }
        let first = table.unit(table.taggedAliasLists + offset + 1)
        return first != 0 ? table.string(first) : nil
    }

    /// The names in a standard of the converter that a name opens, the preferred one first (ucnv_openStandardNames).
    /// nil: no such converter or standard.
    @usableFromInline
    package func standardNames(of name: String, standard: String) -> [String]? {
        let table = aliasTable
        guard !name.isEmpty, let offset = table.taggedListOffset(Array(name.utf8), standard), offset < table.taggedAliasListsSize else { return nil }
        return table.names(offset).map(table.string)
    }

    /// The canonical name of the converter that has a name in a standard (ucnv_getCanonicalName):
    /// ("windows-936", "IBM") → "ibm-1386_P100-2001", and ("windows-936", "WINDOWS") → "windows-936-2000".
    @usableFromInline
    package func canonicalName(of name: String, standard: String) -> String? {
        let table = aliasTable
        guard !name.isEmpty, let converter = table.taggedConverter(Array(name.utf8), standard) else { return nil }
        return table.string(table.unit(table.converterList + converter))
    }

    /// The canonical names of all converters of ICU4C, in the order of its list (ucnv_openAllNames). Not all of them
    /// are in this library yet.
    package var allNames: [String] {
        let table = aliasTable
        return (0..<table.converterCount).map { table.string(table.unit(table.converterList + $0)) }
    }
}

/// The parts of a name with options ("UTF-16,version=1", "SCSU,locale=ja"): ICU4C's UConverterNamePieces.
package struct ConverterNamePieces {
    package var version = 0, swapLFNL = false, locale = ""

    package init() {}

    /// parseConverterOptions: the name before the first comma (nil: 60 bytes or more), and the options after it.
    package mutating func parse(_ name: String) -> String? {
        let bytes = Array(name.utf8)
        var at = 0
        while at < bytes.count && bytes[at] != 0x2C {
            at += 1
            if at >= AliasTable.maxNameLength { return nil }
        }
        let base = String(decoding: bytes[0..<at], as: UTF8.self)
        func starts(_ text: String) -> Bool { bytes[at...].starts(with: Array(text.utf8)) }
        while at < bytes.count {
            if bytes[at] == 0x2C { at += 1 }
            if starts("locale=") {
                at += 7
                let start = at
                while at < bytes.count && bytes[at] != 0x2C { at += 1 }
                if at - start >= 157 { return nil }
                locale = String(decoding: bytes[start..<at], as: UTF8.self)
            } else if starts("version=") {
                at += 8
                if at >= bytes.count {
                    version = 0
                    return base
                } else if (0x30...0x39).contains(bytes[at]) {
                    version = Int(bytes[at] - 0x30)
                    at += 1
                }
            } else if starts("swaplfnl") {
                at += 8
                swapLFNL = true
            } else {
                // An option that is not known: up to the next comma.
                while at < bytes.count {
                    at += 1
                    if bytes[at - 1] == 0x2C { break }
                }
            }
        }
        return base
    }
}

extension Converter {
    /// A converter by any name of it, with options, as ICU4C's ucnv_open: "windows-1252", "Shift_JIS", "utf8",
    /// "UnicodeBig", "UTF-16,version=1", "SCSU,locale=ja". The name is found in `names`; a converter with a mapping
    /// table comes from `tables`. nil: no converter has the name, or this library does not have that converter yet.
    @usableFromInline
    package convenience init?(named name: String, names: ConverterNames, tables: ConverterTables? = nil) {
        var pieces = ConverterNamePieces()
        guard let base = pieces.parse(name) else { return nil }
        // A name that is not in the list of names: ICU4C's names of its algorithmic converters, compared as names are
        // (getAlgorithmicTypeFromName): "iscii", "utf16platformendian".
        var canonical = Converter.algorithmicTypes[String(decoding: AliasTable.stripped(Array(base.utf8)), as: UTF8.self)] ?? base
        if let found = names.canonicalName(of: base) {
            canonical = found
            // A canonical name can have options of its own ("UTF-16BE,version=1" of "UnicodeBig").
            if found.contains(",") {
                guard let parsed = pieces.parse(found) else { return nil }
                canonical = parsed
            }
        }
        canonical = converterForByteOrder(canonical) ?? canonical
        // The options that a converter knows; the others it does not see. A version that it does not have is an error.
        var full = canonical
        if let highest = ["UTF-16": 2, "UTF-16BE": 1, "UTF-16LE": 1, "UTF-7": 1][canonical] {
            if pieces.version > highest { return nil }
            if pieces.version > 0 { full += ",version=\(pieces.version)" }
        }
        let locale = Array(pieces.locale.utf8)
        if canonical == "SCSU" && locale.starts(with: Array("ja".utf8)) && (locale.count == 2 || locale[2] == 0x5F) { full += ",locale=ja" }
        if canonical == "ISCII" {
            guard let converter = Converter.stateful(named: "ISCII,version=\(pieces.version)", tables: tables) else { return nil }
            self.init(converter)
        } else if canonical.hasPrefix("LMBCS-") {
            guard let converter = tables?.converter(named: canonical + (pieces.locale.isEmpty ? "" : ",locale=\(pieces.locale)")) else { return nil }
            self.init(converter)
        } else if canonical == "ISO_2022" {
            guard let converter = tables?.converter(named: "ISO_2022,locale=\(pieces.locale),version=\(pieces.version)") else { return nil }
            self.init(converter)
        } else if let converter = Converter.unicodeForm(named: full) {
            self.init(converter)
        } else if StatefulConverterNames.algorithmic.contains(full) {
            guard let converter = Converter.stateful(named: full, tables: tables) else { return nil }
            self.init(converter)
        } else if let converter = tables?.converter(named: canonical, swapLFNL: pieces.swapLFNL) {
            self.init(converter)
        } else {
            return nil
        }
    }
}

extension Converter {
    /// ICU4C's cnvNameType: the stripped names of its algorithmic converters (for a little-endian platform), with the
    /// base name of each here.
    static let algorithmicTypes: [String: String] = [
        "bocu1": "BOCU-1", "cesu8": "CESU-8", "hz": "HZ", "imapmailboxname": "IMAP-mailbox-name", "iscii": "ISCII", "iso2022": "ISO_2022",
        "iso88591": "ISO-8859-1", "lmbcs1": "LMBCS-1", "lmbcs11": "LMBCS-11", "lmbcs16": "LMBCS-16", "lmbcs17": "LMBCS-17", "lmbcs18": "LMBCS-18",
        "lmbcs19": "LMBCS-19", "lmbcs2": "LMBCS-2", "lmbcs3": "LMBCS-3", "lmbcs4": "LMBCS-4", "lmbcs5": "LMBCS-5", "lmbcs6": "LMBCS-6",
        "lmbcs8": "LMBCS-8", "scsu": "SCSU", "usascii": "US-ASCII", "utf16": "UTF-16", "utf16be": "UTF-16BE", "utf16le": "UTF-16LE",
        "utf16oppositeendian": "UTF-16BE", "utf16platformendian": "UTF-16LE", "utf32": "UTF-32", "utf32be": "UTF-32BE", "utf32le": "UTF-32LE",
        "utf32oppositeendian": "UTF-32BE", "utf32platformendian": "UTF-32LE", "utf7": "UTF-7", "utf8": "UTF-8", "x11compoundtext": "x11-compound-text",
    ]
}

extension ConverterNames {
    /// Whether ucnv_open gives U_AMBIGUOUS_ALIAS_WARNING for a name: the name is one of more than one converter, or
    /// the converter loads a table by such a name (ISO-2022-JP loads "Shift-JIS", HZ "GBK", ...), whose warning
    /// ICU4C passes on.
    package func isAmbiguousToOpen(_ name: String) -> Bool {
        var pieces = ConverterNamePieces()
        guard let base = pieces.parse(name) else { return false }
        if isAmbiguous(base) { return true }
        // The converter, found as ucnv_open finds it.
        var canonical = Converter.algorithmicTypes[String(decoding: AliasTable.stripped(Array(base.utf8)), as: UTF8.self)] ?? base
        if let found = canonicalName(of: base) {
            canonical = found.contains(",") ? pieces.parse(found) ?? found : found
        }
        var loaded: [String] = []
        switch canonical {
        case "HZ": loaded = ["GBK"]
        case "ISO_2022":
            switch ISO2022Kind(locale: pieces.locale, version: pieces.version) {
            case .jp?:
                // The character sets of the versions of ISO-2022-JP (ICU4C's jpCharsetMasks): version 1 adds JIS X 0212,
                // version 2 and up ISO-8859-7, GB 2312 and KS C 5601.
                loaded = ["Shift-JIS"]
                if pieces.version >= 2 { loaded.append("ISO8859_7") }
                if pieces.version >= 1 { loaded.append("jisx-212") }
                if pieces.version >= 2 { loaded += ["ibm-5478", "ksc_5601"] }
            case .kr?: loaded = [pieces.version == 1 ? "icu-internal-25546" : "ibm-949"]
            case .cn?: loaded = ["ibm-5478", "cns-11643-1992"] + (pieces.version >= 1 ? ["iso-ir-165"] : [])
            case nil: break
            }
        case let lmbcs where lmbcs.hasPrefix("LMBCS-"):
            loaded = ["lmb-excp", "ibm-850", "ibm-851", "windows-1255", "windows-1256", "windows-1251", "ibm-852", "windows-1254", "windows-874",
                      "windows-932", "windows-949", "windows-950", "windows-936"]
        default: break
        }
        return loaded.contains(where: isAmbiguous)
    }
}

// The parts of ICU4C's converter API that read the names (overnight T11: moved from the product Converters).
extension Converter {
    /// ucnv_getCCSID: the codepage of the static data, or else the number of the converter's IBM name ("ibm-5054").
    @usableFromInline
    package func ccsid(names: ConverterNames?) -> Int {
        if info.codepage != 0 { return info.codepage }
        guard let names, let standard = names.standardName(of: name, standard: "IBM"), let dash = standard.firstIndex(of: "-") else { return 0 }
        // atol: the digits after the dash, up to the first other character.
        return Int(standard[standard.index(after: dash)...].prefix { $0.isASCII && $0.isNumber }) ?? 0
    }

    /// ucnv_openCCSID: the converter of a codepage number, by the name "ibm-<number>" (platform 0, IBM) or
    /// "<number>" (any other platform).
    @usableFromInline
    package convenience init?(ccsid: Int, platform: Int = 0, names: ConverterNames, tables: ConverterTables? = nil) {
        self.init(named: (platform == 0 ? "ibm-" : "") + String(ccsid), names: names, tables: tables)
    }

    /// ucnv_compareNames: compares two names as the alias table does (letters without case, no other characters
    /// but digits, no leading zeros): less than 0, 0, or greater than 0.
    public static func compareNames(_ a: String, _ b: String) -> Int {
        let x = AliasTable.stripped(Array(a.utf8)), y = AliasTable.stripped(Array(b.utf8))
        for (p, q) in zip(x, y) where p != q { return Int(p) - Int(q) }
        return x.count - y.count
    }
}

extension Converter {
    /// ucnv_countAvailable and ucnv_getAvailableName: the converters of ICU4C's list of names that open, with their
    /// canonical names, in the order of the list.
    @usableFromInline
    package static func available(names: ConverterNames, tables: ConverterTables?) -> [String] {
        names.allNames.filter { Converter(named: $0, names: names, tables: tables) != nil }
    }
}

// Decision 221: the public API takes no data. Each function reaches the data inside, in the app's code (so that the data
// tool sees which kinds the app uses); the forms with the data are package (the tests, the data tool).
extension Converter {
    /// A converter by any name of it, with options, as ICU4C's ucnv_open: "windows-1252", "Shift_JIS", "utf8",
    /// "UnicodeBig", "UTF-16,version=1", "SCSU,locale=ja", "ibm-1047,swaplfnl" (ICU4C's option for EBCDIC with LF and
    /// NL the other way round). nil: no converter has the name, or the app's data does not have that converter (the
    /// data tool ships the converters whose names the code writes as literals, or those that icu-data.json lists).
    @_alwaysEmitIntoClient
    public convenience init?(named name: String) {
        guard let made = Converter(named: name, names: ConverterNames.table, tables: ConverterTables.table) else { return nil }
        self.init(made)
    }

    /// ucnv_openCCSID: the converter of a codepage number, by the name "ibm-<number>" (platform 0, IBM) or
    /// "<number>" (any other platform).
    @_alwaysEmitIntoClient
    public convenience init?(ccsid: Int, platform: Int = 0) {
        guard let made = Converter(ccsid: ccsid, platform: platform, names: ConverterNames.table, tables: ConverterTables.table) else { return nil }
        self.init(made)
    }

    /// ucnv_countAvailable and ucnv_getAvailableName: the canonical names of the converters that open, in the order of
    /// ICU4C's list of names.
    // The attribute on the getter, not on the property: on the property, a debug build keeps the getter in the library for
    // the property's descriptor, with its data symbols, and an executable without the data does not link (2026-12-07).
    public static var availableNames: [String] { @_alwaysEmitIntoClient get { available(names: ConverterNames.table, tables: ConverterTables.table) } }

    /// ucnv_getCCSID: the codepage of the converter, or else the number of its IBM name ("ibm-5054").
    public var ccsid: Int { @_alwaysEmitIntoClient get { ccsid(names: ConverterNames.table) } }

    /// The canonical name of the converter that a name opens (ucnv_io_getConverterName): "windows-1252" ->
    /// "ibm-5348_P100-1997". A name with "x-" before it is tried without it too. nil: no converter has the name.
    @_alwaysEmitIntoClient
    public static func canonicalName(of name: String) -> String? { ConverterNames.table.canonicalName(of: name) }

    /// True when the name is a name of more than one converter (ICU4C's U_AMBIGUOUS_ALIAS_WARNING); the name opens the
    /// converter of the standard listed first in ICU4C's list.
    @_alwaysEmitIntoClient
    public static func isAmbiguous(_ name: String) -> Bool { ConverterNames.table.isAmbiguous(name) }

    /// All names of the converter that a name opens, its canonical name first (ucnv_getAliases).
    @_alwaysEmitIntoClient
    public static func aliases(of name: String) -> [String] { ConverterNames.table.aliases(of: name) }

    /// The standards (ucnv_getStandard): "UTR22", "IBM", "WINDOWS", "JAVA", "IANA", "MIME", ..., and last "", the names
    /// that no standard lists.
    public static var standards: [String] { @_alwaysEmitIntoClient get { ConverterNames.table.standards } }

    /// The preferred name in a standard of the converter that a name opens (ucnv_getStandardName):
    /// ("ibm-5348_P100-1997", "MIME") -> "windows-1252". nil: the standard has no preferred name for it.
    @_alwaysEmitIntoClient
    public static func standardName(of name: String, standard: String) -> String? { ConverterNames.table.standardName(of: name, standard: standard) }

    /// All names in a standard of the converter that a name opens (ucnv_openStandardNames), the preferred one first.
    /// nil: the standard does not know the name.
    @_alwaysEmitIntoClient
    public static func standardNames(of name: String, standard: String) -> [String]? { ConverterNames.table.standardNames(of: name, standard: standard) }

    /// The canonical name of the converter that a name of a standard opens (ucnv_getCanonicalName): ("windows-1252",
    /// "MIME") -> "ibm-5348_P100-1997". nil: the standard does not have the name.
    @_alwaysEmitIntoClient
    public static func canonicalName(of name: String, standard: String) -> String? { ConverterNames.table.canonicalName(of: name, standard: standard) }
}
