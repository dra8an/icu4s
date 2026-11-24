// What a converter is (ICU4C: ucnv_getType, ucnv_getMinCharSize, ucnv_getMaxCharSize, ucnv_getCCSID,
// ucnv_getPlatform, ucnv_isFixedWidth, ucnv_isAmbiguous, ucnv_getStarters). For the converters with a table it comes
// from the table's static data; for the others, from ICU4C's static data of each converter.

import Core

/// ICU4C's UConverterType, with its numbers.
public enum ConverterType: Int, Sendable {
    /// A single-byte charset with a table (UCNV_SBCS): windows-1252, ISO-8859-5.
    case sbcs = 0
    /// A double-byte charset with a table (UCNV_DBCS).
    case dbcs
    /// A multi-byte charset with a table (UCNV_MBCS): Shift_JIS, GB18030, EUC-KR.
    case mbcs
    /// ISO-8859-1 (UCNV_LATIN_1).
    case latin1
    /// UTF-8 (UCNV_UTF8).
    case utf8
    /// UTF-16BE (UCNV_UTF16_BigEndian).
    case utf16BigEndian
    /// UTF-16LE (UCNV_UTF16_LittleEndian).
    case utf16LittleEndian
    /// UTF-32BE (UCNV_UTF32_BigEndian).
    case utf32BigEndian
    /// UTF-32LE (UCNV_UTF32_LittleEndian).
    case utf32LittleEndian
    /// An EBCDIC charset that switches between single and double bytes with shift codes (UCNV_EBCDIC_STATEFUL).
    case ebcdicStateful
    /// ISO-2022: ISO-2022-JP, -KR, -CN (UCNV_ISO_2022).
    case iso2022
    /// Lotus LMBCS, group 1 (UCNV_LMBCS_1).
    case lmbcs1
    /// Lotus LMBCS, group 2 (UCNV_LMBCS_2).
    case lmbcs2
    /// Lotus LMBCS, group 3 (UCNV_LMBCS_3).
    case lmbcs3
    /// Lotus LMBCS, group 4 (UCNV_LMBCS_4).
    case lmbcs4
    /// Lotus LMBCS, group 5 (UCNV_LMBCS_5).
    case lmbcs5
    /// Lotus LMBCS, group 6 (UCNV_LMBCS_6).
    case lmbcs6
    /// Lotus LMBCS, group 8 (UCNV_LMBCS_8).
    case lmbcs8
    /// Lotus LMBCS, group 11 (UCNV_LMBCS_11).
    case lmbcs11
    /// Lotus LMBCS, group 16 (UCNV_LMBCS_16).
    case lmbcs16
    /// Lotus LMBCS, group 17 (UCNV_LMBCS_17).
    case lmbcs17
    /// Lotus LMBCS, group 18 (UCNV_LMBCS_18).
    case lmbcs18
    /// Lotus LMBCS, group 19 (UCNV_LMBCS_19).
    case lmbcs19
    /// HZ, a 7-bit form of GB2312 (UCNV_HZ).
    case hz
    /// SCSU, the Standard Compression Scheme for Unicode (UCNV_SCSU).
    case scsu
    /// ISCII, the Indian scripts (UCNV_ISCII).
    case iscii
    /// US-ASCII (UCNV_US_ASCII).
    case usASCII
    /// UTF-7 (UCNV_UTF7).
    case utf7
    /// BOCU-1, the Binary Ordered Compression for Unicode (UCNV_BOCU1).
    case bocu1
    /// UTF-16 with a byte order mark (UCNV_UTF16).
    case utf16
    /// UTF-32 with a byte order mark (UCNV_UTF32).
    case utf32
    /// CESU-8 (UCNV_CESU8).
    case cesu8
    /// The modified UTF-7 of IMAP mailbox names (UCNV_IMAP_MAILBOX).
    case imapMailbox
    /// X11 Compound Text (UCNV_COMPOUND_TEXT).
    case compoundText
}

