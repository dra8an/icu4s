// The part that every kind of text shares: the reader of a table, and the start of a lookup in a locale.
//
// This module names no table. A table comes in through a value such as
// `ICUDisplayNames.regions` or `ICUDateNames.table`, which the C data header declares.

@_exported import CICU4SData

extension ICULocale: @unchecked @retroactive Sendable {}

/// A reader of one table in format 2 (see tools/tables.py). It reads the bytes in place.
struct TableReader: @unchecked Sendable {
    let base: UnsafeRawPointer

    func u16(_ offset: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt16.self))) }
    func u32(_ offset: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }

    /// True for the magic "I4SK", format 2, and the kind that the caller reads.
    func isValid(kind: Int) -> Bool { u32(0) == 0x4B53_3449 && u16(4) == 2 && u16(6) == kind }
    var localeCount: Int { u32(12) }
    var records: Int { u32(20) }
    var keys: Int { u32(24) }
    var references: Int { u32(28) }
    var pool: Int { u32(32) }
    var keySize: Int { u32(40) }
    /// The offset of the section of the kind, or 0.
    var section: Int { u32(44) }

    /// The bytes of a text in the pool.
    func text(_ reference: Int) -> UnsafeRawBufferPointer {
        let start = pool + reference
        return UnsafeRawBufferPointer(start: base + start + 2, count: u16(start))
    }

    func string(_ reference: Int) -> String { String(decoding: text(reference), as: UTF8.self) }

    func identifier(_ locale: Int) -> UnsafeRawBufferPointer { text(u32(records + 16 * locale)) }
    func parent(_ locale: Int) -> Int? { let value = u16(records + 16 * locale + 4); return value == 0xFFFF ? nil : value }
    /// True when a cut removed a part of the data that this locale had.
    func isPartial(_ locale: Int) -> Bool { u16(records + 16 * locale + 6) & 1 != 0 }
    func firstEntry(_ locale: Int) -> Int { u32(records + 16 * locale + 8) }
    func entryCount(_ locale: Int) -> Int { u32(records + 16 * locale + 12) }

    /// The index of a locale, by a binary search on the bytes of its identifier.
    func locale(_ wanted: String.UTF8View) -> Int? {
        var low = 0, high = localeCount - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = identifier(middle)
            if candidate.elementsEqual(wanted) { return middle }
            if candidate.lexicographicallyPrecedes(wanted) { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    func key(_ entry: Int) -> Int { keySize == 2 ? u16(keys + 2 * entry) : u32(keys + 4 * entry) }

    /// The first entry of a locale with a key that is not below the wanted key.
    func lowerBound(locale: Int, key wanted: Int) -> Int {
        var low = firstEntry(locale), high = low + entryCount(locale)
        while low < high {
            let middle = (low + high) / 2
            if key(middle) < wanted { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// The text reference of a key in the own entries of one locale.
    func reference(locale: Int, key wanted: Int) -> Int? {
        let entry = lowerBound(locale: locale, key: wanted)
        guard entry < firstEntry(locale) + entryCount(locale), key(entry) == wanted else { return nil }
        return u32(references + 4 * entry)
    }

    /// The text of a key in a locale or its parents, and the locale that has it.
    func find(from start: Int?, key: Int) -> (reference: Int, locale: Int)? {
        var step = start
        while let current = step {
            if let reference = reference(locale: current, key: key) { return (reference, current) }
            step = parent(current)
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
        let requested = canonicalLocale(identifier)
        // The lookup starts at the longest prefix of the identifier that the data has.
        var candidate = requested
        var start = table.locale(candidate.utf8)
        while start == nil, let dash = candidate.lastIndex(of: "-") {
            candidate = String(candidate[..<dash])
            start = table.locale(candidate.utf8)
        }
        if start == nil {
            candidate = "und"
            start = table.locale(candidate.utf8)
        }
        if Recorder.isOn { Recorder.write("resolve\t\(kind)\t\(requested)\t\(candidate)") }
        // A helper record has no entries: the texts come from its parent.
        var source = candidate
        if let found = start, table.entryCount(found) == 0, let parent = table.parent(found) {
            source = String(decoding: table.identifier(parent), as: UTF8.self)
        }
        self.start = start
        self.requested = requested
        self.source = source
        self.isComplete = candidate == requested && start.map { !table.isPartial($0) } == true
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
