// The manifest, format 1. The same checks as manifest/test_manifest.py.

import Foundation
import Testing
@testable import DataKit

let example = """
{
  "manifest": 1,
  "locales": {"de": ["code"], "ja": ["code", "recording"], "sv": ["configuration"]},
  "kinds": {
    "names/regions": {"sources": ["code"]},
    "dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian"]}},
    "collation": {"sources": ["recording"], "locales": {"sv": ["recording"]}, "keys": {"type": ["standard"]}}
  }
}
"""

/// A small random number generator with a fixed start, so that a failure can be repeated.
struct Random {
    var state: UInt64
    mutating func next(_ bound: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 33) % UInt64(bound))
    }
    mutating func sample(_ items: [String], _ count: Int) -> [String] {
        var left = items, result: [String] = []
        for _ in 0..<min(count, items.count) { result.append(left.remove(at: next(left.count))) }
        return result
    }
}

@Suite struct ManifestTests {
    @Test func theExampleOfTheDocument() throws {
        let manifest = try Manifest(text: example)
        #expect(manifest.effectiveLocales("names/regions").keys.sorted() == ["de", "ja", "sv"])
        #expect(manifest.effectiveLocales("collation").keys.sorted() == ["sv"])
        #expect(try Manifest(text: manifest.written()) == manifest)
        #expect(try Manifest(text: manifest.written()).written() == manifest.written())
        #expect(manifest.written().hasSuffix("}\n"))
    }

