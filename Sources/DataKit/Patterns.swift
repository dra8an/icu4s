// The sets of an app's literal patterns (decision 144): the kind unicodeset/patterns has no values in the pack; the data
// tool resolves each pattern that the app writes as a literal (UnicodeSet(pattern: "[[:L:]&[:Greek:]]")) with the
// properties of the pack, so that the app needs no property for it.

import Core
import UnicodeProperties
import UnicodeSets
import UnicodeNames
import UnicodePropertySource

extension DataSet {
    /// unicodeset/patterns: the set of each pattern, as a pattern without properties ("<pattern>\t<set>"), keyed by the
    /// hash of the pattern. A pattern that is not valid gets no value (the app's call then fails as before).
    public func resolvedPatterns(_ patterns: [String]) throws -> Table {
        let source = try propertySource()
        // \N{...} in a literal pattern: the names of the pack (decision 177); the app needs none.
        if let names = tables["properties/na"]?.entries["und"]?[0] {
            let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: names.count, alignment: 16)
            buffer.copyBytes(from: names)
            CharacterNames(UnsafeRawBufferPointer(buffer)).install()
        }
        var root: [Int: [UInt8]] = [:]
        for pattern in patterns {
            guard let set = try? UnicodeSet(pattern: pattern, properties: source) else { continue }
            let key = Registry.transliterationKey(pattern)
            if root[key] != nil { continue }    // a collision of hashes: the second pattern is read at run time
            root[key] = Array((pattern + "\t" + set.pattern).utf8)
        }
        var table = Table(kind: Registry.patternKind)
        if !root.isEmpty { table.entries["und"] = root }
        return table
    }

    /// Every property of this data, as the tables that an app would have (kept for the run of the tool).
    func propertySource() throws -> PropertySource {
        func copy(_ bytes: [UInt8]) -> UnsafePointer<UInt8> {
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
            buffer.initialize(from: bytes, count: bytes.count)
            return UnsafePointer(buffer)
        }
        let list = copy(locales.bytes())
        return PropertySource(try Registry.propertyKinds.compactMap { row in
            guard let table = tables[row.kind] else { return nil }
            return (row.property, row.code, row.kind, row.type, copy(try table.bytes(locales)), list)
        })
    }
}
