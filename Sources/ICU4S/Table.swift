// The part that every kind of text shares: the reader of the list of locales, the reader of a
// table, and the start of a lookup in a locale.
//
// This module names no data. The list and a table come in through a value such as
// `ICUDisplayNames.regions` or `ICUDateNames.table`, which the C data header declares.

@_exported import CICU4SData

extension ICULocale: @unchecked @retroactive Sendable {}

/// A reader of bytes in place. All numbers are little-endian.
struct Bytes: @unchecked Sendable {
    let base: UnsafeRawPointer

    func u8(_ offset: Int) -> Int { Int(base.load(fromByteOffset: offset, as: UInt8.self)) }
    func u16(_ offset: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt16.self))) }
    func u32(_ offset: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }
}

/// The list of the locales of a data set, in format 3 (see tools/tables.py). Every table of the data set shares it.
struct LocaleList: Sendable {
    let bytes: Bytes

    init(_ pointer: UnsafePointer<UInt8>) { bytes = Bytes(base: UnsafeRawPointer(pointer)) }

    var isValid: Bool { bytes.u32(0) == 0x4C53_3449 && bytes.u16(4) == 3 }   // "I4SL", format 3
    var count: Int { bytes.u32(12) }
    /// A number that each table of the same data set carries too.
    var stamp: Int { bytes.u32(16) }
    private var records: Int { bytes.u32(20) }
    private var identifiers: Int { bytes.u32(24) }

    func identifier(_ locale: Int) -> UnsafeRawBufferPointer {
        let start = identifiers + bytes.u16(records + 4 * locale)
        return UnsafeRawBufferPointer(start: bytes.base + start + 1, count: bytes.u8(start))
    }

    func name(_ locale: Int) -> String { String(decoding: identifier(locale), as: UTF8.self) }

    func parent(_ locale: Int) -> Int? { let value = bytes.u16(records + 4 * locale + 2); return value == 0xFFFF ? nil : value }

    /// The index of a locale, by a binary search on the bytes of its identifier.
    func locale(_ wanted: String.UTF8View) -> Int? {
        var low = 0, high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = identifier(middle)
            if candidate.elementsEqual(wanted) { return middle }
            if candidate.lexicographicallyPrecedes(wanted) { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

/// A reader of one table in format 3 (see tools/tables.py).
struct TableReader: Sendable {
    let bytes: Bytes
    let locales: LocaleList

    /// Stops when the bytes are not a table of this kind, or when the table and the list are of 2 different data sets.
    init(table: UnsafePointer<UInt8>, locales list: UnsafePointer<UInt8>, kind: Int, name: String) {
        bytes = Bytes(base: UnsafeRawPointer(table))
        locales = LocaleList(list)
        precondition(locales.isValid, "the list of locales of the data has an unknown format")
        precondition(bytes.u32(0) == 0x4B53_3449 && bytes.u16(4) == 3 && bytes.u16(6) == kind, "the data table \(name) has an unknown format")
        precondition(bytes.u32(12) == locales.stamp, "the data table \(name) and the list of locales are of 2 different data sets")
    }

    private var localeCount: Int { bytes.u32(16) }
    private var indexes: Int { bytes.u32(24) }
    private var firsts: Int { bytes.u32(28) }
    private var keys: Int { bytes.u32(32) }
    private var references: Int { bytes.u32(36) }
    private var pool: Int { bytes.u32(40) }
    private var keySize: Int { bytes.u32(48) }
    /// The offset of the section of the kind, or 0.
    var section: Int { bytes.u32(52) }
    private var notComplete: Int { bytes.u32(60) }

    func string(_ reference: Int) -> String {
        let start = pool + reference
        return String(decoding: UnsafeRawBufferPointer(start: bytes.base + start + 2, count: bytes.u16(start)), as: UTF8.self)
    }

    /// The entries of a locale, or nil when the locale has none in this table.
    func entries(_ locale: Int) -> Range<Int>? {
        var low = 0, high = localeCount - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = bytes.u16(indexes + 2 * middle)
            if candidate == locale { return bytes.u32(firsts + 4 * middle)..<bytes.u32(firsts + 4 * middle + 4) }
            if candidate < locale { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    /// True when a cut removed a part of the data that this locale has in this kind.
    func isNotComplete(_ locale: Int) -> Bool {
        notComplete != 0 && bytes.u8(notComplete + locale / 8) >> (locale % 8) & 1 == 1
    }

    func key(_ entry: Int) -> Int { keySize == 2 ? bytes.u16(keys + 2 * entry) : bytes.u32(keys + 4 * entry) }

    /// The first entry of a range with a key that is not below the wanted key.
    func lowerBound(_ range: Range<Int>, key wanted: Int) -> Int {
        var low = range.lowerBound, high = range.upperBound
        while low < high {
            let middle = (low + high) / 2
            if key(middle) < wanted { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// The text reference of a key in the own entries of one locale.
    func reference(locale: Int, key wanted: Int) -> Int? {
        guard let range = entries(locale) else { return nil }
        let entry = lowerBound(range, key: wanted)
        guard entry < range.upperBound, key(entry) == wanted else { return nil }
        return bytes.u32(references + 4 * entry)
    }

    /// The text of a key in a locale or its parents, and the locale that has it.
    func find(from start: Int?, key: Int) -> (reference: Int, locale: Int)? {
        var step = start
        while let current = step {
            if let reference = reference(locale: current, key: key) { return (reference, current) }
            step = locales.parent(current)
        }
        return nil
    }
}

/// Where the lookups of one locale identifier start in one table.
struct LocaleStart: Sendable {
    /// The index of the locale that a lookup starts from.
    let start: Int?
    /// The locale that the caller asked for, in canonical form.
    let requested: String
    /// The locale of the data that the texts start from. It is "und" when the data has nothing for the language.
    let source: String
    /// True when the texts are the same as the full data gives for the locale that the caller asked for.
    let isComplete: Bool

    init(table: TableReader, kind: String, identifier: String) {
        let list = table.locales
        let requested = canonicalLocale(identifier)
        // The lookup starts at the longest prefix of the identifier that the list has.
        var candidate = requested
        var start = list.locale(candidate.utf8)
        while start == nil, let dash = candidate.lastIndex(of: "-") {
            candidate = String(candidate[..<dash])
            start = list.locale(candidate.utf8)
        }
        if start == nil {
            candidate = "und"
            start = list.locale(candidate.utf8)
        }
        if Recorder.isOn { Recorder.write("resolve\t\(kind)\t\(requested)\t\(candidate)") }
        // The texts come from the first locale, from the start up, that has entries in this table.
        var source = "und"
        var step = start
        while let current = step {
            if table.entries(current) != nil { source = list.name(current); break }
            step = list.parent(current)
        }
        self.start = start
        self.requested = requested
        self.source = source
        self.isComplete = candidate == requested && start.map { !table.isNotComplete($0) } == true
    }
}

/// "de_at" and "de-AT" give "de-AT". "root" gives "und". This is not a full BCP 47 parser.
func canonicalLocale(_ identifier: String) -> String {
    let parts = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
    guard let language = parts.first?.lowercased(), language != "root" else { return "und" }
    var result = [language]
    for part in parts.dropFirst() {
        if part.count == 4, part.allSatisfy(\.isLetter) {
            result.append(part.prefix(1).uppercased() + part.dropFirst().lowercased())
        } else if part.count == 2 || (part.count == 3 && part.allSatisfy(\.isNumber)) {
            result.append(part.uppercased())
        } else {
            result.append(part.lowercased())
        }
    }
    return result.joined(separator: "-")
}
