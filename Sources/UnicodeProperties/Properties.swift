// The Unicode properties of ICU4C (decision 132): binary properties as inversion lists, enumerated properties as tries
// of ICU4C's values, numeric values, script extensions, and the names of properties and values. Each property is a kind
// of its own (DataBuild/kind_properties.py), and each accessor of Properties.generated.swift reads only its own data, so
// that an app gets only the properties that it uses (as ICU4X has a data marker for each property). The public API is
// a draft for the user's review (Docs: "New components 2026-11-21").

import Core
internal import Synchronization

// Decision 177.
/// The character names for UnicodeSets and Transliteration, set by UnicodeNames' `CharacterNames.install()`:
/// closures, so that a module that reads names through them does not carry the names' code. Made once, then only read:
/// a final class with only constants (the project's rule; it was a struct of closures).
package final class CharacterNameHooks: Sendable {
    package let codePoint: @Sendable (String) -> UInt32?
    package let codePointOfExtendedName: @Sendable (String) -> UInt32?
    package let extendedName: @Sendable (UInt32) -> String
    package let nameCharacters: @Sendable () -> (characters: Set<UInt32>, maxLength: Int)

    package init(codePoint: @escaping @Sendable (String) -> UInt32?, codePointOfExtendedName: @escaping @Sendable (String) -> UInt32?,
                 extendedName: @escaping @Sendable (UInt32) -> String, nameCharacters: @escaping @Sendable () -> (characters: Set<UInt32>, maxLength: Int)) {
        (self.codePoint, self.codePointOfExtendedName, self.extendedName, self.nameCharacters) = (codePoint, codePointOfExtendedName, extendedName, nameCharacters)
    }
}

private let characterNameHooks = Mutex<CharacterNameHooks?>(nil)

/// The installed character names, nil when none.
package var installedCharacterNames: CharacterNameHooks? { characterNameHooks.withLock { $0 } }

/// Installs character names (UnicodeNames' CharacterNames.install()).
package func installCharacterNames(_ hooks: CharacterNameHooks) { characterNameHooks.withLock { $0 = hooks } }

/// The value of root of a property kind (for UnicodeNames).
package func propertyValue(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) -> UnsafeRawBufferPointer {
    rootValue(table, locales, kind: kind, name: name)
}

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
    /// ICU4C's UProperty number of the property.
    package let code: Int
    /// The property.
    public var property: Property { Property(rawValue: Int32(code))! }

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        let bytes = rootValue(table, locales, kind: kind, name: name)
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
        trie = CompactTrie(rootValue(table, locales, kind: kind, name: name))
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
    /// The value in one of 2 forms (DataBuild/kind_properties.py): a trie, or a sorted list of ranges (the
    /// first code point of each range in 21 bits, its value in 11), when that is at most half the trie's bytes (Block:
    /// 1,632 bytes for a trie of 25,448).
    let trie: CompactTrie?
    let ranges: UnsafeRawPointer?
    let rangeCount: Int
    /// ICU4C's UProperty number of the property.
    package let code: Int
    /// The property.
    public var property: Property { Property(rawValue: Int32(code))! }

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, property: Int) {
        let bytes = rootValue(table, locales, kind: kind, name: name)
        let base = bytes.baseAddress!
        if UInt32(littleEndian: base.loadUnaligned(as: UInt32.self)) == 0xFFFF_FFFF {
            // The list of ranges: u32 FFFFFFFF, u32 count, then u32 (first << 11 | value) each.
            rangeCount = Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
            precondition(8 + 4 * rangeCount == bytes.count, "the property data has an unknown format")
            (trie, ranges) = (nil, base + 8)
        } else {
            (trie, ranges, rangeCount) = (CompactTrie(bytes), nil, 0)
        }
        code = property
    }

    /// The entry of a range: its first code point and its value.
    @inline(__always)
    private func range(_ i: Int) -> (first: UInt32, value: Int) {
        let entry = UInt32(littleEndian: ranges!.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self))
        return (entry >> 11, Int(entry & 0x7FF))
    }

    /// The value of a code point.
    @inline(__always)
    public func value(_ c: UInt32) -> Int {
        if let trie { return Int(trie.value(c)) }
        // The last range that starts at or before the code point, by a binary search without branches (S2, 2026-11-24).
        guard rangeCount > 0 else { return 0 }
        var low = 0, n = rangeCount
        while n > 1 {
            let half = n / 2
            low = range(low + half).first <= c ? low + half : low
            n -= half
        }
        return range(low).value
    }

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

    /// The property of a name ("Alphabetic", "alpha", "gc"); nil for an unknown name.
    public func property(named name: String) -> Property? {
        propertyByName[PropertyNames.loose(name)].map { Property(rawValue: Int32($0))! }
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
        return valueByName[Int(property.rawValue)]?[PropertyNames.loose(name)]
    }

    /// The names of a property: short name first ("" when it has none), then the long name and the other aliases.
    public func names(of property: Property) -> [String] { properties[Int(property.rawValue)] ?? [] }

    /// The names of a value of a property, short name first.
    public func names(of value: Int, property: Property) -> [String] { values[Int(property.rawValue)]?[value] ?? [] }
}

