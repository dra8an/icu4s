// The Unicode properties of ICU4C (decision 132): binary properties as inversion lists, enumerated properties as tries
// of ICU4C's values, numeric values, script extensions and ages. Each property is a kind of its own
// (DataBuild/kind_properties.py), and each accessor of Properties.generated.swift reads only its own data, so that an
// app gets only the properties that it uses (as ICU4X has a data marker for each property). The public API is a draft
// for the user's review (Docs: "New components 2026-11-21"). The names of properties and values are in the module
// UnicodePropertyNames, the properties by their codes at run time (for patterns and rules) in UnicodePropertySource, the
// registration of the character names in CharacterNameRegistry: an app that only reads properties carries none of them
// (the review of 2026-12-02, item 9).

import Core
import PropertyTables

/// The code points of a binary property (ICU4X's CodePointSetData; ICU4C's u_getBinaryPropertySet), read in place.
public struct CodePointSet: @unchecked Sendable {
    let bounds: UnsafeRawPointer
    let count: Int
    /// ICU4C's UProperty number of the property.
    package let code: Int
    /// The property.
    public var property: Property { Property(rawValue: Int32(code))! }

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        let bytes = propertyRootValue(table, locales, kind: kind, name: name)
        bounds = bytes.baseAddress! + 4
        count = Int(UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self)))
        code = property
    }

    @inline(__always)
    func bound(_ i: Int) -> UInt32 { UInt32(littleEndian: bounds.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self)) }

    /// True when the code point has the property (u_hasBinaryProperty).
    public func contains(_ c: UInt32) -> Bool {
        // The number of boundaries at or below c: odd inside a range. A binary search without branches (the compare
        // picks the half; S2, 2026-11-24): the last boundary at or below c.
        guard count > 0 else { return false }
        var low = 0, n = count
        while n > 1 {
            let half = n / 2
            low = bound(low + half) <= c ? low + half : low
            n -= half
        }
        let atOrBelow = bound(low) <= c ? low + 1 : 0
        return atOrBelow & 1 == 1
    }

    /// Whether the code point has the property.
    public func contains(_ scalar: Unicode.Scalar) -> Bool { contains(scalar.value) }

    /// The ranges of code points that have the property, in order.
    public var ranges: [ClosedRange<UInt32>] {
        stride(from: 0, to: count, by: 2).map { i in bound(i)...((i + 1 < count ? bound(i + 1) : 0x110000) - 1) }
    }

    /// The strings that have the property: only the properties of strings (Basic_Emoji, RGI_Emoji, ...) have them.
    public var strings: [String] {
        var at = 4 * count
        let n = Int(UInt32(littleEndian: bounds.loadUnaligned(fromByteOffset: at, as: UInt32.self)))
        at += 4
        var result: [String] = []
        for _ in 0..<n {
            let length = Int(bounds.load(fromByteOffset: at, as: UInt8.self))
            result.append(String(decoding: UnsafeRawBufferPointer(start: bounds + at + 1, count: length), as: UTF8.self))
            at += 1 + length
        }
        return result
    }
}

/// The Unicode version in which each code point was assigned (ICU4C's u_charAge).
public struct CharacterAges: @unchecked Sendable {
    let trie: CompactTrie

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        trie = CompactTrie(propertyRootValue(table, locales, kind: kind, name: name))
    }

    /// The major and minor version; nil for a code point that is not assigned.
    public func age(_ c: UInt32) -> (major: Int, minor: Int)? {
        let value = trie.value(c)
        return value == 0 ? nil : (Int(value >> 8), Int(value & 0xFF))
    }
}

