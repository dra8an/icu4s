// The converters with states (overnight T11: the product StatefulConverters): ISO-2022, HZ, ISCII, LMBCS, compound text,
// SCSU, BOCU-1, UTF-7 and IMAP. Their constants (`Converter.utf7`, ...) are here; opening one by its name goes through
// the product TableConverters, which reaches this product through a hook that the app's data defines.

import CData
@_exported import Converters
import Core
import TableConverters

extension Converter {
    /// UTF-7. It writes the optional signs of RFC 2152 ("!", "#", ...) as themselves.
    public static let utf7 = Converter("UTF-7", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 0) })
    /// UTF-7 that writes the optional signs in base64, as mail headers need it.
    public static let utf7Restricted = Converter("UTF-7,version=1", substitute: [0x3F], to: { UTF7ToUnicode() }, from: { UTF7FromUnicode(version: 1) })

    /// The names of mailboxes in IMAP (RFC 2060): a stricter UTF-7.
    public static let imapMailboxName = Converter("IMAP-mailbox-name", substitute: [0x3F], to: { IMAPToUnicode() }, from: { IMAPFromUnicode() })

    /// BOCU-1: a compact form of Unicode whose bytes sort as the code points do.
    public static let bocu1 = Converter("BOCU-1", substitute: [0x1A], to: { BOCU1ToUnicode() }, from: { BOCU1FromUnicode() })

    /// SCSU, the Standard Compression Scheme for Unicode. Its substitution is U+FFFD, as a text.
    public static let scsu = Converter("SCSU", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                          to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: false) })
    /// SCSU that keeps the windows that Japanese text needs for longer.
    public static let scsuJapanese = Converter("SCSU,locale=ja", substitute: [0x0E, 0xFF, 0xFD], substituteText: "\u{FFFD}",
                                                  to: { SCSUToUnicode() }, from: { SCSUFromUnicode(japanese: true) })

    /// The algorithmic converters with states (they need no data).
    package static let statefulAlgorithmic: [Converter] = [.utf7, .utf7Restricted, .imapMailboxName, .bocu1, .scsu, .scsuJapanese]
}

extension ConverterTables {
    /// A converter with states that reads the tables of other converters, by its name with options.
    func statefulTableConverter(named name: String) -> Converter? {
        let data = rawTable(named:)
        // The converters with states, which read the tables of other converters.
        if name.hasPrefix("ISO_2022,") {
            var pieces = ConverterNamePieces()
            guard pieces.parse(name) == "ISO_2022", let kind = ISO2022Setup.kind(locale: pieces.locale, version: pieces.version) else { return nil }
            // As ICU4C: ISO-2022-KR has versions 0 and 1, and any other version but 1 is 0.
            let version = kind == .kr && pieces.version != 1 ? 0 : pieces.version
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in ISO2022Setup.tableNames(kind, version) {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let locale = kind == .jp ? "ja" : kind == .kr ? "ko" : "zh"
            let korean = kind == .kr ? tables[0] : nil
            let setup = ISO2022Setup(kind: kind, version: version, name: "ISO_2022,locale=\(locale),version=\(version)", tables: CharsetTables(tables), korean: korean)
            let substitute = kind == .kr && version == 1 ? korean!.subChar : [0x1A]
            var converter = Converter(setup.name, substitute: substitute, ranges: [], to: { ISO2022ToUnicode(setup) },
                                         from: { ISO2022FromUnicode(setup, useFallback: false) })
            converter.fromUnicodeWithFallback = { ISO2022FromUnicode(setup, useFallback: $0) }
            converter.unicodeSetMaker = { setup.unicodeSet($0) }
            return converter
        }
        if name == "x11-compound-text" {
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in CompoundText.tableNames {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let sets = tables
            var converter = Converter(name, substitute: [0xEF], ranges: [], to: { CompoundTextToUnicode(sets) },
                                         from: { CompoundTextFromUnicode(sets, useFallback: false) })
            converter.fromUnicodeWithFallback = { CompoundTextFromUnicode(sets, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.compoundText(sets, $0) }
            return converter
        }
        if name.hasPrefix("ISCII,") {
            var pieces = ConverterNamePieces()
            guard pieces.parse(name) == "ISCII" else { return nil }
            return Converter.iscii(version: pieces.version)
        }
        if name.hasPrefix("LMBCS-") {
            var pieces = ConverterNamePieces()
            guard let base = pieces.parse(name), let group = Int(base.dropFirst(6)), LMBCS.optGroups.contains(group) else { return nil }
            var tables: [Int: MBCSTable] = [:]
            for (number, tableName) in LMBCS.tableNames {
                guard let tableData = data(tableName), let table = MBCSTable(tableData, base: data) else { return nil }
                tables[number] = table
            }
            let setup = LMBCSSetup(optGroup: group, localeGroup: LMBCS.group(ofLocale: pieces.locale), tables: tables)
            return Converter(base, substitute: [0x3F], to: { LMBCSToUnicode(setup) }, from: { LMBCSFromUnicode(setup) })
        }
        if name == "HZ" {
            guard let gbData = data("windows-936-2000"), let gb = MBCSTable(gbData, base: data) else { return nil }
            var converter = Converter("HZ", substitute: [0x1A], ranges: [], to: { HZToUnicode(gb) }, from: { HZFromUnicode(gb, useFallback: false) })
            converter.fromUnicodeWithFallback = { HZFromUnicode(gb, useFallback: $0) }
            converter.unicodeSetMaker = { StatefulSets.hz(gb, $0) }
            return converter
        }
        return nil
    }
}

/// The opener of the converters with states, which the hook of the app's data hands to the product TableConverters:
/// the converter of the name (with options) into `out` (a `Converter?`), and 1; 0 when there is none of that name.
@_cdecl("icu4s_stateful_converter")
@_spi(DataHooks) public func icu4sStatefulConverter(_ name: UnsafePointer<CChar>, _ table: UnsafePointer<UInt8>?, _ locales: UnsafePointer<UInt8>?,
                                                    _ out: UnsafeMutableRawPointer) -> Int32 {
    let name = String(cString: name)
    var converter = Converter.statefulAlgorithmic.first { $0.name == name }
    if converter == nil, name.hasPrefix("ISCII,") {
        var pieces = ConverterNamePieces()
        if pieces.parse(name) == "ISCII" { converter = Converter.iscii(version: pieces.version) }
    }
    if converter == nil, let table, let locales {
        converter = ConverterTables(table: table, locales: locales).statefulTableConverter(named: name)
    }
    guard let converter else { return 0 }
    out.assumingMemoryBound(to: Converter?.self).pointee = converter
    return 1
}
