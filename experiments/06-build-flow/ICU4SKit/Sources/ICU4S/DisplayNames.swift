// Region display names: the first real kind.
//
// This module names no table. A table comes in through a value such as
// `ICUDisplayNames.regions`, which the C data header declares.

@_exported import CICU4SData

extension ICUDisplayNames: @unchecked @retroactive Sendable {}
extension ICULocale: @unchecked @retroactive Sendable {}

/// A reader of one table in format 1 (see tools/pack.py). It reads the bytes in place.
struct NamesTable: @unchecked Sendable {
    let base: UnsafeRawPointer

    func u16(_ offset: Int) -> Int { Int(UInt16(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt16.self))) }
    func u32(_ offset: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }

    var isValid: Bool { u32(0) == 0x4B53_3449 && u16(4) == 1 }   // "I4SK", format 1
    var localeCount: Int { u32(12) }
    var records: Int { u32(20) }
    var codes: Int { u32(24) }
    var references: Int { u32(28) }
    var pool: Int { u32(32) }

    /// The bytes of a text in the pool.
    func text(_ reference: Int) -> UnsafeRawBufferPointer {
        let start = pool + reference
        return UnsafeRawBufferPointer(start: base + start + 2, count: u16(start))
    }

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

    /// The text reference of a region in the own names of one locale.
    func reference(locale: Int, code: Int) -> Int? {
        var low = firstEntry(locale), high = low + entryCount(locale) - 1
        while low <= high {
            let middle = (low + high) / 2
            let candidate = u16(codes + 2 * middle)
            if candidate == code { return u32(references + 4 * middle) }
            if candidate < code { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}

/// The names of one kind in one locale.
public struct LocalizedNames: Sendable {
    let table: NamesTable
    let start: Int?

    /// The locale that the caller asked for, in canonical form.
    public let requestedLocale: String
    /// The locale of the data that the names start from. It is "und" when the data has nothing for the language.
    public let locale: String

    /// True when the names are the same as the full data gives for the locale that the caller asked for.
    /// False when the data does not have the locale, or when a cut removed a part of its data.
    public let isComplete: Bool

    /// The name of a region, and the locale that the name comes from.
    public func name(for region: String) -> (name: String, locale: String)? {
        guard let code = LocalizedNames.code(of: region) else { return nil }
        var step = start
        while let current = step {
            if let reference = table.reference(locale: current, code: code) {
                let source = String(decoding: table.identifier(current), as: UTF8.self)
                if Recorder.isOn { Recorder.write("read\tnames/regions\t\(source)\t\(region)") }
                return (String(decoding: table.text(reference), as: UTF8.self), source)
            }
            step = table.parent(current)
        }
        return nil
    }

    public subscript(region: String) -> String? { name(for: region)?.name }

    /// "DE" gives 82, "001" gives 677. The same rule as in tools/pack.py.
    static func code(of region: String) -> Int? {
        let bytes = Array(region.utf8)
        if bytes.count == 2 {
            let first = Int(bytes[0] & 0xDF) - 65, second = Int(bytes[1] & 0xDF) - 65
            return (0..<26).contains(first) && (0..<26).contains(second) ? first * 26 + second : nil
        }
        if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) {
            return 676 + bytes.reduce(0) { $0 * 10 + Int($1) - 48 }
        }
        return nil
    }
}

extension ICUDisplayNames {
    // The 2 public functions below both call `resolve`, which is internal. So the compiler
    // cannot put one of them into the other in the code of an app, and the object files of
    // the app show which of the 2 the app uses. The manifest tool reads that.

    /// The names in a locale that the code names, for example `.de`.
    public func names(in locale: ICULocale) -> LocalizedNames {
        resolve(String(cString: locale.identifier))
    }

    /// The names in a locale that is known only at run time.
    public func names(inLocaleIdentifier identifier: String) -> LocalizedNames {
        resolve(identifier)
    }

    func resolve(_ identifier: String) -> LocalizedNames {
        let table = NamesTable(base: UnsafeRawPointer(self.table))
        precondition(table.isValid, "the data table has an unknown format")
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
        if Recorder.isOn { Recorder.write("resolve\tnames/regions\t\(requested)\t\(candidate)") }
        let complete = candidate == requested && start.map { !table.isPartial($0) } == true
        // A helper record has no names: the names come from its parent.
        var source = candidate
        if let found = start, table.entryCount(found) == 0, let parent = table.parent(found) {
            source = String(decoding: table.identifier(parent), as: UTF8.self)
        }
        return LocalizedNames(table: table, start: start, requestedLocale: requested, locale: source, isComplete: complete)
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
