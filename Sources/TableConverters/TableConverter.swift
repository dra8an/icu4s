// The converters with a mapping table (overnight T11: the product TableConverters): the MBCS converters, their fast
// paths for `Converter`, opening a converter by its name, and the way to the converters with states (the product
// StatefulConverters), which the app's data hands over through a hook when the app links that product.

import CData
@_exported import Converters
import Core

/// The fast paths and the machines of a table, for `Converter`.
/// A final class (the project's copy rule; overnight T18): made once with the converter.
final class MBCSPaths: ConverterTablePaths {
    let table: MBCSTable
    /// ICU4C's option for GB 18030 (a table whose name has "gb18030" or "GB18030"): its 4-byte sequences that are ranges
    /// of code points, and all code points but the surrogates in its set.
    let isGB18030: Bool

    init(table: MBCSTable, isGB18030: Bool) { (self.table, self.isGB18030) = (table, isGB18030) }

    func decodeMapped(_ bytes: [UInt8]) -> String? { table.decodeMapped(bytes) }

    func encodeMapped(_ text: String, useFallback: Bool) -> ([UInt8], Int)? { table.encodeMapped(text, useFallback: useFallback) }

    func fromUnicodeMachine(useFallback: Bool) -> @Sendable () -> any FromUnicodeMachine {
        let (table, gb18030) = (self.table, isGB18030)
        return { MBCSFromUnicode(table, gb18030: gb18030, useFallback: useFallback) }
    }

    /// `encode` on a table with no shift states: the plain characters by the fast path; a character of the BMP that the
    /// table and its extension do not have, with the callback `.substitute` and no substitute text, as the machine
    /// writes it (nothing for a default ignorable, else `substituteBytes`); each other character by the machine alone;
    /// from a character with which a sequence of the extension may start, the rest by the machine. nil: the text has no
    /// contiguous UTF-8.
    func encodeByCharacters(_ text: String, _ converter: Converter, _ start: [UInt8], _ end: Int) throws(ConversionError) -> [UInt8]? {
        var conversion: FromUnicodeConversion? = nil   // made for the first character that needs the machine
        var out = BytesOutput(keepsOffsets: false)
        out.bytes = start
        out.bytes.reserveCapacity(text.utf8.count)
        let ext = table.ext.map { ExtensionTable(cx: $0) }
        var substitutes = false
        if case .substitute = converter.fromUnicodeCallback, converter.substituteText == nil { substitutes = true }
        // The machine of GB 18030 writes its ranges of code points where the table has nothing.
        if isGB18030 { substitutes = false }
        let failure: ConversionError?? = text.utf8.withContiguousStorageIfAvailable { bytes -> ConversionError? in
            var i = end
            while i < bytes.count {
                let (c, length) = decodeValidUTF8(bytes, i)
                if let ext, ext.startsSequences(c) {
                    var machine = conversion ?? converter.fromUnicode()
                    machine.reset()
                    let rest = utf16Units(of: String(decoding: UnsafeBufferPointer(rebasing: bytes[i...]), as: UTF8.self))
                    return machine.convert(rest, flush: true, into: &out).error
                }
                // simpleBytes had nothing for it (that stopped encodeMapped): unassigned unless the extension maps it.
                let match = c < 0x10000 && substitutes ? ext.map { $0.matchFromU(firstCP: c, pre: [], src: [], useFallback: converter.useFallback, flush: true).0 } ?? 0 : 2
                if match < 2 {
                    if !isDefaultIgnorable(c) {
                        out.bytes += table.substituteBytes(subChar: converter.substitute, subChar1: converter.substitute1, firstUnit: UInt16(c), useSubChar1: match == 1)
                    }
                } else {
                    if conversion == nil { conversion = converter.fromUnicode() }
                    conversion!.reset()
                    let units: [UInt16] = c < 0x10000 ? [UInt16(c)] : [UInt16(0xD7C0 + (c >> 10)), UInt16(0xDC00 | (c & 0x3FF))]
                    if let error = conversion!.convert(units, flush: true, into: &out).error { return error }
                }
                i = table.encodeMapped(bytes, from: i + length, useFallback: converter.useFallback, into: &out.bytes)
            }
            return nil
        }
        guard let failure else { return nil }
        if let error = failure { throw error }
        return out.bytes
    }
}