/// The static data of a converter that these functions read.
struct ConverterInfo: Sendable {
    var type: ConverterType
    var minCharSize: Int, maxCharSize: Int
    /// The codepage of the static data; 0: none (then ICU4C takes the number of the converter's IBM name).
    var codepage: Int
    /// 0: IBM, -1: unknown (UConverterPlatform).
    var platform: Int
    /// The lead bytes of a converter with a table (ucnv_getStarters); nil: the converter has none to give.
    var starters: [Bool]? = nil

    /// ICU4C's static data of the converters with no table, by their base name.
    static let fixed: [String: ConverterInfo] = [
        "UTF-8": .init(type: .utf8, minCharSize: 1, maxCharSize: 3, codepage: 1208, platform: 0),
        "CESU-8": .init(type: .cesu8, minCharSize: 1, maxCharSize: 3, codepage: 9400, platform: -1),
        "ISO-8859-1": .init(type: .latin1, minCharSize: 1, maxCharSize: 1, codepage: 819, platform: 0),
        "US-ASCII": .init(type: .usASCII, minCharSize: 1, maxCharSize: 1, codepage: 367, platform: 0),
        "UTF-16": .init(type: .utf16, minCharSize: 2, maxCharSize: 2, codepage: 1204, platform: 0),
        "UTF-16BE": .init(type: .utf16BigEndian, minCharSize: 2, maxCharSize: 2, codepage: 1200, platform: 0),
        "UTF-16LE": .init(type: .utf16LittleEndian, minCharSize: 2, maxCharSize: 2, codepage: 1202, platform: 0),
        "UTF-32": .init(type: .utf32, minCharSize: 4, maxCharSize: 4, codepage: 1236, platform: 0),
        "UTF-32BE": .init(type: .utf32BigEndian, minCharSize: 4, maxCharSize: 4, codepage: 1232, platform: 0),
        "UTF-32LE": .init(type: .utf32LittleEndian, minCharSize: 4, maxCharSize: 4, codepage: 1234, platform: 0),
        "UTF-7": .init(type: .utf7, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0),
        "IMAP-mailbox-name": .init(type: .imapMailbox, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0),
        "BOCU-1": .init(type: .bocu1, minCharSize: 1, maxCharSize: 4, codepage: 1214, platform: 0),
        "SCSU": .init(type: .scsu, minCharSize: 1, maxCharSize: 3, codepage: 1212, platform: 0),
        "HZ": .init(type: .hz, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0),
        "ISCII": .init(type: .iscii, minCharSize: 1, maxCharSize: 4, codepage: 0, platform: 0),
        "x11-compound-text": .init(type: .compoundText, minCharSize: 1, maxCharSize: 6, codepage: 0, platform: 0),
    ]

    /// The static data of a converter with no table, by its name (with options).
    static func fixed(named name: String) -> ConverterInfo? {
        let base = String(name.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false)[0])
        if let info = fixed[base] { return info }
        if base == "ISO_2022" {
            return ConverterInfo(type: .iso2022, minCharSize: 1, maxCharSize: name.contains("locale=ja") ? 6 : 8, codepage: 0, platform: 0)
        }
        if base.hasPrefix("LMBCS-"), let group = Int(base.dropFirst(6)) {
            let types: [Int: ConverterType] = [1: .lmbcs1, 2: .lmbcs2, 3: .lmbcs3, 4: .lmbcs4, 5: .lmbcs5, 6: .lmbcs6, 8: .lmbcs8, 11: .lmbcs11,
                                                  16: .lmbcs16, 17: .lmbcs17, 18: .lmbcs18, 19: .lmbcs19]
            return types[group].map { ConverterInfo(type: $0, minCharSize: 1, maxCharSize: 3, codepage: 0, platform: 0) }
        }
        return nil
    }

    /// From the static data of a table, with ucnv_MBCSGetType and the size that ucnv_MBCSOpen works out.
    init(table: MBCSTable) {
        let staticType = table.staticType
        if staticType == 2 {
            type = table.countStates == 1 ? .sbcs : table.outputType == MBCS.output2SISO ? .ebcdicStateful
                : table.minBytes == 2 && table.maxBytes == 2 ? .dbcs : .mbcs
        } else {
            type = ConverterType(rawValue: staticType) ?? .mbcs
        }
        minCharSize = table.minBytes
        maxCharSize = table.maxBytes
        if table.outputType == MBCS.output2SISO { maxCharSize = 3 }
        if let ext = table.ext {
            var extMax = ExtensionTable(cx: ext).index(17) & 0xff
            if table.outputType == MBCS.output2SISO { extMax += 1 }
            maxCharSize = max(maxCharSize, extMax)
        }
        codepage = table.codepage
        platform = table.platform
        starters = (0..<256).map { table.stateTable[table.dbcsOnlyState * 256 + $0] & 0x80000000 == 0 }
    }

    init(type: ConverterType, minCharSize: Int, maxCharSize: Int, codepage: Int, platform: Int) {
        (self.type, self.minCharSize, self.maxCharSize, self.codepage, self.platform) = (type, minCharSize, maxCharSize, codepage, platform)
    }
}

