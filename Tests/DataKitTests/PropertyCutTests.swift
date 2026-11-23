// The properties that an app gets for its patterns and transliterators (decision 144): before it, every app that made a
// UnicodeSet from a pattern or a transliterator shipped all 107 property kinds (637 KB); Scripts/app-size.py measures
// the apps (Verification/benchmarks/app-size-before.txt and app-size-after.txt).

import Foundation
import Testing
@testable import DataKit
import UnicodeSets
import UnicodeProperties

@Suite struct PropertyCutTests {
    let translit = full.tables["transliteration"]!

    @Test func transliteratorsNeedOnlyTheirProperties() {
        // Before: every transliterator shipped all property kinds. Now only those that it reads.
        #expect(translit.transliterationProperties("Greek-Latin") == [])
        #expect(translit.transliterationProperties("Latin-ASCII") == [])
        #expect(translit.transliterationProperties("Any-Lower") == ["properties/CI", "properties/Cased"])
        #expect(translit.transliterationProperties("Any-Title") == ["properties/CI", "properties/Cased"])
        // Any-Latin: the script of each run, and Thai-Latin's word breaks (the general category).
        #expect(translit.transliterationProperties("Any-Latin") == ["properties/gc", "properties/sc"])
        // Hex-Any reads digits of any script (u_digit).
        #expect(translit.transliterationProperties("Hex-Any") == ["properties/gc", "properties/nv"])
        // Not an identifier of the data: the tool then ships all properties.
        #expect(translit.transliterationProperties("Greek-Latin; Latin-ASCII") == nil)
    }

    @Test func theCutHasTheResolvedSetsAndTheScriptNames() {
        let cut = translit.cutTransliteration(["Greek-Latin"])
        let root = cut.entries["und"]!
        for name in ["set:[:Greek:]", "set:[:L:]", "set:[:Lu:]", "scripts", "likely"] {
            #expect(root[Registry.transliterationKey(name)] != nil, "\(name)")
        }
        // The sets of other rules are not in it.
        #expect(root[Registry.transliterationKey("set:[:Arabic:]")] == nil)
    }

    @Test func aLiteralPatternIsResolvedByTheTool() throws {
        let table = try full.resolvedPatterns(["[[:L:]&[:Greek:]]", "[a-z]", "[:NoSuchProperty:]"])
        let root = table.entries["und"]!
        #expect(root.count == 2)    // the pattern that is not valid gets no value
        let value = String(decoding: root[Registry.transliterationKey("[[:L:]&[:Greek:]]")]!, as: UTF8.self)
        let fields = value.split(separator: "\t", maxSplits: 1).map(String.init)
        #expect(fields[0] == "[[:L:]&[:Greek:]]")
        // The set as a pattern without properties: the same set, read with no property at all.
        let resolved = try UnicodeSet(pattern: fields[1], properties: PropertySource([]))
        let direct = try UnicodeSet(pattern: "[[:L:]&[:Greek:]]", properties: full.propertySource())
        #expect(resolved.ranges == direct.ranges)
        #expect(resolved.count == 352)
    }

    @Test func swiftStringLiterals() {
        #expect(Tool.stringLiteral(#""[[:L:]&[:Greek:]]").count"#) == "[[:L:]&[:Greek:]]")
        #expect(Tool.stringLiteral(#""[\\p{Lu}\u{3B1}\"]")"#) == "[\\p{Lu}\u{3B1}\"]")
        #expect(Tool.stringLiteral(##"#"[\p{Lu}]"#)"##) == "[\\p{Lu}]")
        #expect(Tool.stringLiteral(#""[\(name)]")"#) == nil)          // an interpolation
        #expect(Tool.stringLiteral(#"pattern)"#) == nil)              // a variable
        #expect(Tool.stringLiteral("\"\"\"\n[a]\n\"\"\")") == nil)    // multi-line
        #expect(Tool.stringLiteral(##"#"[\#(name)]"#)"##) == nil)     // an escape in a raw string
    }

    @Test func theScanOfTheAppsSources() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("icu4s-pattern-scan-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try FileManager.default.createDirectory(atPath: folder + "/Sources/App", withIntermediateDirectories: true)
        let file = folder + "/Sources/App/main.swift"
        try #"let a = try UnicodeSet(pattern: "[:Lu:]")\nlet b = try! UnicodeSet( pattern: "[[:L:]&[:Greek:]]" )\n"#
            .replacingOccurrences(of: "\\n", with: "\n").write(toFile: file, atomically: true, encoding: .utf8)
        var scan = try Tool.patternLiterals(in: folder, dataTarget: "AppData")
        #expect(scan.patterns == ["[:Lu:]", "[[:L:]&[:Greek:]]"] && scan.allLiteral)
        // One pattern made at run time: all properties.
        try "let c = try UnicodeSet(pattern: CommandLine.arguments[1])\n".write(toFile: folder + "/Sources/App/more.swift", atomically: true, encoding: .utf8)
        scan = try Tool.patternLiterals(in: folder, dataTarget: "AppData")
        #expect(!scan.allLiteral)
    }

    @Test func theHookListsTheShippedProperties() {
        let none = Tool.propertyHook([])
        #expect(none.contains("icu4s_property_list list = { 0, 0, icu4s_locales_v1 }") && !none.contains("icu4s_properties_"))
        let two = Tool.propertyHook(["properties/sc", "properties/gc"])
        #expect(two.contains("{ 181, icu4s_properties_gc_v1 },\n  { 186, icu4s_properties_sc_v1 }"))
    }
}