/// The values of an enumerated property (ICU4X's CodePointMapData; ICU4C's u_getIntPropertyValue), with ICU4C's numbers:
/// UCharCategory for the general category, UScriptCode for the script, and so on.
public struct CodePointMap: @unchecked Sendable {
    // Decision 173.
    /// The value in one of 2 forms (PropertyTables' CodePointValues): a trie, or a sorted list of ranges (the first code
    /// point of each range in 21 bits, its value in 11), when that is at most half the trie's bytes (Block: 1,632 bytes
    /// for a trie of 25,448).
    let values: CodePointValues
    /// ICU4C's UProperty number of the property.
    package let code: Int
    /// The property.
    public var property: Property { Property(rawValue: Int32(code))! }

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        values = CodePointValues(table, locales, kind: kind, name: name)
        code = property
    }

    var trie: CompactTrie? { values.trie }
    var rangeCount: Int { values.rangeCount }
    @inline(__always)
    private func range(_ i: Int) -> (first: UInt32, value: Int) { values.range(i) }

    /// The value of a code point.
    @inline(__always)
    public func value(_ c: UInt32) -> Int { values.value(c) }

    /// The value of a code point.
    public func value(_ scalar: Unicode.Scalar) -> Int { value(scalar.value) }

    /// The ranges of code points with a value (from the list, or a walk over all code points).
    public func ranges(of wanted: Int) -> [ClosedRange<UInt32>] {
        if trie == nil {
            var result: [ClosedRange<UInt32>] = []
            for i in 0..<rangeCount where range(i).value == wanted {
                let last = i + 1 < rangeCount ? range(i + 1).first - 1 : 0x10FFFF
                // Ranges in the list are never next to one of the same value.
                result.append(range(i).first...last)
            }
            return result
        }
        var result: [ClosedRange<UInt32>] = []
        forEachRun { first, last, value in
            guard value == wanted else { return }
            // Runs of one value are never next to each other, but a run of another value may lie between two of this one.
            if let previous = result.last, previous.upperBound &+ 1 == first { result[result.count - 1] = previous.lowerBound...last } else { result.append(first...last) }
        }
        return result
    }

    /// The runs of code points of the same value, in order, over all of 0...0x10FFFF (from the list, or the trie's
    /// blocks).
    package func forEachRun(_ visit: (_ first: UInt32, _ last: UInt32, _ value: Int) -> Void) {
        if let trie {
            trie.forEachRun { visit($0, $1, Int($2)) }
            return
        }
        for i in 0..<rangeCount {
            visit(range(i).first, i + 1 < rangeCount ? range(i + 1).first - 1 : 0x10FFFF, range(i).value)
        }
    }
}

// Decision 146.
/// The values of an enumerated property as its type (`EnumeratedProperty.script.value("α") == .greek`):
/// ICU4X's typed values, as the open C enums of CData's PropertyValues.h with ICU4C's numbers (`Script.greek.rawValue`
/// is 14). A value that a later Unicode adds is a new case; a switch over them needs `@unknown default`.
public struct PropertyMap<Value: RawRepresentable & Sendable>: Sendable where Value.RawValue == Int32 {
    /// The map with ICU4C's numbers.
    public let raw: CodePointMap

    @usableFromInline
    package init(_ raw: CodePointMap) { self.raw = raw }

    /// The value of a code point.
    @inline(__always)
    public func value(_ c: UInt32) -> Value { Value(rawValue: Int32(raw.value(c)))! }

    /// The value of a code point.
    public func value(_ scalar: Unicode.Scalar) -> Value { value(scalar.value) }

    /// The ranges of code points with a value (a walk over all code points).
    public func ranges(of wanted: Value) -> [ClosedRange<UInt32>] { raw.ranges(of: Int(wanted.rawValue)) }
}

/// The numeric values of code points (ICU4C's u_getNumericValue).
public struct NumericValues: @unchecked Sendable {
    let trie: CompactTrie
    let numbers: UnsafeRawPointer

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = propertyRootValue(table, locales, kind: kind, name: name)
        let trieLength = Int(UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self)))
        trie = CompactTrie(UnsafeRawBufferPointer(rebasing: bytes[4..<(4 + trieLength)]))
        numbers = bytes.baseAddress! + 4 + trieLength + 4
    }

    /// The numeric value of a code point; nil when it has none.
    public func value(_ c: UInt32) -> Double? {
        let index = Int(trie.value(c))
        guard index > 0 else { return nil }
        return Double(bitPattern: UInt64(littleEndian: numbers.loadUnaligned(fromByteOffset: 8 * (index - 1), as: UInt64.self)))
    }
}

/// The script extensions of code points (ICU4C's uscript_getScriptExtensions).
public struct ScriptExtensions: @unchecked Sendable {
    let trie: CompactTrie

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        trie = CompactTrie(propertyRootValue(table, locales, kind: kind, name: name))
    }

    /// The scripts of a code point's Script_Extensions; nil when they are only its Script.
    public func scripts(_ c: UInt32) -> [Script]? { scriptCodes(c)?.map { Script(rawValue: Int32($0))! } }

    /// The scripts of a code point's Script_Extensions as UScriptCode values; nil when they are only its Script.
    package func scriptCodes(_ c: UInt32) -> [Int]? {
        let value = trie.value(c)
        guard value != 0 else { return nil }
        var units: [UInt32] = []
        trie.appendUnits(Int(value >> 8), Int(value & 0xFF), to: &units)
        return units.map { Int($0) }
    }
}
