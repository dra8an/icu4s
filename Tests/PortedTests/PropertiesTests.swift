// Tests of the module UnicodeProperties (decision 132): the names of properties and values with the loose matching of
// UAX #44 (as ICU4C's u_getPropertyEnum and u_getPropertyValueEnum; cucdtst.c TestPropertyNames, TestPropertyValues in
// part), and known values (ucdtest.cpp, cucdtst.c in part). Every property of every code point is compared with ICU4C
// by Scripts/verify-icu4c.sh properties.

import Testing
import Core
import UnicodeProperties
import DataKit
import TestSupport

private func kind(_ name: String) -> (code: Int, property: Int, table: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>) {
    let row = Registry.propertyKinds.first { $0.kind == name }!
    let (table, locales) = full.table(name)
    return (row.code, row.property, table, locales)
}

private func set(_ name: String) -> CodePointSet {
    let k = kind(name)
    return CodePointSet(k.table, k.locales, kind: k.code, name: name, property: k.property)
}

private func map(_ name: String) -> CodePointMap {
    let k = kind(name)
    return CodePointMap(k.table, k.locales, kind: k.code, name: name, property: k.property)
}

private let names: PropertyNames = {
    let k = kind("properties/names")
    return PropertyNames(k.table, k.locales, kind: k.code, name: "properties/names")
}()

@Suite struct PropertyTests {
    /// Every alias of every property and value finds its number again, also in other case and with spaces or hyphens.
    @Test func TestPropertyNames() {
        var checked = 0
        for row in Registry.propertyKinds where row.type != "names" {
            for alias in names.names(of: row.property) where !alias.isEmpty {
                for variant in [alias, alias.uppercased(), alias.lowercased(), alias.replacingOccurrences(of: "_", with: " "), alias.replacingOccurrences(of: "_", with: "-")] {
                    #expect(names.property(named: variant) == row.property, "\(variant)")
                    checked += 1
                }
            }
        }
        #expect(names.value(named: "Lu", of: 0x1005) == 1 && names.value(named: "uppercase letter", of: 0x1005) == 1)
        #expect(names.value(named: "Greek", of: 0x100A) == 14 && names.value(named: "grek", of: 0x100A) == 14)
        #expect(names.names(of: 14, property: 0x100A).prefix(2) == ["Grek", "Greek"])
        #expect(names.property(named: "no such property") == nil)
        #expect(checked > 500)
    }

    @Test func knownValues() {
        #expect(set("properties/WSpace").contains(0x20) && !set("properties/WSpace").contains(0x41))
        #expect(set("properties/Alpha").contains(0x41) && !set("properties/Alpha").contains(0x31))
        #expect(set("properties/WSpace").ranges.first == 0x9...0xD)
        #expect(map("properties/gc").value(0x41) == 1)          // U_UPPERCASE_LETTER
        #expect(map("properties/sc").value(0x3B1) == 14)        // USCRIPT_GREEK
        #expect(map("properties/ea").value(0x4E00) == 5)        // U_EA_WIDE
        let k = kind("properties/nv")
        let numbers = NumericValues(k.table, k.locales, kind: k.code, name: "properties/nv")
        #expect(numbers.value(0xBD) == 0.5 && numbers.value(0x661) == 1 && numbers.value(0x41) == nil)
        let x = kind("properties/scx")
        let extensions = ScriptExtensions(x.table, x.locales, kind: x.code, name: "properties/scx")
        #expect(extensions.scripts(0x640)?.contains(2) == true && extensions.scripts(0x41) == nil)   // U+0640 ARABIC TATWEEL: Arab, Syrc, ...
    }
}
