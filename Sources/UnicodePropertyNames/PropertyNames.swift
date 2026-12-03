// The names of Unicode properties and of their values (decision 132): ICU4C's aliases, from the kind properties/names.
// A module of its own (the review of 2026-12-02, item 9): only apps that look properties up by name (property patterns,
// transliteration rules, `PropertyNames`) carry it. The data is read in place with binary searches (overnight T14,
// 2026-12-02: the lines of text were parsed into 4 dictionaries; the format is in DataBuild/kind_properties.py,
// names_table).

import Core
import CData
import PropertyTables

/// The names of the properties and of their values: ICU4C's aliases (u_getPropertyName, u_getPropertyValueName,
/// u_getPropertyEnum, u_getPropertyValueEnum). Names are matched loosely, as UAX #44 (LM3) says: case, spaces, "_" and
/// "-" do not count.
public final class PropertyNames: @unchecked Sendable {
    /// The tables of the data, read in place: the data of the library stays where it is for the life of the program.
    let base: UnsafeRawPointer
    let propertyCount: Int, valueCount: Int, propertyNameCount: Int, valueNameCount: Int
    /// Where the tables start, in bytes from `base`.
    let values: Int, propertyNames: Int, valueNames: Int, pool: Int

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let base = UnsafeRawPointer(propertyRootValue(table, locales, kind: kind, name: name).baseAddress!)
        self.base = base
        func count(_ i: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self))) }
        (propertyCount, valueCount, propertyNameCount, valueNameCount) = (count(0), count(1), count(2), count(3))
        values = 16 + 16 * propertyCount
        propertyNames = values + 8 * valueCount
        valueNames = propertyNames + 4 * propertyNameCount
        pool = valueNames + 6 * valueNameCount
    }

    /// UAX44-LM3: without case, spaces, "_", "-" (and an "is" prefix is the caller's business).
    package static func loose(_ name: some StringProtocol) -> String {
        String(String.UnicodeScalarView(name.unicodeScalars.filter { $0 != " " && $0 != "_" && $0 != "-" }.map { scalar in
            scalar.value >= 0x41 && scalar.value <= 0x5A ? Unicode.Scalar(scalar.value + 0x20)! : scalar
        }))
    }

    /// The property of a name ("Alphabetic", "alpha", "gc"); nil for an unknown name.
    public func property(named name: String) -> Property? {
        let key = Array(PropertyNames.loose(name).utf8)
        guard let entry = search(propertyNames, 4, 0, propertyNameCount, key) else { return nil }
        return Property(rawValue: Int32(property(atRow: Int(byte(entry + 3)))))
    }

    /// The value of a value name of a property, with ICU4C's numbers ("Lu", "Uppercase_Letter" of the general category:
    /// `GeneralCategory.uppercaseLetter.rawValue`); nil when unknown.
    public func value(named name: String, of property: Property) -> Int? {
        // A binary property's values (Unicode 5.1's aliases, as ICU4C's u_getPropertyValueEnum; found 2026-11-25 by
        // cucdtst.c TestBinaryValues): N, No, F, False and Y, Yes, T, True.
        if property.rawValue < 0x1000 {
            switch PropertyNames.loose(name) {
            case "y", "yes", "t", "true": return 1
            case "n", "no", "f", "false": return 0
            default: return nil
            }
        }
        guard let row = row(of: Int(property.rawValue)) else { return nil }
        let first = Int(u16(propertyRow(row) + 12)), count = Int(u16(propertyRow(row) + 14))
        guard let entry = search(valueNames, 6, first, count, Array(PropertyNames.loose(name).utf8)) else { return nil }
        return value(atRow: Int(u16(entry + 4)))
    }

    /// The names of a property: short name first ("" when it has none), then the long name and the other aliases.
    public func names(of property: Property) -> [String] {
        guard let row = row(of: Int(property.rawValue)) else { return [] }
        return names(at: propertyRow(row) + 4)
    }

    /// The names of a value of a property, short name first.
    public func names(of value: Int, property: Property) -> [String] {
        guard let row = row(of: Int(property.rawValue)) else { return [] }
        var low = Int(u16(propertyRow(row) + 8)), high = low + Int(u16(propertyRow(row) + 10))
        while low < high {
            let middle = (low + high) / 2, found = self.value(atRow: middle)
            if found == value { return names(at: values + 8 * middle + 4) }
            if found < value { low = middle + 1 } else { high = middle }
        }
        return []
    }

    func byte(_ at: Int) -> UInt8 { base.load(fromByteOffset: at, as: UInt8.self) }
    func u16(_ at: Int) -> UInt16 { UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self)) }
    func i32(_ at: Int) -> Int { Int(Int32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: Int32.self))) }
    /// Where a row of the table of properties starts (after the 4 counts).
    func propertyRow(_ row: Int) -> Int { 16 + 16 * row }
    func property(atRow row: Int) -> Int { i32(propertyRow(row)) }
    func value(atRow row: Int) -> Int { i32(values + 8 * row) }

    /// The row of a property in the table of properties (sorted by UProperty).
    func row(of property: Int) -> Int? {
        var low = 0, high = propertyCount
        while low < high {
            let middle = (low + high) / 2, found = self.property(atRow: middle)
            if found == property { return middle }
            if found < property { low = middle + 1 } else { high = middle }
        }
        return nil
    }

    /// The names at an entry (u16 offset into the pool, u8 length): "short|long|..." split at "|".
    func names(at entry: Int) -> [String] {
        let text = UnsafeRawBufferPointer(start: base + pool + Int(u16(entry)), count: Int(byte(entry + 2)))
        return text.split(separator: UInt8(ascii: "|"), omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The entry of a table of names (each `size` bytes, starting with u16 offset and u8 length of an alias) whose alias
    /// in its loose form is `key`, by a binary search in `first ..< first + count`; nil when none.
    func search(_ table: Int, _ size: Int, _ first: Int, _ count: Int, _ key: [UInt8]) -> Int? {
        var low = first, high = first + count
        while low < high {
            let middle = (low + high) / 2, entry = table + size * middle
            let order = compareLoose(pool + Int(u16(entry)), Int(byte(entry + 2)), key)
            if order == 0 { return entry }
            if order < 0 { low = middle + 1 } else { high = middle }
        }
        return nil
    }

    /// The order of an alias of the pool in its loose form (UAX44-LM3) against a loose key: < 0, 0, > 0.
    func compareLoose(_ at: Int, _ length: Int, _ key: [UInt8]) -> Int {
        var i = 0, j = 0
        while true {
            var c: UInt8? = nil
            while i < length {
                let b = byte(at + i)
                i += 1
                if b == 0x20 || b == 0x5F || b == 0x2D { continue }
                c = b >= 0x41 && b <= 0x5A ? b + 0x20 : b
                break
            }
            guard let c else { return j < key.count ? -1 : 0 }
            guard j < key.count else { return 1 }
            if c != key[j] { return c < key[j] ? -1 : 1 }
            j += 1
        }
    }
}