    @Test func theWrittenForm() throws {
        let manifest = try Manifest(text: #"{"manifest": 1, "locales": {"sv": ["configuration"], "de": ["code"]}, "kinds": {"dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian"]}}, "lists": {}}}"#)
        #expect(manifest.written() == """
        {
          "kinds": {
            "dates/names": {
              "keys": {
                "calendar": [
                  "gregorian"
                ]
              },
              "sources": [
                "code"
              ]
            },
            "lists": {
              "sources": []
            }
          },
          "locales": {
            "de": [
              "code"
            ],
            "sv": [
              "configuration"
            ]
          },
          "manifest": 1
        }

        """)
        #expect(Manifest().written() == "{\n  \"kinds\": {},\n  \"locales\": {},\n  \"manifest\": 1\n}\n")
    }

    @Test func theFormOfTheNames() throws {
        #expect(try Manifest.canonicalLocale("de_at") == "de-AT")
        #expect(try Manifest.canonicalLocale("ZH-hant-hk") == "zh-Hant-HK")
        #expect(try Manifest.canonicalLocale("root") == "und")
        #expect(try Manifest.canonicalLocale("es_419") == "es-419")
        #expect(try Manifest.canonicalLocale("*") == "*")
        let twice = try Manifest(text: #"{"manifest": 1, "locales": {"de_AT": ["code"], "de-at": ["recording"]}}"#)
        #expect(twice.locales == ["de-AT": ["code", "recording"]])
    }

    @Test(arguments: [
        #"{"locales": {}}"#,                                                                                  // no version
        #"{"manifest": 2}"#,                                                                                  // a higher version
        #"{"manifest": 1, "kinds": {"names/planets": {}}}"#,                                                  // an unknown kind
        #"{"manifest": 1, "kinds": {"names/regions": {"keys": {"calendar": ["gregorian"]}}}}"#,               // a key that the kind does not have
        #"{"manifest": 1, "kinds": {"converters": {"locales": {"de": ["code"]}}}}"#,                          // locales for a kind that has none
        #"{"manifest": 1, "locales": {"d e": ["code"]}}"#,                                                    // a bad locale
        "not json",
    ]) func refused(_ text: String) {
        #expect(throws: ManifestError.self) { try Manifest(text: text) }
    }

    @Test func accepted() throws {
        let future = try Manifest(text: #"{"manifest": 1, "future": true, "kinds": {"names/regions": {"sources": ["code"], "size": 9}}}"#)
        #expect(future.written() == (try Manifest(text: #"{"manifest": 1, "kinds": {"names/regions": {"sources": ["code"]}}}"#)).written())
        #expect(try Manifest(text: #"{"manifest": 1, "kinds": {"x-icu4c/other": {"keys": {"table": ["fields"]}}}}"#).kinds["x-icu4c/other"] != nil)
        #expect(try Manifest(text: #"{"manifest": 1, "locales": {"de": ["plugin:v2"]}}"#).locales == ["de": ["plugin:v2"]])
    }

    @Test func theMergeOfTheDocument() throws {
        let first = try Manifest(text: example)
        let other = try Manifest(text: #"{"manifest": 1, "locales": {"fr": ["code"]}, "kinds": {"lists": {"sources": ["code"]}, "dates/names": {"sources": ["code"]}, "collation": {"sources": ["code"], "keys": {"type": ["phonebook"]}}}}"#)
        let merged = try Manifest.merge(first, other)
        #expect(merged.locales.keys.sorted() == ["de", "fr", "ja", "sv"])
        #expect(merged.effectiveLocales("names/regions").keys.sorted() == ["de", "ja", "sv"])
        #expect(merged.effectiveLocales("lists").keys.sorted() == ["fr"])
        #expect(merged.effectiveLocales("dates/names").keys.sorted() == ["de", "fr", "ja", "sv"])
        #expect(merged.kinds["dates/names"]!.locales == nil)
        #expect(merged.effectiveLocales("collation").keys.sorted() == ["fr", "sv"])
        #expect(merged.kinds["dates/names"]!.keys == nil)
        #expect(merged.kinds["collation"]!.keys == ["type": ["phonebook", "standard"]])
    }

    static let sources = ["code", "recording", "localizations", "configuration"]

    static func random(_ rng: inout Random) throws -> Manifest {
        var value = Manifest()
        for locale in rng.sample(["de", "ja", "sv", "fr", "es-MX", "zh-Hant", "und"], rng.next(5)) {
            try value.add(source: sources[rng.next(4)], locales: [locale])
        }
        for kind in rng.sample(Registry.manifestKinds.keys.sorted(), rng.next(7)) {
            let (dependent, keys) = Registry.manifestKinds[kind]!
            let own = dependent && rng.next(10) < 4 ? rng.sample(["de", "ja", "sv", "en"], rng.next(4)) : nil
            var chosen: [String: [String]] = [:]
            for key in keys where rng.next(2) == 0 { chosen[key] = rng.sample(["a", "b", "c", "d"], 1 + rng.next(3)) }
            try value.add(source: sources[rng.next(4)], kind: kind, ownLocales: own, keys: chosen)
        }
        return try value.normalized()
    }

    /// What ships, with "all values" written out, so that 2 manifests can be compared.
    static func covers(_ manifest: Manifest) -> Set<String> {
        var result: Set<String> = []
        for (kind, entry) in manifest.kinds {
            let locales = Manifest.localeDependent(kind) ? Array(manifest.effectiveLocales(kind).keys) : ["-"]
            let keys = Registry.manifestKinds[kind]!.keys
            for locale in locales {
                if keys.isEmpty { result.insert("\(kind)|\(locale)|-|-") }
                for key in keys {
                    for value in entry.keys?[key] ?? ["a", "b", "c", "d"] { result.insert("\(kind)|\(locale)|\(key)|\(value)") }
                }
            }
            result.insert("\(kind)|und|-|-")   // the root always ships with a kind
        }
        return result
    }

    static func pairs(_ manifest: Manifest) -> Set<String> {
        Set(covers(manifest).map { $0.split(separator: "|").prefix(2).joined(separator: "|") })
    }

    /// The merge on random manifests: order does not matter, twice is once, it ships all that the 2 ship,
    /// and it adds no kind and no locale. It can add a key value for a locale: one kind has one list of
    /// locales and one list of values for each key, so the values of both manifests go to the locales of both.
    @Test func theMergeOnRandomManifests() throws {
        var rng = Random(state: 49)
        for _ in 0..<2000 {
            let a = try ManifestTests.random(&rng), b = try ManifestTests.random(&rng)
            let ab = try Manifest.merge(a, b)
            #expect(ab.written() == (try Manifest.merge(b, a)).written())
            #expect(ManifestTests.covers(try Manifest.merge(a, a)) == ManifestTests.covers(a))
            #expect(try Manifest.merge(ab, a).written() == ab.written())
            #expect(ManifestTests.covers(ab).isSuperset(of: ManifestTests.covers(a).union(ManifestTests.covers(b))))
            #expect(ManifestTests.pairs(ab) == ManifestTests.pairs(a).union(ManifestTests.pairs(b)))
            #expect(Set(ab.kinds.keys) == Set(a.kinds.keys).union(b.kinds.keys))
        }
    }
}

@Suite struct ToolTests {
    /// The module of a library's object file, in the layouts of both of SwiftPM's build systems (decision 181).
    @Test func moduleOfObject() {
        #expect(Tool.moduleOfObject(".build/out/Intermediates.noindex/icu4s.build/Debug/Bidi-t.build/Objects-normal/arm64/BidiAlgorithm.o") == "Bidi")
        #expect(Tool.moduleOfObject(".build/arm64-apple-macosx/debug/Core.build/Table.swift.o") == "Core")
        #expect(Tool.moduleOfObject(".build/out/Products/Debug/Core.o") == nil)
        #expect(Tool.moduleOfObject(".build/out/Intermediates.noindex/x.build/Debug/Bidi-p.build/Objects-normal/arm64/Bidi.o") == "Bidi")
        #expect(Tool.moduleOfObject("main.o") == nil)
    }

    @Test func whatChanged() throws {
        let old = try Manifest(text: #"{"manifest": 1, "locales": {"de": ["code"], "ja": ["localizations"]}, "kinds": {"dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian"]}}}}"#)
        let new = try Manifest(text: #"{"manifest": 1, "locales": {"de": ["code"], "ja": ["code", "localizations"], "fr": ["code"]}, "kinds": {"dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian", "japanese"]}}, "names/regions": {"sources": ["code"]}}}"#)
        #expect(Tool.difference(old, new) == [
            "  + calendar japanese (kind dates/names)",
            "  + kind names/regions",
            "  + locale fr (asked by: code)",
            "  ~ locale ja (asked by: code, localizations, before: localizations)",
        ])
        let all = try Manifest(text: #"{"manifest": 1, "kinds": {"dates/names": {"sources": ["code"]}}}"#)
        #expect(Tool.difference(old, all).first == "  ~ calendar of dates/names: now all (before: gregorian)")
    }

    @Test func theDataOfAManifest() throws {
        let manifest = try Manifest(text: #"{"manifest": 1, "locales": {"de": ["code"], "en": ["localizations"], "es-MX": ["configuration"], "ja": ["localizations"], "sv": ["configuration"]}, "kinds": {"dates/names": {"sources": ["code"], "keys": {"calendar": ["gregorian"]}}, "names/regions": {"sources": ["code"]}}}"#)
        let (data, helpers) = try Tool.cut(full, manifest)
        // The first cut of Tests/Golden/cuts.json.
        #expect(helpers == cutCases[0].helpers)
        #expect(data.locales.bytes().count == cutCases[0].list)
        #expect(try data.tables["dates/names"]!.bytes(data.locales).count == cutCases[0].tables["dates/names"])
        #expect(try data.tables["names/regions"]!.bytes(data.locales).count == cutCases[0].tables["names/regions"])
        // All locales and no list of calendars: the full tables.
        let everything = try Manifest(text: #"{"manifest": 1, "locales": {"*": ["configuration"]}, "kinds": {"dates/names": {"sources": ["code"]}, "names/regions": {"sources": ["code"]}, "numbers": {"sources": ["code"]}, "plurals": {"sources": ["code"]}, "numbers/compact": {"sources": ["code"]}, "currencies": {"sources": ["code"]}, "units": {"sources": ["code"]}, "units/conversion": {"sources": ["code"]}, "names/languages": {"sources": ["code"]}, "names/scripts": {"sources": ["code"]}, "names/locales": {"sources": ["code"]}, "converters": {"sources": ["code"]}, "converters/names": {"sources": ["code"]}, "dates/relative": {"sources": ["code"]}, "dates/intervals": {"sources": ["code"]}, "dates/patterns": {"sources": ["code"]}, "zones/rules": {"sources": ["code"]}, "zones/names": {"sources": ["code"]}, "regions/preferences": {"sources": ["code"]}, "lists": {"sources": ["code"]}, "normalization": {"sources": ["code"]}, "normalization/compat": {"sources": ["code"]}, "segmentation/grapheme": {"sources": ["code"]}, "segmentation/word": {"sources": ["code"]}, "segmentation/sentence": {"sources": ["code"]}, "casemap": {"sources": ["code"]}, "casemap/title": {"sources": ["code"]}, "segmentation/line": {"sources": ["code"]}, "segmentation/line/styles": {"sources": ["code"]}, "collation": {"sources": ["code"]}, "collation/types": {"sources": ["code"]}, "bidi": {"sources": ["code"]}, "idna": {"sources": ["code"]}, "spoof": {"sources": ["code"]}, "alphaindex": {"sources": ["code"]}, "alphaindex/english": {"sources": ["code"]}, "collation/implicithan": {"sources": ["code"]}, "charsetdetection": {"sources": ["code"]}, "gender": {"sources": ["code"]}, "stringprep/rfc3491": {"sources": ["code"]}, "stringprep/rfc3530cs": {"sources": ["code"]}, "stringprep/rfc3530csci": {"sources": ["code"]}, "stringprep/rfc3530mixp": {"sources": ["code"]}, "stringprep/rfc3722": {"sources": ["code"]}, "stringprep/rfc3920node": {"sources": ["code"]}, "stringprep/rfc3920res": {"sources": ["code"]}, "stringprep/rfc4011": {"sources": ["code"]}, "stringprep/rfc4013": {"sources": ["code"]}, "stringprep/rfc4505": {"sources": ["code"]}, "stringprep/rfc4518": {"sources": ["code"]}, "stringprep/rfc4518ci": {"sources": ["code"]}, "stringprep/unicode32": {"sources": ["code"]}, "transliteration": {"sources": ["code"]}, "unicodeset/patterns": {"sources": ["code"]}, "segmentation/dictionaries": {"sources": ["code"]}, "segmentation/sentence/abbreviations": {"sources": ["code"]}, "names/person": {"sources": ["code"]}, "locales/transforms": {"sources": ["code"]}, "numbers/spellout": {"sources": ["code"]}}}"#.replacingOccurrences(of: "}}}", with: "}" + Registry.propertyKinds.map { ", \"\($0.kind)\": {\"sources\": [\"code\"]}" }.joined() + "}}"))
        #expect(try Tool.cut(full, everything).data.bytes() == fullPackBytes)
        // A calendar that the data does not have, and a kind with no table.
        let missing = try Manifest(text: #"{"manifest": 1, "kinds": {"break/rules": {"sources": ["code"]}}}"#)
        #expect(throws: Stop.self) { try Tool.cut(full, missing) }
    }

    /// The review of 2026-12-02, item 13 (B): executables that share one data target but link different products of
    /// engines get the data tool's words, not the linker's undefined symbol. A package of 2 executables on one data
    /// target, only one of which lists StatefulConverters (through a library target of its own: the products reached).
    @Test func executablesThatShareADataTarget() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("icu4s-shared-data-\(UInt32.random(in: 0 ... .max))").path
        defer { try? FileManager.default.removeItem(atPath: folder) }
        for target in ["AppData", "Reader", "Writer", "Codecs"] {
            try FileManager.default.createDirectory(atPath: folder + "/Sources/" + target, withIntermediateDirectories: true)
            try "".write(toFile: folder + "/Sources/\(target)/\(target == "Reader" || target == "Writer" ? "main" : target).swift", atomically: true, encoding: .utf8)
        }
        try """
            // swift-tools-version:6.0
            import PackageDescription
            let package = Package(name: "Shared", dependencies: [.package(path: "\(root)")], targets: [
                .target(name: "AppData"),
                .target(name: "Codecs", dependencies: [.product(name: "StatefulConverters", package: "icu4s")]),
                .executableTarget(name: "Reader", dependencies: ["AppData", "Codecs"]),
                .executableTarget(name: "Writer", dependencies: ["AppData", .product(name: "TableConverters", package: "icu4s")]),
            ])
            """.write(toFile: folder + "/Package.swift", atomically: true, encoding: .utf8)
        let tool = Tool(command: "check", package: folder, dataTarget: "AppData", pack: "")
        let users = try tool.describe().dataUsers
        #expect(users == ["Reader": ["StatefulConverters"], "Writer": ["TableConverters"]])
        let problems = Tool.sharedDataTargetProblems(dataTarget: "AppData", engines: [("StatefulConverters", ["StatefulConverters", "AllConverters"])], dataUsers: users)
        #expect(problems == ["Writer uses the data target AppData, whose data names the engine of StatefulConverters (Reader links it), "
            + "but Writer does not link any of the products StatefulConverters, AllConverters: add StatefulConverters to its dependencies, "
            + "or give it a data target of its own"])
        // The same products on both (AllConverters gives the engine too), or no engine named: nothing to say.
        #expect(Tool.sharedDataTargetProblems(dataTarget: "AppData", engines: [("StatefulConverters", ["StatefulConverters", "AllConverters"])],
                                              dataUsers: ["Reader": ["StatefulConverters"], "Writer": ["AllConverters"]]).isEmpty)
        #expect(Tool.sharedDataTargetProblems(dataTarget: "AppData", engines: [], dataUsers: users).isEmpty)
    }

    /// ICU's form as BCP 47 (decision 214), as ICU4C's uloc_toLanguageTag writes it.
    @Test func localeFormICUToBCP47() {
        for (icu, bcp47) in [("en_US", "en-US"), ("sr_Latn_RS@calendar=gregorian", "sr-Latn-RS-u-ca-gregory"), ("root", "und"), ("", "und"),
                             ("en__POSIX", "en-u-va-posix"), ("th@x=private", "th-x-private"), ("_Cyrl", "und-Cyrl"), ("_AQ", "und-AQ"),
                             ("de@collation=phonebook;colStrength=primary", "de-u-co-phonebk-ks-level1"), ("en@colnumeric=yes", "en-u-kn"),
                             ("th_TH@calendar=buddhist;timezone=Asia/Bangkok", "th-TH-u-ca-buddhist-tz-thbkk"), ("fr_TH@rg=SA", "fr-TH"),
                             ("ja_JP@attribute=attr1;calendar=japanese", "ja-JP-u-attr1-ca-japanese"), ("de-AT", "de-AT"), ("es_419", "es-419")] {
            #expect(LocaleForm.bcp47(icu) == bcp47, "\(icu)")
        }
    }

    @Test func smallParts() {
        #expect(Tool.grouped(1134161) == "1,134,161" && Tool.grouped(596) == "596" && Tool.grouped(1000) == "1,000")
        #expect(Tool.plain("\u{1B}[1;31merror:\u{1B}[0m x") == "error: x")
        #expect(Tool.cArray("s", [1, 2, 3]) == Tool.note + "#include <stdint.h>\nconst uint8_t s[3] = {\n  1, 2, 3\n};\n")
        #expect(JSON.quoted("a\"b\\c\n\u{1}é") == "\"a\\\"b\\\\c\\n\\u0001é\"")
    }
}