extension Converter {
    /// ucnv_getType.
    public var type: ConverterType { info.type }
    /// ucnv_getMinCharSize: the fewest bytes of a character.
    public var minCharSize: Int { info.minCharSize }
    /// ucnv_getMaxCharSize: the most bytes that one UTF-16 code unit can become.
    public var maxCharSize: Int { info.maxCharSize }
    /// ucnv_getPlatform: 0 IBM, -1 unknown.
    public var platform: Int { info.platform }
    /// ucnv_isFixedWidth.
    public var isFixedWidth: Bool { [.sbcs, .dbcs, .utf32BigEndian, .utf32LittleEndian, .utf32, .usASCII].contains(info.type) }
    /// ucnv_getStarters: for each byte, whether it starts a character of more than one byte; nil for a converter
    /// with no table (ICU4C: U_ILLEGAL_ARGUMENT_ERROR).
    public var starters: [Bool]? { info.starters }

    /// ucnv_getCCSID: the codepage of the static data, or else the number of the converter's IBM name ("ibm-5054").
    public func ccsid(names: ConverterNames?) -> Int {
        if info.codepage != 0 { return info.codepage }
        guard let names, let standard = names.standardName(of: name, standard: "IBM"), let dash = standard.firstIndex(of: "-") else { return 0 }
        // atol: the digits after the dash, up to the first other character.
        return Int(standard[standard.index(after: dash)...].prefix { $0.isASCII && $0.isNumber }) ?? 0
    }

    /// ucnv_openCCSID: the converter of a codepage number, by the name "ibm-<number>" (platform 0, IBM) or
    /// "<number>" (any other platform).
    public init?(ccsid: Int, platform: Int = 0, names: ConverterNames, tables: ConverterTables? = nil) {
        self.init(named: (platform == 0 ? "ibm-" : "") + String(ccsid), names: names, tables: tables)
    }

    /// ucnv_setSubstChars: sets the substitution bytes, if there are at least minCharSize and at most maxCharSize of
    /// them (else ICU4C gives U_ILLEGAL_ARGUMENT_ERROR, here false, and nothing changes). A substitution text is
    /// cleared.
    @discardableResult
    public mutating func setSubstituteChars(_ bytes: [UInt8]) -> Bool {
        guard (minCharSize...maxCharSize).contains(bytes.count) else { return false }
        substitute = bytes
        substituteText = nil
        return true
    }

    /// ucnv_setSubstString: sets the substitution as a text. It must convert with no error, to at most 32 bytes (else
    /// false, and nothing changes). A stateful converter (ISO-2022, HZ, EBCDIC_STATEFUL) keeps the text and converts
    /// it at each substitution; any other keeps the bytes, which substituteChars then gives.
    @discardableResult
    public mutating func setSubstituteString(_ text: String) -> Bool {
        var stopping = self
        stopping.fromUnicodeCallback = .stop
        guard let bytes = try? stopping.encodeUnits(Array(text.utf16)), bytes.count <= 32 else { return false }
        if [.iso2022, .hz, .ebcdicStateful].contains(type) {
            substituteText = text
        } else {
            substitute = bytes
            substituteText = nil
        }
        return true
    }

