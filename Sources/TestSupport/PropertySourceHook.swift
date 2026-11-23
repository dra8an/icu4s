// The hook of the properties that the data has (decision 144) for the tests and icu4s-verify: their data is the full
// pack, so the hook lists every property of it. In an app, the data tool writes this function with the properties
// that the app needs.

import CData
import DataKit

/// The list of the hook, made once (its tables must stay at their places).
nonisolated(unsafe) private let propertyList: (tables: UnsafeMutablePointer<icu4s_property_table>, count: Int32, locales: UnsafePointer<UInt8>) = {
    let rows = Registry.propertyKinds
    let tables = UnsafeMutablePointer<icu4s_property_table>.allocate(capacity: rows.count)
    for (i, row) in rows.enumerated() {
        tables[i] = icu4s_property_table(code: Int32(row.code), table: full.table(row.kind).table)
    }
    return (tables, Int32(rows.count), full.table(rows[0].kind).locales)
}()

@_cdecl("icu4s_property_source_hook")
public func icu4sPropertySourceHook() -> icu4s_property_list {
    icu4s_property_list(count: propertyList.count, tables: UnsafePointer(propertyList.tables), locales: propertyList.locales)
}
