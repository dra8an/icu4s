// Tests of the module UnicodeProperties (decision 132): the names of properties and values with the loose matching of
// UAX #44 (as ICU4C's u_getPropertyEnum and u_getPropertyValueEnum; cucdtst.c TestPropertyNames, TestPropertyValues in
// part), and known values (ucdtest.cpp, cucdtst.c in part). Every property of every code point is compared with ICU4C
// by Scripts/verify-icu4c.sh properties.

import Foundation
import Testing
import Core
import UnicodeProperties
import UnicodeSets
import Bidi
import CaseMapping
@testable import Numbers
import DataKit
import TestSupport
import UnicodePropertySource
import UnicodePropertyNames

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

/// More tests of ICU4C's ucdtest.cpp (class UnicodeTest; the fallback of the run, 2026-11-25), with ICU4C's names and
/// expected values. Sets of a value are the ranges of the property's map.
private let patternSource = PropertySource(Registry.propertyKinds.map { row in
    let (table, locales) = full.table(row.kind)
    return (row.property, row.code, row.kind, row.type, table, locales)
})

/// A UnicodeSet of a pattern, with every property of the data.
private func propertyPattern(_ text: String) -> UnicodeSet { try! UnicodeSet(pattern: text, properties: patternSource) }

@Suite struct UnicodeTest {
    private func pattern(_ text: String) -> UnicodeSet { propertyPattern(text) }

    private func size(_ m: CodePointMap, _ value: Int) -> Int { m.ranges(of: value).reduce(0) { $0 + $1.count } }

    @Test func TestIndicPositionalCategory() {
        let inpc = map("properties/InPC")
        let na = size(inpc, Int(IndicPositionalCategory.notApplicable.rawValue))
        #expect(1_000_000 <= na && na <= 0x10FFFF - 500)
        let vol = size(inpc, Int(IndicPositionalCategory.visualOrderLeft.rawValue))
        #expect(19 <= vol && vol <= 100)
        #expect(inpc.value(0x08FF) == Int(IndicPositionalCategory.notApplicable.rawValue))
        #expect(inpc.value(0x0900) == Int(IndicPositionalCategory.top.rawValue))
        #expect(inpc.value(0x10A06) == Int(IndicPositionalCategory.overstruck.rawValue))
    }

    @Test func TestIndicSyllabicCategory() {
        let insc = map("properties/InSC")
        let other = size(insc, Int(IndicSyllabicCategory.other.rawValue))
        #expect(1_000_000 <= other && other <= 0x10FFFF - 500)
        let avagraha = size(insc, Int(IndicSyllabicCategory.avagraha.rawValue))
        #expect(16 <= avagraha && avagraha <= 100)
        #expect(insc.value(0x08FF) == Int(IndicSyllabicCategory.other.rawValue))
        #expect(insc.value(0x0900) == Int(IndicSyllabicCategory.bindu.rawValue))
        #expect(insc.value(0x11065) == Int(IndicSyllabicCategory.brahmiJoiningNumber.rawValue))
    }

    @Test func TestVerticalOrientation() {
        let vo = map("properties/vo")
        let r = size(vo, Int(VerticalOrientation.rotated.rawValue)), u = size(vo, Int(VerticalOrientation.upright.rawValue))
        let tu = size(vo, Int(VerticalOrientation.transformedUpright.rawValue))
        #expect(0xB0000 <= r && r <= 0xD0000)
        #expect(0x40000 <= u && u <= 0x60000)
        #expect(147 <= tu && tu <= 300)
        #expect(vo.value(0x0E01) == Int(VerticalOrientation.rotated.rawValue))
        #expect(vo.value(0x3008) == Int(VerticalOrientation.transformedRotated.rawValue))
        #expect(vo.value(0x33333) == Int(VerticalOrientation.upright.rawValue))
    }

    /// U+3000 and U+3012 have the Script_Extensions {Common} (no list of their own: their Script).
    @Test func TestDefaultScriptExtensions() {
        let x = kind("properties/scx")
        let extensions = ScriptExtensions(x.table, x.locales, kind: x.code, name: "properties/scx")
        let sc = map("properties/sc")
        for c: UInt32 in [0x3000, 0x3012] {
            #expect((extensions.scripts(c) ?? [Script(rawValue: Int32(sc.value(c)))!]) == [.common], "\(String(c, radix: 16))")
        }
    }