    /// ucnv_compareNames: compares two names as the alias table does (letters without case, no other characters
    /// but digits, no leading zeros): less than 0, 0, or greater than 0.
    public static func compareNames(_ a: String, _ b: String) -> Int {
        let x = AliasTable.stripped(Array(a.utf8)), y = AliasTable.stripped(Array(b.utf8))
        for (p, q) in zip(x, y) where p != q { return Int(p) - Int(q) }
        return x.count - y.count
    }

    /// ucnv_getSubstChars: the substitution bytes; none while a substitution text is set (SCSU has one from the start).
    public var substituteChars: [UInt8] { substituteText == nil ? substitute : [] }

    /// ucnv_isAmbiguous: a converter whose backslash is a currency sign (yen or won), by ICU4C's list.
    public var isAmbiguous: Bool { Converter.ambiguous[name] != nil }

    /// ICU4C's ambiguousConverters: the name, and the character that 0x5C is.
    static let ambiguous: [String: UInt16] = ["ibm-897_P100-1995": 0xa5, "ibm-942_P120-1999": 0xa5, "ibm-943_P130-1999": 0xa5, "ibm-946_P100-1995": 0xa5,
                                              "ibm-33722_P120-1999": 0xa5, "ibm-1041_P100-1995": 0xa5, "ibm-944_P100-1995": 0x20a9,
                                              "ibm-949_P110-1999": 0x20a9, "ibm-1363_P110-1997": 0x20a9, "ISO_2022,locale=ko,version=0": 0x20a9,
                                              "ibm-1088_P100-1995": 0x20a9]

    /// ucnv_fixFileSeparator: in a text from an ambiguous converter, its currency sign becomes a backslash again.
    public func fixFileSeparator(_ text: inout [UInt16]) {
        guard let sign = Converter.ambiguous[name] else { return }
        for i in text.indices where text[i] == sign { text[i] = 0x5c }
    }
}

extension Converter {
    /// ucnv_countAvailable and ucnv_getAvailableName: the converters of ICU4C's list of names that open, with their
    /// canonical names, in the order of the list.
    public static func available(names: ConverterNames, tables: ConverterTables?) -> [String] {
        names.allNames.filter { Converter(named: $0, names: names, tables: tables) != nil }
    }
}

extension Converter {
    /// ucnv_detectUnicodeSignature: the name of the Unicode form whose byte order mark (signature) starts the bytes,
    /// and the length of the mark; nil for none. As in ICU4C, "UTF-EBCDIC" is a name with no converter.
    public static func detectUnicodeSignature(_ bytes: [UInt8]) -> (name: String, length: Int)? {
        var start: [UInt8] = [0xA5, 0xA5, 0xA5, 0xA5, 0xA5]
        for i in 0..<min(bytes.count, 5) { start[i] = bytes[i] }
        switch (start[0], start[1], start[2], start[3], start[4]) {
        case (0xFE, 0xFF, _, _, _): return ("UTF-16BE", 2)
        case (0xFF, 0xFE, 0x00, 0x00, _): return ("UTF-32LE", 4)
        case (0xFF, 0xFE, _, _, _): return ("UTF-16LE", 2)
        case (0xEF, 0xBB, 0xBF, _, _): return ("UTF-8", 3)
        case (0x00, 0x00, 0xFE, 0xFF, _): return ("UTF-32BE", 4)
        case (0x0E, 0xFE, 0xFF, _, _): return ("SCSU", 3)
        case (0xFB, 0xEE, 0x28, _, _): return ("BOCU-1", 3)
        case (0x2B, 0x2F, 0x76, 0x38, 0x2D): return ("UTF-7", 5)
        case (0x2B, 0x2F, 0x76, 0x38, _), (0x2B, 0x2F, 0x76, 0x39, _), (0x2B, 0x2F, 0x76, 0x2B, _), (0x2B, 0x2F, 0x76, 0x2F, _): return ("UTF-7", 4)
        case (0xDD, 0x73, 0x66, 0x73, _): return ("UTF-EBCDIC", 4)
        default: return nil
        }
    }
}