extension Converter {
    /// A converter with a mapping table.
    package convenience init(table: MBCSTable, name: String) {
        let paths = MBCSPaths(table: table, isGB18030: name.contains("gb18030") || name.contains("GB18030"))
        let unicodeSet: @Sendable (UnicodeSetKind) -> ConverterUnicodeSet
        // The option for GB 18030 (ucnv_MBCSGetUnicodeSet): all but the surrogates.
        if paths.isGB18030 {
            unicodeSet = { _ in ConverterUnicodeSet(ranges: Converter.noSurrogates, strings: []) }
        } else {
            unicodeSet = { kind in
                var builder = UnicodeSetBuilder()
                table.addUnicodeSet(&builder, kind)
                return builder.set
            }
        }
        let gb18030 = paths.isGB18030
        self.init(name: name, table: paths, info: ConverterInfo(table: table), substitute: table.subChar, substitute1: table.subChar1,
                  unicodeSet: unicodeSet, to: { MBCSToUnicode(table, gb18030: gb18030) }, from: paths.fromUnicodeMachine(useFallback: false))
    }
}

extension ConverterTables: @unchecked @retroactive Sendable {}

extension ConverterTables {
    /// A converter with a mapping table, by ICU4C's name of it ("ibm-1252_P100-2000"). nil: the data does not have it.
    @usableFromInline
    package func converter(named name: String) -> Converter? { converter(named: name, swapLFNL: false) }

    /// With `swapLFNL`: ICU4C's option swaplfnl, for EBCDIC with LF and NL the other way round; the name of the
    /// converter then ends with ",swaplfnl". On a table where it does not apply, the option is left out, as in ICU4C.
    @usableFromInline
    package func converter(named name: String, swapLFNL: Bool) -> Converter? {
        let data = rawTable(named:)
        // The converters with states, which read the tables of other converters, and the algorithmic ones with states
        // (UTF-7, SCSU, BOCU-1, ...): the product StatefulConverters, through the hook of the app's data.
        if StatefulConverterNames.isStateful(name) { return statefulConverter(named: name) }
        guard let bytes = data(name), let table = MBCSTable(bytes, base: data) else { return nil }
        if swapLFNL && table.swapLFNL() { return Converter(table: table, name: name + ",swaplfnl") }
        return Converter(table: table, name: name)
    }
}

extension ConverterTables {
    /// The bytes of the table of a converter by its canonical name; nil when the data does not have it.
    package func rawTable(named name: String) -> RawBytes? {
        let reader = TableReader(table: self.table, locales: self.locales, kind: 15, name: "converters")
        let root = LocaleStart(table: reader, kind: "converters", identifier: "und").start
        let value = TableReader.fnv1a(name)
        let key = Int((value ^ (value >> 28)) & 0xFFF_FFFF)
        guard let found = reader.find(from: root, key: key) else { return nil }
        return RawBytes(base: reader.largeValue(found.reference).baseAddress!)
    }

    /// A converter with states by its name, from the product StatefulConverters (nil when the app does not link it).
    func statefulConverter(named name: String) -> Converter? { Converter.stateful(named: name, tables: self) }
}

/// The names of ICU4C for the byte order of the platform (little-endian on all platforms of Apple): the converter that
/// each opens. The data tool keeps them when it cuts the alias table (overnight T15).
package func converterForByteOrder(_ name: String) -> String? {
    switch name {
    case "UTF16_PlatformEndian": "UTF-16LE"
    case "UTF16_OppositeEndian": "UTF-16BE"
    case "UTF32_PlatformEndian": "UTF-32LE"
    case "UTF32_OppositeEndian": "UTF-32BE"
    default: nil
    }
}