    @Test func TestIDSUnaryOperator() {
        let idsu = set("properties/IDSU")
        for (c, expected): (UInt32, Bool) in [(0x2FFC, false), (0x2FFD, false), (0x2FFE, true), (0x2FFF, true), (0x3000, false), (0x3001, false)] {
            #expect(idsu.contains(c) == expected, "\(String(c, radix: 16))")
        }
        #expect(idsu.ranges.reduce(0) { $0 + $1.count } == 2)
    }
    @Test func TestIDCompatMath() {
        let start = set("properties/ID_Compat_Math_Start"), cont = set("properties/ID_Compat_Math_Continue")
        for (c, expected): (UInt32, Bool) in [(0xB1, false), (0xB2, true), (0xB3, true), (0xB4, false), (0x207F, false), (0x2080, true), (0x208E, true),
                                              (0x208F, false), (0x2201, false), (0x2202, true), (0x1D6C1, true), (0x1D7C3, true), (0x1D7C4, false)] {
            #expect(cont.contains(c) == expected, "continue \(String(c, radix: 16))")
        }
        for (c, expected): (UInt32, Bool) in [(0xB2, false), (0x2080, false), (0x2201, false), (0x2202, true), (0x1D6C1, true), (0x1D7C3, true), (0x1D7C4, false)] {
            #expect(start.contains(c) == expected, "start \(String(c, radix: 16))")
        }
        let startSet = pattern("[:ID_Compat_Math_Start:]"), continueSet = pattern("[:ID_Compat_Math_Continue:]")
        #expect(startSet.count == 13 && continueSet.count == 43 && continueSet.isSuperset(of: startSet))
    }

    @Test func TestIDStatus() {
        let status = map("properties/ID_Status")
        let allowed = Int(IdentifierStatus.allowed.rawValue), restricted = Int(IdentifierStatus.restricted.rawValue)
        let cases: [(UInt32, Int)] = [(0x2F, restricted), (0x30, allowed), (0x3A, allowed), (0x3B, restricted), (0x03B1, allowed), (0x03D9, restricted),
                                      (0xAC00, allowed), (0xD800, restricted), (0xFE73, restricted), (0x1B03A, restricted), (0x30B3, allowed),
                                      (0x29D98, allowed), (0x10FFFF, restricted)]
        let allowedSet = pattern("[:Identifier_Status=Allowed:]")
        #expect(allowedSet.count >= 33_791)
        for (c, expected) in cases {
            #expect(status.value(c) == expected, "\(String(c, radix: 16))")
            #expect(allowedSet.contains(c) == (expected == allowed), "\(String(c, radix: 16))")
        }
    }

    @Test func TestBidiPairedBracketType() {
        let bpt = pattern("[:^bpt=n:]")
        #expect(!bpt.isEmpty)
        #expect(pattern("[:Bidi_M:]").isSuperset(of: bpt) && pattern("[:bc=ON:]").isSuperset(of: bpt))
        #expect(pattern("[:Ps:]").isSuperset(of: pattern("[:bpt=o:]")) && pattern("[:Pe:]").isSuperset(of: pattern("[:bpt=c:]")))
    }

