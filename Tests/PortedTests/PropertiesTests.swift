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
            let property = Property(rawValue: Int32(row.property))!
            for alias in names.names(of: property) where !alias.isEmpty {
                for variant in [alias, alias.uppercased(), alias.lowercased(), alias.replacingOccurrences(of: "_", with: " "), alias.replacingOccurrences(of: "_", with: "-")] {
                    #expect(names.property(named: variant) == property, "\(variant)")
                    checked += 1
                }
            }
        }
        #expect(names.value(named: "Lu", of: .generalCategory) == 1 && names.value(named: "uppercase letter", of: .generalCategory) == 1)
        #expect(names.value(named: "Greek", of: .script) == 14 && names.value(named: "grek", of: .script) == 14)
        #expect(names.names(of: 14, property: .script).prefix(2) == ["Grek", "Greek"])
        #expect(names.names(of: .generalCategory).prefix(2) == ["gc", "General_Category"])
        #expect(names.property(named: "Script_Extensions") == .scriptExtensions)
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
        #expect(extensions.scripts(0x640)?.contains(.arabic) == true && extensions.scripts(0x41) == nil)   // U+0640 ARABIC TATWEEL: Arab, Syrc, ...
    }

    /// The typed values (decision 146): the generated constants have ICU4C's numbers (its C headers uchar.h and
    /// uscript.h), and a typed map gives them.
    @Test func typedValues() {
        #expect(GeneralCategory.uppercaseLetter.rawValue == 1 && GeneralCategory.decimalNumber.rawValue == 9)   // U_UPPERCASE_LETTER, U_DECIMAL_DIGIT_NUMBER
        #expect(Script.arabic.rawValue == 2 && Script.greek.rawValue == 14 && Script.han.rawValue == 17)       // USCRIPT_ARABIC, _GREEK, _HAN
        #expect(Block.basicLatin.rawValue == 1 && Block.greekAndCoptic.rawValue == 8)                         // UBLOCK_BASIC_LATIN, UBLOCK_GREEK
        #expect(LineBreak.alphabetic.rawValue == 2 && LineBreak.ideographic.rawValue == 14)                   // U_LB_ALPHABETIC, U_LB_IDEOGRAPHIC
        #expect(WordBreak.aLetter.rawValue == 1 && GraphemeClusterBreak.extend.rawValue == 3)                 // U_WB_ALETTER, U_GCB_EXTEND
        #expect(NormalizationQuickCheck.maybe.rawValue == 2 && CanonicalCombiningClass.virama.rawValue == 9)
        func map<V: RawRepresentable & Sendable>(_ name: String, _ type: V.Type) -> PropertyMap<V> where V.RawValue == Int32 {
            let k = kind(name)
            return PropertyMap(CodePointMap(k.table, k.locales, kind: k.code, name: name, property: k.property))
        }
        let gc = map("properties/gc", GeneralCategory.self), sc = map("properties/sc", Script.self), lb = map("properties/lb", LineBreak.self)
        #expect(gc.value("A") == .uppercaseLetter && gc.value("7") == .decimalNumber)
        #expect(sc.value("α") == .greek && sc.value("ب") == .arabic && sc.value("一") == .han && sc.value(" ") == .common)
        #expect(lb.value("一") == .ideographic && lb.value("a") == .alphabetic)
        #expect(gc.ranges(of: .uppercaseLetter).first == 0x41...0x5A)
        #expect(map("properties/ccc", CanonicalCombiningClass.self).value("\u{94D}") == .virama)   // DEVANAGARI SIGN VIRAMA
        // A value that ICU4C does not name has no constant, but works (the C enums are open).
        #expect(CanonicalCombiningClass(rawValue: 2)?.rawValue == 2)
        #expect(map("properties/ccc", CanonicalCombiningClass.self).value("\u{1DCE}").rawValue == 214)   // COMBINING OGONEK ABOVE
    }

    /// The properties themselves (decision 151): ICU4C's UProperty numbers (uchar.h), every kind of the data has one.
    @Test func typedProperties() {
        #expect(Property.alphabetic.rawValue == 0 && Property.whiteSpace.rawValue == 31)             // UCHAR_ALPHABETIC, UCHAR_WHITE_SPACE
        #expect(Property.bidiClass.rawValue == 0x1000 && Property.generalCategory.rawValue == 0x1005)   // UCHAR_BIDI_CLASS, UCHAR_GENERAL_CATEGORY
        #expect(Property.script.rawValue == 0x100A && Property.generalCategoryMask.rawValue == 0x2000)  // UCHAR_SCRIPT, UCHAR_GENERAL_CATEGORY_MASK
        #expect(Property.numericValue.rawValue == 0x3000 && Property.age.rawValue == 0x4000)           // UCHAR_NUMERIC_VALUE, UCHAR_AGE
        #expect(Property.scriptExtensions.rawValue == 0x7000)                                          // UCHAR_SCRIPT_EXTENSIONS
        #expect(set("properties/WSpace").property == .whiteSpace && map("properties/gc").property == .generalCategory)
        // Each property of the data is named by a constant of the enum, as its kind's long name.
        let header = (try? String(contentsOfFile: LoadedData.checkout + "/Sources/CData/include/PropertyValues.h", encoding: .utf8)) ?? ""
        let numbers = Set(header.split(separator: "\n").filter { $0.hasPrefix("    icu4s_uproperty_") }
            .compactMap { Int($0.split(separator: "= ")[1].prefix { $0 != "," }) })
        #expect(numbers.count > 110)
        for row in Registry.propertyKinds where row.type != "names" {
            #expect(numbers.contains(row.property), "\(row.kind)")
        }
    }
}

/// The runs of a property's values (S2, 2026-11-24: sets of a property are made from them, not from a lookup of every
/// code point) against the value of each code point, for every enumerated property of the data: in order, covering all
/// code points, each run of one value, two runs next to each other of different values.
@Suite struct PropertyRunsTests {
    @Test func runsAreTheValuesOfEachCodePoint() {
        var wrong: [String] = []
        for row in Registry.propertyKinds where row.type == "int" {
            let m = map(row.kind)
            var next: UInt32 = 0, previous: Int? = nil
            m.forEachRun { first, last, value in
                if first != next || last < first || value == previous { wrong.append("\(row.kind): run \(first)...\(last)") }
                for c in first...last where m.value(c) != value {
                    wrong.append("\(row.kind): U+\(String(c, radix: 16)) \(m.value(c)) in a run of \(value)")
                    break
                }
                (next, previous) = (last &+ 1, value)
            }
            if next != 0x110000 { wrong.append("\(row.kind): the runs end at \(next)") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
    }
}
