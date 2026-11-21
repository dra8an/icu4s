// The Unicode properties of ICU4C (decision 132): binary properties as inversion lists, enumerated properties as tries
// of ICU4C's values, numeric values, script extensions, and the names of properties and values. Each property is a kind
// of its own (DataBuild/kind_properties.py), and each accessor of Properties.generated.swift reads only its own data, so
// that an app gets only the properties that it uses (as ICU4X has a data marker for each property). The public API is
// a draft for the user's review (Docs: "New components 2026-11-21").

import Core

/// The bytes of the root value of a property kind.
func rootValue(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) -> UnsafeRawBufferPointer {
    let reader = TableReader(table: table, locales: locales, kind: kind, name: name)
    guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: 0) else {
        preconditionFailure("the data has no \(name)")
    }
    return reader.largeValue(reference)
}

/// The code points of a binary property (ICU4X's CodePointSetData; ICU4C's u_getBinaryPropertySet), read in place.
public struct CodePointSet: @unchecked Sendable {
    let bounds: UnsafeRawPointer
    let count: Int
    /// ICU4C's UProperty of the property.
    public let property: Int

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        let bytes = rootValue(table, locales, kind: kind, name: name)
        bounds = bytes.baseAddress! + 4
        count = Int(UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self)))
        self.property = property
    }

    @inline(__always)
    func bound(_ i: Int) -> UInt32 { UInt32(littleEndian: bounds.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self)) }

    /// True when the code point has the property (u_hasBinaryProperty).
    public func contains(_ c: UInt32) -> Bool {
        // The number of boundaries at or below c: odd inside a range.
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if bound(middle) <= c { low = middle + 1 } else { high = middle }
        }
        return low & 1 == 1
    }

    public func contains(_ scalar: Unicode.Scalar) -> Bool { contains(scalar.value) }

    /// The ranges of code points that have the property, in order.
    public var ranges: [ClosedRange<UInt32>] {
        stride(from: 0, to: count, by: 2).map { i in bound(i)...((i + 1 < count ? bound(i + 1) : 0x110000) - 1) }
    }
}

/// The values of an enumerated property (ICU4X's CodePointMapData; ICU4C's u_getIntPropertyValue), with ICU4C's numbers:
/// UCharCategory for the general category, UScriptCode for the script, and so on.
public struct CodePointMap: @unchecked Sendable {
    let trie: CompactTrie
    /// ICU4C's UProperty of the property.
    public let property: Int

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        trie = CompactTrie(rootValue(table, locales, kind: kind, name: name))
        self.property = property
    }

    /// The value of a code point.
    @inline(__always)
    public func value(_ c: UInt32) -> Int { Int(trie.value(c)) }

    public func value(_ scalar: Unicode.Scalar) -> Int { value(scalar.value) }

    /// The ranges of code points with a value (a walk over all code points).
    public func ranges(of wanted: Int) -> [ClosedRange<UInt32>] {
        var result: [ClosedRange<UInt32>] = []
        var start: UInt32? = nil
        for c in UInt32(0)...0x110000 {
            let inside = c <= 0x10FFFF && value(c) == wanted
            if inside, start == nil { start = c }
            if !inside, let s = start { result.append(s...(c - 1)); start = nil }
        }
        return result
    }
}

/// The numeric values of code points (ICU4C's u_getNumericValue).
public struct NumericValues: @unchecked Sendable {
    let trie: CompactTrie
    let numbers: UnsafeRawPointer

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = rootValue(table, locales, kind: kind, name: name)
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
        trie = CompactTrie(rootValue(table, locales, kind: kind, name: name))
    }

    /// The scripts of a code point's Script_Extensions (UScriptCode values); nil when they are only its Script.
    public func scripts(_ c: UInt32) -> [Int]? {
        let value = trie.value(c)
        guard value != 0 else { return nil }
        var units: [UInt32] = []
        trie.appendUnits(Int(value >> 8), Int(value & 0xFF), to: &units)
        return units.map { Int($0) }
    }
}

/// The names of the properties and of their values: ICU4C's aliases (u_getPropertyName, u_getPropertyValueName,
/// u_getPropertyEnum, u_getPropertyValueEnum). Names are matched loosely, as UAX #44 (LM3) says: case, spaces, "_" and
/// "-" do not count.
public final class PropertyNames: Sendable {
    let properties: [Int: [String]]
    let values: [Int: [Int: [String]]]
    let propertyByName: [String: Int]
    let valueByName: [Int: [String: Int]]

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = rootValue(table, locales, kind: kind, name: name)
        var properties: [Int: [String]] = [:], values: [Int: [Int: [String]]] = [:]
        var propertyByName: [String: Int] = [:], valueByName: [Int: [String: Int]] = [:]
        for line in String(decoding: bytes, as: UTF8.self).split(separator: "\n") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            if fields[0] == "P", let number = Int(fields[1]) {
                let names = fields[2].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                properties[number] = names
                for alias in names where !alias.isEmpty { propertyByName[PropertyNames.loose(alias)] = number }
            } else if fields[0] == "V", let number = Int(fields[1]), let value = Int(fields[2]) {
                let names = fields[3].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                values[number, default: [:]][value] = names
                for alias in names where !alias.isEmpty { valueByName[number, default: [:]][PropertyNames.loose(alias)] = value }
            }
        }
        (self.properties, self.values, self.propertyByName, self.valueByName) = (properties, values, propertyByName, valueByName)
    }

    /// UAX44-LM3: without case, spaces, "_", "-" (and an "is" prefix is the caller's business).
    package static func loose(_ name: some StringProtocol) -> String {
        String(String.UnicodeScalarView(name.unicodeScalars.filter { $0 != " " && $0 != "_" && $0 != "-" }.map { scalar in
            scalar.value >= 0x41 && scalar.value <= 0x5A ? Unicode.Scalar(scalar.value + 0x20)! : scalar
        }))
    }

    /// ICU4C's UProperty of a property name ("Alphabetic", "alpha", "gc"); nil for an unknown name.
    public func property(named name: String) -> Int? { propertyByName[PropertyNames.loose(name)] }

    /// The value of a value name of a property ("Lu", "Uppercase_Letter" for the general category); nil when unknown.
    public func value(named name: String, of property: Int) -> Int? { valueByName[property]?[PropertyNames.loose(name)] }

    /// The names of a property: short name first ("" when it has none), then the long name and the other aliases.
    public func names(of property: Int) -> [String] { properties[property] ?? [] }

    /// The names of a value of a property, short name first.
    public func names(of value: Int, property: Int) -> [String] { values[property]?[value] ?? [] }
}