    /// The binary values of Unicode 5.1: N, No, F, False and Y, Yes, T, True.
    @Test func TestBinaryValues() {
        let alpha = pattern("[:Alphabetic:]")
        for value in ["N", "No", "F", "False"] { #expect(pattern("[:Alphabetic=\(value):]").complemented() == alpha, "\(value)") }
        for value in ["Y", "Yes", "T", "True"] { #expect(pattern("[:Alphabetic=\(value):]") == alpha, "\(value)") }
    }
    @Test func TestEmojiProperties() {
        #expect(!set("properties/Emoji").contains(0x20) && set("properties/Emoji").contains(0x1F320))
        #expect(pattern("[:Emoji:]").count > 700)
        #expect(set("properties/EPres").contains(0x1F320))       // shooting star: Emoji_Presentation
        #expect(set("properties/EMod").contains(0x1F3FF))        // Fitzpatrick 6: Emoji_Modifier
        #expect(set("properties/EBase").contains(0x1F64B))       // happy person: Emoji_Modifier_Base
        #expect(set("properties/EComp").contains(0x2A))          // asterisk: Emoji_Component
        #expect(set("properties/ExtPict").contains(0xA9))        // copyright: Extended_Pictographic
    }

    /// [:Pattern_Syntax:] and [:Pattern_White_Space:] against the lists of ranges of ICU4C's test, and the white space
    /// against the Numbers module's isPatternWhiteSpace (ICU4C: its internal PatternProps).
    @Test func TestPatternProperties() {
        let syntax = pattern("[:Pattern_Syntax:]"), whiteSpace = pattern("[:Pattern_White_Space:]")
        let syntaxList = pattern("[!-/\\:-@\\[-\\^`\\{-~"
            + "\\u00A1-\\u00A7\\u00A9\\u00AB\\u00AC\\u00AE\\u00B0\\u00B1\\u00B6\\u00BB\\u00BF\\u00D7\\u00F7"
            + "\\u2010-\\u2027\\u2030-\\u203E\\u2041-\\u2053\\u2055-\\u205E\\u2190-\\u245F\\u2500-\\u2775"
            + "\\u2794-\\u2BFF\\u2E00-\\u2E7F\\u3001-\\u3003\\u3008-\\u3020\\u3030\\uFD3E\\uFD3F\\uFE45\\uFE46]")
        let whiteSpaceList = pattern("[\\u0009-\\u000D\\ \\u0085\\u200E\\u200F\\u2028\\u2029]")
        #expect(syntax == syntaxList)
        #expect(whiteSpace == whiteSpaceList)
        var byFunction = UnicodeSet()
        for c: UInt32 in 0...0xFFFF where NumberWriter.isPatternWhiteSpace(Unicode.Scalar(c) ?? " ") && Unicode.Scalar(c) != nil {
            byFunction.insert(c...c)
        }
        #expect(byFunction == whiteSpace)
    }
    /// Every binary property: in at the first and the last code point of its set, out just before and after.
    @Test func TestBinaryCharacterProperties() {
        for row in Registry.propertyKinds where row.type == "binary" {
            let s = set(row.kind)
            guard let first = s.ranges.first, let last = s.ranges.last else {
                #expect(!s.contains(0x20) && !s.contains(0x61) && !s.contains(0x4E00), "\(row.kind)")
                continue
            }
            if first.lowerBound > 0 { #expect(!s.contains(first.lowerBound - 1), "\(row.kind)") }
            #expect(s.contains(first.lowerBound) && s.contains(last.upperBound), "\(row.kind)")
            if last.upperBound < 0x10FFFF { #expect(!s.contains(last.upperBound + 1), "\(row.kind)") }
        }
    }

    /// Every enumerated property: the value of its first run in the middle of it, of the run with U+5000 at its end, and
    /// of U+0061, against the value of the code point (ICU4C: u_getIntPropertyMap and ucpmap_getRange).
    @Test func TestIntCharacterProperties() {
        for row in Registry.propertyKinds where row.type == "int" {
            let m = map(row.kind)
            var runs: [(first: UInt32, last: UInt32, value: Int)] = []
            m.forEachRun { runs.append(($0, $1, $2)) }
            guard let first = runs.first, let later = runs.first(where: { $0.first <= 0x5000 && 0x5000 <= $0.last }) else {
                Issue.record("no runs: \(row.kind)")
                continue
            }
            #expect(m.value(first.last / 2) == first.value, "\(row.kind)")
            #expect(m.value(later.last) == later.value, "\(row.kind)")
            #expect(runs.first(where: { $0.first <= 0x61 && 0x61 <= $0.last })?.value == m.value(0x61), "\(row.kind)")
        }
    }

    /// The code points that have Script_Extensions of their own: those whose extensions are not just their Script
    /// (ICU4C: its internal uprv_addScriptExtensionsCodePoints, compared over most assigned code points).
    @Test func TestScriptExtensionsCodePoints() {
        let x = kind("properties/scx")
        let extensions = ScriptExtensions(x.table, x.locales, kind: x.code, name: "properties/scx")
        let sc = map("properties/sc")
        let mostAssigned = pattern("[[^[:C:][:Unified_Ideograph:]][:Cf:]]")
        var own = UnicodeSet(), expected = UnicodeSet()
        for c: UInt32 in 0...0x10FFFF {
            if extensions.scripts(c) != nil { own.insert(c...c) }
            guard mostAssigned.contains(c) else { continue }
            let scripts = extensions.scripts(c) ?? [Script(rawValue: Int32(sc.value(c)))!]
            if scripts.count != 1 || scripts[0].rawValue != Int32(sc.value(c)) { expected.insert(c...c) }
        }
        #expect(own == expected)
    }
    /// The binary properties of DerivedCoreProperties.txt and DerivedNormalizationProps.txt (ICU4C's source/data/unidata)
    /// against the property sets, for every code point.
    @Test func TestAdditionalProperties() throws {
        let kinds = ["Math": "Math", "Alphabetic": "Alpha", "Lowercase": "Lower", "Uppercase": "Upper", "ID_Start": "IDS", "ID_Continue": "IDC",
                     "XID_Start": "XIDS", "XID_Continue": "XIDC", "Default_Ignorable_Code_Point": "DI", "Full_Composition_Exclusion": "Comp_Ex",
                     "Grapheme_Extend": "Gr_Ext", "Grapheme_Link": "Gr_Link", "Grapheme_Base": "Gr_Base", "Cased": "Cased", "Case_Ignorable": "CI",
                     "Changes_When_Lowercased": "CWL", "Changes_When_Uppercased": "CWU", "Changes_When_Titlecased": "CWT",
                     "Changes_When_Casefolded": "CWCF", "Changes_When_Casemapped": "CWCM", "Changes_When_NFKC_Casefolded": "CWKCF"]
        var derived: [String: UnicodeSet] = [:]
        let folder = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/"
        for file in ["DerivedCoreProperties.txt", "DerivedNormalizationProps.txt"] {
            for line in try String(contentsOfFile: folder + file, encoding: .utf8).split(separator: "\n") {
                let content = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
                let fields = content.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
                guard fields.count >= 2, kinds[fields[1]] != nil else { continue }
                let ends = fields[0].components(separatedBy: "..").compactMap { UInt32($0, radix: 16) }
                guard let first = ends.first else { continue }
                derived[fields[1], default: UnicodeSet()].insert(first...(ends.last ?? first))
            }
        }
        #expect(derived.count == kinds.count)
        for (name, kindName) in kinds {
            let fromFile = derived[name] ?? UnicodeSet()
            #expect(set("properties/" + kindName).ranges == fromFile.ranges, "\(name)")
        }
    }
    /// Properties of strings (u_stringHasBinaryProperty: a string has the property when the property's set contains it)
    /// and the sets of the emoji properties of strings.
    @Test func TestEmojiPropertiesOfStrings() {
        let ideographic = pattern("[:Ideographic:]"), basic = pattern("[:Basic_Emoji:]")
        let scotland = "\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}"
        let pilot = "\u{1F469}\u{1F3FF}\u{200D}\u{2708}\u{FE0F}"
        for (text, expected) in [("", false), ("L", false), ("\u{4E02}", true), ("\u{4E02}\u{4E02}", false), ("\u{1F6B2}", false), ("\u{23456}", true)] {
            #expect(ideographic.contains(text) == expected, "Ideographic \(text)")
        }
        for (text, expected) in [("", false), ("L", false), ("\u{4E02}", false), ("\u{1F6B2}", true), ("\u{1F6B2}\u{1F6B2}", false), ("\u{23456}", false),
                                 ("\u{23F1}", false), ("\u{23F1}\u{FE0F}", true), ("\u{1F43F}", false), ("\u{1F43F}\u{FE0F}", true), ("\u{1F43F}\u{FE0F}\u{FE0F}", false)] {
            #expect(basic.contains(text) == expected, "Basic_Emoji \(text)")
        }
        let keycaps = pattern("[:Emoji_Keycap_Sequence:]"), modified = pattern("[:RGI_Emoji_Modifier_Sequence:]")
        let flags = pattern("[:RGI_Emoji_Flag_Sequence:]"), tags = pattern("[:RGI_Emoji_Tag_Sequence:]")
        let combos = pattern("[:RGI_Emoji_ZWJ_Sequence:]"), rgi = pattern("[:RGI_Emoji:]")
        #expect(!keycaps.contains("4\u{FE0F}") && keycaps.contains("4\u{FE0F}\u{20E3}"))
        #expect(!flags.contains("\u{1F1E7}") && flags.contains("\u{1F1E7}\u{1F1EA}"))
        #expect(!tags.contains("\u{1F3F4}") && tags.contains(scotland))
        #expect(!modified.contains("\u{1F6B4}") && modified.contains("\u{1F6B4}\u{1F3FD}"))
        #expect(!combos.contains("\u{1F469}\u{1F3FF}\u{200D}") && combos.contains(pilot))
        for (text, expected) in [("\u{23F1}", false), ("\u{23F1}\u{FE0F}", true), ("\u{1F43F}", false), ("\u{1F43F}\u{FE0F}", true), ("4\u{FE0F}", false),
                                 ("4\u{FE0F}\u{20E3}", true), ("\u{1F1E7}", false), ("\u{1F1E7}\u{1F1EA}", true), ("\u{1F3F4}", true), (scotland, true),
                                 ("\u{1F6B4}", true), ("\u{1F6B4}\u{1F3FD}", true), ("\u{1F469}\u{1F3FF}\u{200D}", false), (pilot, true)] {
            #expect(rgi.contains(text) == expected, "RGI_Emoji \(text)")
        }
        var all = basic
        for other in [keycaps, modified, flags, tags, combos] { all.formUnion(other) }
        var basicOnlyCodePoints = basic, rgiOnlyCodePoints = rgi
        basicOnlyCodePoints.removeAllStrings()
        rgiOnlyCodePoints.removeAllStrings()
        #expect(basic.count > 1000 && keycaps.count == 12 && modified.count > 600 && flags.count > 250 && tags.count >= 3 && combos.count > 1300)
        #expect(rgi.count > 3000 && basicOnlyCodePoints.count > 1000 && !basic.multiCodePointStrings.isEmpty)
        for set in [keycaps, modified, flags, tags, combos] { #expect(set.ranges.isEmpty) }
        #expect(rgiOnlyCodePoints.count > 1000 && !rgi.multiCodePointStrings.isEmpty)
        #expect(rgiOnlyCodePoints == basicOnlyCodePoints)
        #expect(rgi.count == all.count && rgi == all)
    }
}

/// More tests of ICU4C's cucdtst.c (with cucdapi.c, the C API of the properties; the fallback of the run, 2026-11-25),
/// with ICU4C's names and expected values; the buffer and error-code parts of the C API are left out (decision 101).
@Suite struct CUnicodeTest {
    private let extensions: ScriptExtensions = {
        let x = kind("properties/scx")
        return ScriptExtensions(x.table, x.locales, kind: x.code, name: "properties/scx")
    }()
    private let sc = map("properties/sc")

    /// uscript_getScriptExtensions: the extensions, else the Script itself.
    private func scriptExtensions(_ c: UInt32) -> [Script] { extensions.scripts(c) ?? [Script(rawValue: Int32(sc.value(c)))!] }

    @Test func TestBinaryValues() {
        for value in ["N", "No", "F", "False"] { #expect(names.value(named: value, of: .alphabetic) == 0, "\(value)") }
        for value in ["Y", "Yes", "T", "True"] { #expect(names.value(named: value, of: .alphabetic) == 1, "\(value)") }
    }

    /// uscript_hasScript: whether a script is among a code point's Script_Extensions.
    @Test func TestHasScript() {
        let cases: [(UInt32, [Script: Bool])] = [
            (0x063F, [.common: false, .arabic: true, .syriac: false, .thaana: false]),
            (0x0640, [.common: false, .arabic: true, .syriac: true, .thaana: false]),
            (0x0650, [.inherited: false, .arabic: true, .syriac: true, .thaana: false]),
            (0x0660, [.common: false, .arabic: true, .syriac: false, .thaana: true]),
            (0xFDF2, [.common: false, .arabic: true, .syriac: false, .thaana: true])]
        for (c, expected) in cases {
            for (script, has) in expected { #expect(scriptExtensions(c).contains(script) == has, "\(String(c, radix: 16)) \(script)") }
        }
        #expect(!scriptExtensions(0x0640).contains { $0.rawValue == 0xAFFE })
    }

    @Test func TestGetScriptExtensions() {
        #expect(scriptExtensions(0x063F) == [.arabic])   // only a Script, no Script_Extensions
        let tatweel = scriptExtensions(0x0640)
        #expect(tatweel.count >= 3 && tatweel.contains(.arabic) && tatweel.contains(.syriac) && tatweel.contains(.mandaic))
        #expect(scriptExtensions(0xFDF2) == [.arabic, .thaana])
        let middleDot = scriptExtensions(0xFF65)
        #expect(middleDot.count == 6 && middleDot.first == .bopomofo && middleDot.last == .yi)
    }
    /// u_isMirrored, u_charMirror (Bidi_Mirroring_Glyph, from the Bidi module's properties) and u_getBidiPairedBracket.
    @Test func TestMirroring() {
        let (table, locales) = full.table("bidi")
        let bidi = BidiProperties(table: table, locales: locales)
        let mirrored = set("properties/Bidi_M")
        for c: UInt32 in [0x28, 0xBB, 0x2045, 0x232A] { #expect(mirrored.contains(c), "\(String(c, radix: 16))") }
        for c: UInt32 in [0x27, 0x61, 0x284, 0x3400] { #expect(!mirrored.contains(c), "\(String(c, radix: 16))") }
        let mirrors: [(UInt32, UInt32)] = [(0x3C, 0x3E), (0x5D, 0x5B), (0x208D, 0x208E), (0x3017, 0x3016), (0xBB, 0xAB), (0x2215, 0x29F5), (0x29F5, 0x2215),
                                           (0x2E, 0x2E), (0x6F3, 0x6F3), (0x301C, 0x301C), (0xA4AB, 0xA4AB),
                                           (0x2018, 0x2018), (0x201B, 0x201B), (0x301D, 0x301D)]   // Unicode Corrigendum #6
        for (c, mirror) in mirrors { #expect(bidi.mirror(c) == mirror, "\(String(c, radix: 16))") }
        // Bidi_Mirroring_Glyph round-trips; the paired bracket is the mirror where bpt is not None, else the character.
        let bpt = map("properties/bpt")
        for range in mirrored.ranges {
            for c in range {
                let mirror = bidi.mirror(c)
                #expect(bidi.mirror(mirror) == c, "\(String(c, radix: 16))")
                let pairedBracket = bpt.value(c) == 0 ? c : mirror
                #expect(bidi.bracketType(c) == 0 ? pairedBracket == c : pairedBracket == mirror)
            }
        }
    }
    /// The relations of property sets that ICU4C checks (the others it only logs).
    @Test func TestConsistency() {
        let cf = propertyPattern("[:Cf:]")
        #expect(cf.isDisjoint(with: propertyPattern("[:Dash:]")))
        #expect(cf.isDisjoint(with: propertyPattern("[:Alphabetic:]")))
        let mathBlocks = propertyPattern("[[:block=Mathematical Operators:][:block=Miscellaneous Mathematical Symbols-A:][:block=Miscellaneous Mathematical Symbols-B:][:block=Supplemental Mathematical Operators:][:block=Mathematical Alphanumeric Symbols:]]")
        let assigned = propertyPattern("[:Cn:]").complemented()
        #expect(mathBlocks.intersection(assigned) == mathBlocks.intersection(propertyPattern("[:Math:]")))
        #expect(propertyPattern("[:sc=Unknown:]") == propertyPattern("[[:Cn:][:Co:][:Cs:]]"))
    }
    /// Every line of CaseFolding.txt (ICU4C's source/data/unidata) against the full case folding, default and Turkic,
    /// for the code points to U+1FFFF; the ones it does not name fold to themselves. (icu4s has no simple folding of one
    /// code point, the S lines.)
    @Test func TestCaseFolding() throws {
        var common: [UInt32: [UInt32]] = [:], fullOnly: [UInt32: [UInt32]] = [:], turkic: [UInt32: [UInt32]] = [:]
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/CaseFolding.txt"
        for line in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 3, let c = UInt32(fields[0], radix: 16) else { continue }
            let mapping = fields[2].split(separator: " ").compactMap { UInt32($0, radix: 16) }
            switch fields[1] {
            case "C": common[c] = mapping
            case "F": fullOnly[c] = mapping
            case "T": turkic[c] = mapping
            default: break
            }
        }
        #expect(common.count > 1000 && fullOnly.count > 100 && turkic.count == 2)
        let mapper = full.caseMapData.caseMapper()
        var wrong: [String] = []
        for c: UInt32 in 0...0x1FFFF {
            guard let scalar = Unicode.Scalar(c) else { continue }
            let expected = fullOnly[c] ?? common[c] ?? [c]
            if !mapper.fold(String(scalar)).unicodeScalars.map(\.value).elementsEqual(expected) { wrong.append(String(c, radix: 16)) }
            if !mapper.fold(String(scalar), turkic: true).unicodeScalars.map(\.value).elementsEqual(turkic[c] ?? expected) { wrong.append("T " + String(c, radix: 16)) }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(8))")
    }
    /// Numeric_Type and the numeric value of code points (UnicodeData.txt, DerivedNumericValues.txt).
    @Test func TestNumericProperties() {
        let k = kind("properties/nv")
        let numbers = NumericValues(k.table, k.locales, kind: k.code, name: "properties/nv")
        let types = map("properties/nt")
        let cases: [(UInt32, Int, Double?)] = [
            (0x0F33, 3, -1.0/2.0),
            (0x0C66, 1, 0),
            (0x96f6, 3, 0),
            (0xa833, 3, 1.0/16.0),
            (0x2152, 3, 1.0/10.0),
            (0x2151, 3, 1.0/9.0),
            (0x1245f, 3, 1.0/8.0),
            (0x2150, 3, 1.0/7.0),
            (0x2159, 3, 1.0/6.0),
            (0x09f6, 3, 3.0/16.0),
            (0x2155, 3, 1.0/5.0),
            (0x00BD, 3, 1.0/2.0),
            (0x0031, 1, 1.0),
            (0x4e00, 3, 1.0),
            (0x58f1, 3, 1.0),
            (0x10320, 3, 1.0),
            (0x0F2B, 3, 3.0/2.0),
            (0x00B2, 2, 2.0),
            (0x5f10, 3, 2.0),
            (0x1813, 1, 3.0),
            (0x5f0e, 3, 3.0),
            (0x2173, 3, 4.0),
            (0x8086, 3, 4.0),
            (0x278E, 2, 5.0),
            (0x1D7F2, 1, 6.0),
            (0x247A, 2, 7.0),
            (0x7396, 3, 9.0),
            (0x1372, 3, 10.0),
            (0x216B, 3, 12.0),
            (0x16EE, 3, 17.0),
            (0x249A, 3, 19.0),
            (0x303A, 3, 30.0),
            (0x5345, 3, 30.0),
            (0x32B2, 3, 37.0),
            (0x1375, 3, 40.0),
            (0x10323, 3, 50.0),
            (0x0BF1, 3, 100.0),
            (0x964c, 3, 100.0),
            (0x217E, 3, 500.0),
            (0x2180, 3, 1000.0),
            (0x4edf, 3, 1000.0),
            (0x2181, 3, 5000.0),
            (0x137C, 3, 10000.0),
            (0x4e07, 3, 10000.0),
            (0x12432, 3, 216000.0),
            (0x12433, 3, 432000.0),
            (0x16B5E, 3, 1000000.0),
            (0x4ebf, 3, 100000000.0),
            (0x16B61, 3, 1000000000000.0),
            (0x61, 0, nil),
            (0x3000, 0, nil),
            (0xfffe, 0, nil),
            (0x10301, 0, nil),
            (0xe0033, 0, nil),
            (0x10ffff, 0, nil),
            (0x110000, 0, nil)]
        for (c, type, value) in cases {
            #expect(types.value(c) == type, "\(String(c, radix: 16))")
            if let value { #expect(abs((numbers.value(c) ?? .nan) - value) < 0.000001, "\(String(c, radix: 16))") } else { #expect(numbers.value(c) == nil, "\(String(c, radix: 16))") }
        }
    }
    /// uscript_getCode of script names: short names, long names in any case, the bounds, bogus names and names that are
    /// also language tags. (The locales of ICU4C's test, which give a locale's likely script, have no counterpart here.)
    @Test func TestUScriptCodeAPI() {
        let cases: [(String, Script?)] = [
            ("Hani", .han), ("Hang", .hangul), ("Hebr", .hebrew), ("Hira", .hiragana), ("Knda", .kannada), ("Kana", .katakana), ("Khmr", .khmer),
            ("Lao", .lao), ("Latn", .latin), ("Mlym", .malayalam), ("Mong", .mongolian),
            ("CYRILLIC", .cyrillic), ("DESERET", .deseret), ("DEVANAGARI", .devanagari), ("ETHIOPIC", .ethiopic), ("GEORGIAN", .georgian),
            ("GOTHIC", .gothic), ("GREEK", .greek), ("GUJARATI", .gujarati), ("COMMON", .common), ("INHERITED", .inherited),
            ("malayalam", .malayalam), ("mongolian", .mongolian), ("myanmar", .myanmar), ("ogham", .ogham), ("old-italic", .oldItalic),
            ("oriya", .oriya), ("runic", .runic), ("sinhala", .sinhala), ("syriac", .syriac), ("tamil", .tamil),
            ("telugu", .telugu), ("thaana", .thaana), ("thai", .thai), ("tibetan", .tibetan),
            ("tagb", .tagbanwa), ("arabic", .arabic),
            ("asfdasd", nil), ("5464", nil), ("12235", nil),
            ("zyyy", .common), ("YI", .yi),
            ("han", .han), ("mro", .mro), ("nko", .nko), ("old-hungarian", .oldHungarian), ("new-tai-lue", .newTaiLue)]
        for (name, expected) in cases {
            #expect(names.value(named: name, of: .script).flatMap { Script(rawValue: Int32($0)) } == expected, "\(name)")
        }
    }
    /// Every line of UnicodeData.txt (ICU4C's source/data/unidata): the general category, the canonical combining class,
    /// the bidi class, the decomposition type and Bidi_Mirrored. The ranges ("<CJK Ideograph, First>" to "Last") are
    /// checked for each code point, but for the decomposition type (Hangul syllables have theirs by algorithm).
    @Test func TestUnicodeData() throws {
        let gc = map("properties/gc"), ccc = map("properties/ccc"), bc = map("properties/bc"), dt = map("properties/dt")
        let mirrored = set("properties/Bidi_M")
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/UnicodeData.txt"
        var wrong: [String] = [], checked = 0, rangeStart: UInt32?
        for line in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") {
            let f = line.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            guard f.count >= 10, let c = UInt32(f[0], radix: 16) else { continue }
            if f[1].hasSuffix(", First>") { rangeStart = c; continue }
            let codePoints = f[1].hasSuffix(", Last>") ? (rangeStart ?? c)...c : c...c
            let category = names.value(named: f[2], of: .generalCategory), bidi = names.value(named: f[4], of: .bidiClass)
            var type = names.value(named: "none", of: .decompositionType)
            if !f[5].isEmpty {
                type = f[5].hasPrefix("<") ? names.value(named: String(f[5].dropFirst().prefix { $0 != ">" }), of: .decompositionType)
                                           : names.value(named: "canonical", of: .decompositionType)
            }
            for code in codePoints {
                checked += 1
                if gc.value(code) != category { wrong.append("gc \(f[0])") }
                if ccc.value(code) != Int(f[3]) { wrong.append("ccc \(f[0])") }
                if bc.value(code) != bidi { wrong.append("bc \(f[0])") }
                if codePoints.count == 1 && dt.value(code) != type { wrong.append("dt \(f[0])") }
                if mirrored.contains(code) != (f[9] == "Y") { wrong.append("Bidi_M \(f[0])") }
            }
        }
        #expect(checked > 280_000)
        #expect(wrong.isEmpty, "\(wrong.prefix(8))")
    }
    /// The table of TestAdditionalProperties (binary and enumerated properties of 320 code points), as ICU4C's numbers:
    /// Tests/Golden/cucdtst-additional-properties.tsv, made from the test's own table by
    /// Verification/cucdtst_additional_properties.sh (compiled against ICU4C's headers).
    @Test func TestAdditionalProperties() {
        var wrong: [String] = [], checked = 0
        for line in golden("cucdtst-additional-properties.tsv") {
            let f = line.split(separator: "\t").map(String.init)
            guard f.count == 4, let c = UInt32(f[1], radix: 16), let property = Int(f[2]), let value = Int(f[3]) else { continue }
            // An undefined UProperty (the last 2 rows) gives 0 in ICU4C; here it has no data.
            guard let row = Registry.propertyKinds.first(where: { $0.property == property && ($0.type == "binary" || $0.type == "int") }) else {
                if value != 0 { wrong.append("no property \(property)") }
                checked += 1
                continue
            }
            let made = row.type == "binary" ? (set(row.kind).contains(c) ? 1 : 0) : map(row.kind).value(c)
            if made != value { wrong.append("\(row.kind) U+\(f[1]): \(made) != \(value)") }
            checked += 1
        }
        #expect(checked == 320)
        #expect(wrong.isEmpty, "\(wrong.prefix(8))")
    }
}

/// ucdtest.cpp's TestPropertiesUsingPpucd (the fallback of the run, 2026-11-25): the sets of some properties against
/// ICU4C's ppucd.txt, read as ICU4C's PreparsedUCD (tools/toolutil/ppucd.cpp) reads it: a block line starts from the
/// defaults, a cp line inside a block from the block's values, an unassigned line inside a block from the defaults (it
/// changes every value the block set that now differs). Each line adds its range to a set when the property then has the
/// value, and removes it when it has another; a binary property is "Name" (yes) or "-Name" (no).
@Suite struct UnicodeTestPpucd {
    @Test func TestPropertiesUsingPpucd() throws {
        let path = LoadedData.checkout + "/experiments/02-icu4c-manifest/work/src/icu4c/source/data/unidata/ppucd.txt"
        let text = try String(contentsOfFile: path, encoding: .utf8)
        // The property as ppucd.txt names it, the value (nil: binary yes), and the set's pattern in icu4s.
        let props: [(String, String?, String)] = [
            ("IDSU", nil, "[:IDS_Unary_Operator:]"), ("ID_Compat_Math_Start", nil, "[:ID_Compat_Math_Start:]"),
            ("ID_Compat_Math_Continue", nil, "[:ID_Compat_Math_Continue:]"),
            ("NFD_QC", "N", "[:NFD_QC=N:]"), ("NFKD_QC", "N", "[:NFKD_QC=N:]"), ("NFC_QC", "N", "[:NFC_QC=N:]"), ("NFKC_QC", "N", "[:NFKC_QC=N:]"),
            ("NFC_QC", "M", "[:NFC_QC=M:]"), ("NFKC_QC", "M", "[:NFKC_QC=M:]"),
            ("InCB", "None", "[:InCB=None:]"), ("InCB", "Consonant", "[:InCB=Consonant:]"), ("InCB", "Extend", "[:InCB=Extend:]"),
            ("InCB", "Linker", "[:InCB=Linker:]"), ("MCM", nil, "[:Modifier_Combining_Mark:]")]
        // The value of a property on a line: "Y"/"N" for a binary one; nil when the line does not give it.
        func explicit(_ fields: ArraySlice<Substring>, _ name: String, binary: Bool) -> String? {
            for field in fields {
                if binary {
                    if field == name { return "Y" }
                    if field == "-" + name { return "N" }
                } else if field.hasPrefix(name + "=") {
                    return String(field.dropFirst(name.count + 1))
                }
            }
            return nil
        }
        var sets = [UnicodeSet](repeating: UnicodeSet(), count: props.count)
        var defaults = [String?](repeating: nil, count: props.count), block = defaults
        var blockSet = Set<Int>(), blockRange: ClosedRange<UInt32>? = nil
        for line in text.split(separator: "\n") {
            let fields = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].split(separator: ";", omittingEmptySubsequences: false)
            guard fields.count >= 2, ["defaults", "block", "cp", "unassigned"].contains(fields[0]) else { continue }
            let bounds = fields[1].components(separatedBy: "..").map { UInt32($0, radix: 16)! }
            let range = bounds[0]...(bounds.last!)
            let given = props.map { explicit(fields.dropFirst(2), $0.0, binary: $0.1 == nil) }
            let inside = blockRange.map { $0.contains(range.lowerBound) && $0.contains(range.upperBound) } ?? false
            var values = given, changed = Set(given.indices.filter { given[$0] != nil })
            switch fields[0] {
            case "defaults":
                for i in props.indices { values[i] = given[i] ?? (props[i].1 == nil ? "N" : nil) }
                defaults = values
            case "block":
                for i in props.indices { values[i] = given[i] ?? defaults[i] }
                (block, blockSet, blockRange) = (values, changed, range)
            case "cp":
                for i in props.indices { values[i] = given[i] ?? (inside ? block[i] : defaults[i]) }
            default:  // unassigned
                for i in props.indices { values[i] = given[i] ?? defaults[i] }
                if inside { changed = changed.union(blockSet).filter { values[$0] != block[$0] } }
            }
            for i in changed {
                if values[i] == (props[i].1 ?? "Y") { sets[i].formUnion(UnicodeSet(range)) } else { sets[i].subtract(UnicodeSet(range)) }
            }
        }
        for (i, (name, value, pattern)) in props.enumerated() {
            let icu4s = propertyPattern(pattern)
            #expect(!sets[i].isEmpty, "\(name)")
            #expect(icu4s.ranges == sets[i].ranges, "\(name)=\(value ?? "Yes"): ppucd-icu4s \(sets[i].subtracting(icu4s).ranges.prefix(5)), icu4s-ppucd \(icu4s.subtracting(sets[i]).ranges.prefix(5))")
        }
    }
}
