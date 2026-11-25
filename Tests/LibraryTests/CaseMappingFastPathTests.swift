// The fast path of lower and upper case on UTF-8 (S2, 2026-11-24) against the path one code point at a time that it
// replaced: random texts of the code points whose mappings have exceptions or conditions (SpecialCasing), with ASCII,
// combining marks and other cased letters, in every language with rules of its own. Both must give the same code points.

import Testing
import Core
@testable import CaseMapping
import TestSupport

private let mapper = full.caseMapData.caseMapper()

/// A small deterministic generator (SplitMix64), so that a failure can be repeated.
fileprivate struct SplitMix {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func below(_ n: Int) -> Int { Int(next() % UInt64(n)) }
}

@Suite struct CaseMappingFastPathTests {
    /// The code points with an exception, a dot type or "case-ignorable" in the properties, and the cased ones, up to U+1FFFF.
    static let pools: (special: [UInt32], cased: [UInt32]) = {
        var special: [UInt32] = [], cased: [UInt32] = []
        for c in UInt32(0)...0x1FFFF where Unicode.Scalar(c) != nil {
            let p = mapper.properties.props(c)
            if p & CaseProperties.exception != 0 || p & CaseProperties.dotMask != 0 || p & CaseProperties.ignorable != 0 {
                special.append(c)
            } else if p & CaseProperties.typeMask != 0 {
                cased.append(c)
            }
        }
        return (special, cased)
    }()

    fileprivate static func randomText(_ random: inout SplitMix) -> String {
        let hard: [UInt32] = [0x49, 0x4A, 0x69, 0x6A, 0x130, 0x131, 0x12E, 0x12F, 0xCC, 0xCD, 0x128, 0x307, 0x300, 0x301, 0x3A3, 0x3C3,
                              0x3C2, 0x587, 0xDF, 0xFB03, 0x149, 0x390, 0x1E9E, 0x20, 0x2E, 0x27, 0xAD, 0x10400, 0x10428]
        var scalars = String.UnicodeScalarView()
        for _ in 0..<(1 + random.below(12)) {
            let c: UInt32
            switch random.below(10) {
            case 0, 1, 2: c = hard[random.below(hard.count)]
            case 3, 4: c = pools.special[random.below(pools.special.count)]
            case 5, 6: c = pools.cased[random.below(pools.cased.count)]
            default: c = UInt32(0x20 + random.below(0x5F))      // printable ASCII
            }
            scalars.append(Unicode.Scalar(c)!)
        }
        return String(scalars)
    }

    @Test func fastPathGivesWhatTheCodePointPathGives() {
        var random = SplitMix(state: 20261124)
        let locales: [CaseLocale] = [.root, .turkish, .lithuanian, .greek, .dutch, .armenian]
        var failures = 0
        for _ in 0..<30_000 {
            let text = Self.randomText(&random)
            for locale in locales {
                let lower = mapper.mapUTF8(text, locale, upper: false)
                let lowerBefore = mapper.lowercaseByCodePoints(text, locale)
                if lower == nil || !lower!.unicodeScalars.elementsEqual(lowerBefore.unicodeScalars) {
                    failures += 1
                    if failures < 10 { Issue.record("lower \(locale) \(text.unicodeScalars.map { String($0.value, radix: 16) })") }
                }
                // Greek upper case has its own path (GreekUpper), which the fast path does not replace.
                if locale == .greek { continue }
                let upper = mapper.mapUTF8(text, locale, upper: true)
                let upperBefore = mapper.uppercaseByCodePoints(text, locale)
                if upper == nil || !upper!.unicodeScalars.elementsEqual(upperBefore.unicodeScalars) {
                    failures += 1
                    if failures < 10 { Issue.record("upper \(locale) \(text.unicodeScalars.map { String($0.value, radix: 16) })") }
                }
            }
        }
        #expect(failures == 0)
        #expect(mapper.lowercase("") == "" && mapper.uppercase("", locale: "tr") == "")
    }

    /// CaseLocale reads the language from the identifier's UTF-8 in any case, up to "-", "_" or "@".
    @Test func caseLocaleOfIdentifiers() {
        let cases: [(String, CaseLocale)] = [("tr", .turkish), ("TR-tr", .turkish), ("tur", .turkish), ("az_Latn", .turkish), ("AZE", .turkish),
                                             ("lt", .lithuanian), ("lit@x=y", .lithuanian), ("el", .greek), ("ELL", .greek), ("nl-BE", .dutch),
                                             ("nld", .dutch), ("hy", .armenian), ("hye", .armenian), ("und", .root), ("", .root), ("trk", .root),
                                             ("t", .root), ("turk", .root), ("en-tr", .root), ("fr", .root), ("i̇tr", .root)]
        for (identifier, expected) in cases { #expect(CaseLocale(identifier) == expected, "\(identifier)") }
    }
}
