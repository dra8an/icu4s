// The properties of the app's data by their codes, made into sets and maps when a pattern or a rule names them at run
// time (decision 144). A module of its own (the review of 2026-12-02, item 9): only apps that parse property patterns or
// transliteration rules carry it.

import Core
import CData
import UnicodeProperties
import UnicodePropertyNames
internal import Synchronization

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