/// The names of the converters with states, which the product StatefulConverters has (overnight T11).
package enum StatefulConverterNames {
    /// The algorithmic converters with states: UTF-7, IMAP, BOCU-1, SCSU.
    package static let algorithmic: Set<String> = ["UTF-7", "UTF-7,version=1", "IMAP-mailbox-name", "BOCU-1", "SCSU", "SCSU,locale=ja"]

    /// True for a name (with options) of a converter with states.
    package static func isStateful(_ name: String) -> Bool {
        name.hasPrefix("ISO_2022,") || name.hasPrefix("ISCII,") || name.hasPrefix("LMBCS-") || name == "x11-compound-text" || name == "HZ"
            || algorithmic.contains(name)
    }
}

extension Converter {
    /// A converter with states by its name (with options), through the hook of the app's data: nil when the app does
    /// not link the product StatefulConverters, or it has no converter of that name. `tables`: the data's converters,
    /// which ISO-2022, HZ, LMBCS and compound text read.
    package static func stateful(named name: String, tables: ConverterTables?) -> Converter? {
        guard let open = icu4s_stateful_converters_hook() else { return nil }
        var result: Converter? = nil
        let found = name.withCString { cName in
            withUnsafeMutablePointer(to: &result) { open(cName, tables?.table, tables?.locales, $0) }
        }
        return found != 0 ? result : nil
    }
}

extension Converter {
    /// A converter with a mapping table from the bytes of its table in memory, which must stay (ICU4C's test
    /// converters, for the ported tests). `base`: the bytes of another table, for an extension-only one.
    package static func fromTable(_ data: UnsafeRawPointer, name: String, base: @escaping (String) -> UnsafeRawPointer?) -> Converter? {
        guard let table = MBCSTable(RawBytes(base: data), base: { base($0).map { RawBytes(base: $0) } }) else { return nil }
        return Converter(table: table, name: name)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension Converter {
    /// A converter with a mapping table, by ICU4C's name of it ("ibm-1252_P100-2000"). nil: the data does not have it.
    @_alwaysEmitIntoClient
    public convenience init?(named name: String) {
        guard let made = ConverterTables.table.converter(named: name) else { return nil }
        self.init(made)
    }

    /// With `swapLFNL`: ICU4C's option swaplfnl, for EBCDIC with LF and NL the other way round; the name of the
    /// converter then ends with ",swaplfnl". On a table where it does not apply, the option is left out, as in ICU4C.
    @_alwaysEmitIntoClient
    public convenience init?(named name: String, swapLFNL: Bool) {
        guard let made = ConverterTables.table.converter(named: name, swapLFNL: swapLFNL) else { return nil }
        self.init(made)
    }
}

extension Converter {
    /// The mapping table of a converter with one (for the tests); nil for the others.
    package var mbcs: MBCSTable? { (table as? MBCSPaths)?.table }
}

extension ConverterInfo {
    /// From the static data of a table, with ucnv_MBCSGetType and the size that ucnv_MBCSOpen works out.
    convenience init(table: MBCSTable) {
        let staticType = table.staticType
        let type: ConverterType
        if staticType == 2 {
            type = table.countStates == 1 ? .sbcs : table.outputType == MBCS.output2SISO ? .ebcdicStateful
                : table.minBytes == 2 && table.maxBytes == 2 ? .dbcs : .mbcs
        } else {
            type = ConverterType(rawValue: staticType) ?? .mbcs
        }
        var maxCharSize = table.maxBytes
        if table.outputType == MBCS.output2SISO { maxCharSize = 3 }
        if let ext = table.ext {
            var extMax = ExtensionTable(cx: ext).index(17) & 0xff
            if table.outputType == MBCS.output2SISO { extMax += 1 }
            maxCharSize = max(maxCharSize, extMax)
        }
        self.init(type: type, minCharSize: table.minBytes, maxCharSize: maxCharSize, codepage: table.codepage, platform: table.platform,
                  starters: (0..<256).map { table.stateTable[table.dbcsOnlyState * 256 + $0] & 0x80000000 == 0 })
    }
}