// Decision 144.
/// Where a parser of property patterns (UnicodeSet's "[:Lu:]", "\p{Script=Greek}") finds the properties: the data of
/// each property by ICU4C's UProperty, made into a set or map only when a pattern names it. `PropertySource.all`
/// (generated) has every property, so an app that calls it ships all of them (509 KB); `PropertySource.shipped` has
/// those that the data tool gave the app.
public final class PropertySource: @unchecked Sendable {
    package struct Entry {
        let code: Int, kind: String, type: String, table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>
    }
    let entries: [Int: Entry]
    let namesEntry: Entry?

    @usableFromInline
    package init(_ list: [(property: Int, code: Int, kind: String, type: String, table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>)]) {
        var entries: [Int: Entry] = [:], names: Entry?
        for item in list {
            let entry = Entry(code: item.code, kind: item.kind, type: item.type, table: item.table, locales: item.locales)
            if item.type == "names" { names = entry } else { entries[item.property] = entry }
        }
        (self.entries, self.namesEntry) = (entries, names)
    }

    /// The names of properties and values (parsed once for each data).
    package var names: PropertyNames? {
        guard let entry = namesEntry else { return nil }
        return PropertySource.namesCache.withLock { cache in
            let key = Int(bitPattern: entry.table)
            if let names = cache[key] { return names }
            let names = PropertyNames(entry.table, entry.locales, kind: entry.code, name: entry.kind)
            cache[key] = names
            return names
        }
    }
    private static let namesCache = Mutex<[Int: PropertyNames]>([:])

    /// The address of a property's data (for UnicodeSets' kept lists of property values, which are found by it).
    package func tableAddress(_ property: Int) -> Int? { entries[property].map { Int(bitPattern: $0.table) } }

    package func set(_ property: Int) -> CodePointSet? {
        guard let e = entries[property], e.type == "binary" else { return nil }
        return CodePointSet(e.table, e.locales, kind: e.code, name: e.kind, property: property)
    }

    package func map(_ property: Int) -> CodePointMap? {
        guard let e = entries[property], e.type == "int" else { return nil }
        return CodePointMap(e.table, e.locales, kind: e.code, name: e.kind, property: property)
    }

    package var numericValues: NumericValues? {
        guard let e = entries.values.first(where: { $0.type == "numeric" }) else { return nil }
        return NumericValues(e.table, e.locales, kind: e.code, name: e.kind)
    }

    package var ages: CharacterAges? {
        guard let e = entries.values.first(where: { $0.type == "age" }) else { return nil }
        return CharacterAges(e.table, e.locales, kind: e.code, name: e.kind)
    }

    package var scriptExtensions: ScriptExtensions? {
        guard let e = entries.values.first(where: { $0.type == "scx" }) else { return nil }
        return ScriptExtensions(e.table, e.locales, kind: e.code, name: e.kind)
    }
}

extension PropertySource {
    // Decision 144.
    /// The properties that the data of the app has: the source of the property patterns and the
    /// transliteration rules that the app's calls read at run time. The data tool chooses which properties the data has
    /// (only those that the app's patterns and transliterators need) and writes their list into the hook
    /// `icu4s_property_source_hook`, so that the app links only those.
    public static var shipped: PropertySource { shippedSource }
}

/// The source of the hook's list, made once.
private let shippedSource: PropertySource = {
    let list = icu4s_property_source_hook()
    var rows: [(property: Int, code: Int, kind: String, type: String, table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>)] = []
    if let tables = list.tables {
        for i in 0..<Int(list.count) {
            let code = Int(tables[i].code)
            guard let entry = PropertySource.catalog[code] else { continue }
            rows.append((entry.property, code, entry.kind, entry.type, tables[i].table, list.locales))
        }
    }
    return PropertySource(rows)
}()
