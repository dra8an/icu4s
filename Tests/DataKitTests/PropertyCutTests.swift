// The properties that an app gets for its patterns and transliterators (decision 144): before it, every app that made a
// UnicodeSet from a pattern or a transliterator shipped all 107 property kinds (637 KB); Scripts/app-size.py measures
// the apps (Verification/benchmarks/app-size-before.txt and app-size-after.txt).

import Foundation
import Testing
@testable import DataKit
import UnicodeSets
import UnicodeProperties
import UnicodePropertySource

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
        // As the whole argument only (the code review of 2026-12-02): not a literal that the code continues.
        #expect(Tool.stringLiteral(#""windows-" + code)"#, wholeArgument: true) == nil)
        #expect(Tool.stringLiteral(#""windows-1252" , names: n)"#, wholeArgument: true) == "windows-1252")
        #expect(Tool.stringLiteral("\"[:Lu:]\"\n  )", wholeArgument: true) == "[:Lu:]")
        #expect(Tool.stringLiteral(##"#"[a]"# + b)"##, wholeArgument: true) == nil)
    }

    @Test func theScanOfTheAppsSources() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("icu4s-pattern-scan-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try FileManager.default.createDirectory(atPath: folder + "/Sources/App", withIntermediateDirectories: true)
        let file = folder + "/Sources/App/main.swift"
        try #"let a = try UnicodeSet(pattern: "[:Lu:]")\nlet b = try! UnicodeSet( pattern: "[[:L:]&[:Greek:]]" )\n"#
            .replacingOccurrences(of: "\\n", with: "\n").write(toFile: file, atomically: true, encoding: .utf8)
        var scan = try Tool.patternLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData")
        #expect(scan.patterns == ["[:Lu:]", "[[:L:]&[:Greek:]]"] && scan.allLiteral)
        // One pattern made at run time: all properties.
        try "let c = try UnicodeSet(pattern: CommandLine.arguments[1])\n".write(toFile: folder + "/Sources/App/more.swift", atomically: true, encoding: .utf8)
        scan = try Tool.patternLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData")
        #expect(!scan.allLiteral)
        // An emoji and CRLF line endings before the call: the match's UTF-16 range, converted (the code review of
        // 2026-11-29: counted as Characters, the start moved past the quote).
        try FileManager.default.removeItem(atPath: folder + "/Sources/App/more.swift")
        try "// 😀 a comment\r\nlet d = try UnicodeSet(pattern: \"[:Greek:]\")\r\n".write(toFile: folder + "/Sources/App/more.swift", atomically: true, encoding: .utf8)
        scan = try Tool.patternLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData")
        #expect(scan.patterns == ["[:Lu:]", "[[:L:]&[:Greek:]]", "[:Greek:]"] && scan.allLiteral)
        // A target with a folder of its own, outside Sources, is read too; the data target's folder is not.
        try FileManager.default.createDirectory(atPath: folder + "/App2", withIntermediateDirectories: true)
        try "let e = try UnicodeSet(pattern: name)\n".write(toFile: folder + "/App2/main.swift", atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(atPath: folder + "/Sources/AppData", withIntermediateDirectories: true)
        try "let f = try UnicodeSet(pattern: other)\n".write(toFile: folder + "/Sources/AppData/x.swift", atomically: true, encoding: .utf8)
        scan = try Tool.patternLiterals(in: [folder + "/Sources/App", folder + "/Sources/AppData"], dataTarget: "AppData")
        #expect(scan.allLiteral)
        scan = try Tool.patternLiterals(in: [folder + "/App2", folder + "/Sources/App"], dataTarget: "AppData")
        #expect(!scan.allLiteral)
    }

    // The review of 2026-12-02: an app that opened windows-1252 got all the tables of converters (5 MB).
    @Test func theScanOfTheConvertersThatTheAppNames() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("icu4s-converter-scan-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try FileManager.default.createDirectory(atPath: folder + "/Sources/App", withIntermediateDirectories: true)
        try #"let a = Converter(named: "windows-1252")!\nlet b = Converter( named: "ISO-2022-JP", names: ConverterNames.table, tables: ConverterTables.table)\n"#
            .replacingOccurrences(of: "\\n", with: "\n").write(toFile: folder + "/Sources/App/main.swift", atomically: true, encoding: .utf8)
        var scan = try Tool.converterNameLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData")
        #expect(scan.names == ["windows-1252", "ISO-2022-JP"] && scan.allLiteral)
        // Each way of opening a converter that the tool cannot read: all the tables.
        for other in ["let c = Converter(named: CommandLine.arguments[1])", "let c = Converter(ccsid: 1252, names: ConverterNames.table)",
                      "let c = ConverterSelector()", "let c = Converter.available(names: ConverterNames.table, tables: nil)",
                      "let c: Converter? = .init(named: \"Shift_JIS\")", "let c = Converter(named: \"windows-\" + code)"] {
            try (other + "\n").write(toFile: folder + "/Sources/App/more.swift", atomically: true, encoding: .utf8)
            scan = try Tool.converterNameLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData")
            #expect(!scan.allLiteral, "\(other)")
        }
        // No call at all (the app opens converters some other way): not "all literal".
        try FileManager.default.removeItem(atPath: folder + "/Sources/App/more.swift")
        try "let x = 1\n".write(toFile: folder + "/Sources/App/main.swift", atomically: true, encoding: .utf8)
        #expect(try !Tool.converterNameLiterals(in: [folder + "/Sources/App"], dataTarget: "AppData").allLiteral)
    }

    // Overnight T25: the styles of the spelled-out numbers that the app's code names.
    @Test func theScanOfTheSpellOutStyles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("icu4s-spellout-scan-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try FileManager.default.createDirectory(atPath: folder + "/Sources/App", withIntermediateDirectories: true)
        func scan(_ code: String) throws -> (styles: [String], allKnown: Bool) {
            try (code + "\n").write(toFile: folder + "/Sources/App/main.swift", atomically: true, encoding: .utf8)
            return try Tool.spelloutStyles(in: [folder + "/Sources/App"], dataTarget: "AppData")
        }
        let cases: [(String, [String], Bool)] = [
            ("let f = SpelledOutNumberFormatter(locale: .de)", ["cardinal"], true),
            ("let f = SpelledOutNumberFormatter(.ordinal, gender: .feminine, locale: \"ru\")!", ["ordinal/feminine"], true),
            ("let f = SpelledOutNumberFormatter(.cardinal, grammaticalCase: .genitive, capitalization: .beginningOfSentence, locale: .pl)", ["cardinal/-/genitive"], true),
            ("let f = SpelledOutNumberFormatter(.cardinal, gender: .masculine, grammaticalCase: .instrumental, locale: x)", ["cardinal/masculine/instrumental"], true),
            ("let a = SpelledOutNumberFormatter(.year, locale: \"en\")\nlet b = SpelledOutNumberFormatter.init(.digitsOrdinal, gender: nil, locale: \"en\")", ["digitsOrdinal", "year"], true),
            ("let f = SpelledOutNumberFormatter(.ordinal, gender: g, locale: \"de\")", ["ordinal/*"], true),
            ("let f = SpelledOutNumberFormatter(style, locale: \"de\")", [], false),
            ("let f = try SpelledOutNumberFormatter(rules: \"%a: one;\", locale: \"en\")", [], true),
            ("let f: SpelledOutNumberFormatter? = .init(.ordinal, locale: \"de\")", ["ordinal"], true),
            ("let f: SpelledOutNumberFormatter? = .init(locale: \"de\")\nlet g = SpelledOutNumberFormatter(.year, locale: \"de\")", ["cardinal", "year"], true),
            ("let make = SpelledOutNumberFormatter.init\nlet g = SpelledOutNumberFormatter(.year, locale: \"de\")", ["year"], false),
            ("let x = 1", [], false),
        ]
        for (code, styles, allKnown) in cases {
            let found = try scan(code)
            #expect(found.styles == styles && found.allKnown == allKnown, "\(code): \(found)")
        }
        // The styles of a manifest or the configuration.
        for good in ["cardinal", "ordinal/feminine", "cardinal/-/genitive", "cardinal/*/*", "digitsOrdinal"] { #expect(SpelloutStyles.isValid(good), "\(good)") }
        for bad in ["", "cardinals", "ordinal/female", "cardinal/-/genitiv", "cardinal/-/-/-"] { #expect(!SpelloutStyles.isValid(bad), "\(bad)") }
    }

    @Test func theHookListsTheShippedProperties() {
        let none = Tool.propertyHook([])
        #expect(none.contains("icu4s_property_list list = { 0, 0, icu4s_locales_v1 }") && !none.contains("icu4s_properties_"))
        let two = Tool.propertyHook(["properties/sc", "properties/gc"])
        #expect(two.contains("{ 181, icu4s_properties_gc_v1 },\n  { 186, icu4s_properties_sc_v1 }"))
    }
}

/// Typed transliterator identifiers (decision 147): the header's values refer to anchors whose names the data tool
/// computes the same way, so that it sees which transliterators the code names.
@Suite struct TransliteratorIdentifierTests {
    @Test func theHeaderAndTheToolAgree() throws {
        let header = try String(contentsOfFile: checkout + "/Sources/CData/include/CData.h", encoding: .utf8)
        let lines = header.split(separator: "\n").filter { $0.hasPrefix("extern const char icu4s_translit_") }
        let ids = full.tables["transliteration"]!.transliterators
        #expect(lines.count == ids.count && ids.count == 758)
        for line in lines {
            // extern const char icu4s_translit_0380f72c[];   // Greek-Latin
            let symbol = line.split(separator: " ")[3].dropLast(3)
            let identifier = String(line.split(separator: "//", maxSplits: 1)[1].dropFirst())
            #expect(Registry.transliteratorSymbol(identifier) == symbol, "\(identifier)")
        }
        #expect(Registry.transliteratorSymbol("Greek-Latin") == "icu4s_translit_0380f72c")
        #expect(header.contains(#"ICU4S_NAME("getter:TransliteratorIdentifier.greekLatin()")"#))
    }
}
