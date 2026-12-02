// The fast paths of the speed work (S2, from 2026-11-24), each against the path it replaced or against its condition:
// lower and upper case on UTF-8 against the path one code point at a time (random texts of the code points whose
// mappings have exceptions or conditions, with ASCII, combining marks and other cased letters, in every language with
// rules of its own); Core's UTF-8 and UTF-16 helpers against the standard library; the condition of the composing
// normalizer's shortcut. The direct encode of the converters is tested in ConverterTests.swift.

import Testing
@testable import Core
@testable import CaseMapping
import TestSupport
@testable import Normalization
@testable import Collation
import Numbers
import PluralDigits
@testable import Lists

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

/// Core's reading of a String's UTF-8 (S2): `utf16Units(of:)` gives what `Array(text.utf16)` gives, and
/// `decodeValidUTF8` the code points, on random texts of 1-, 2-, 3- and 4-byte characters.
@Suite struct UTF8DecodingTests {
    @Test func utf16UnitsAndCodePoints() {
        var random = SplitMix(state: 1124)
        let starts: [UInt32] = [0x20, 0xA0, 0x400, 0x800, 0x3040, 0xE000, 0xFFF0, 0x10000, 0x1F600, 0x10FF00]
        for _ in 0..<5_000 {
            var scalars = String.UnicodeScalarView()
            for _ in 0..<random.below(20) {
                let start = starts[random.below(starts.count)]
                if let scalar = Unicode.Scalar(start + UInt32(random.below(0xF0))) { scalars.append(scalar) }
            }
            let text = String(scalars)
            #expect(utf16Units(of: text) == Array(text.utf16))
            let decoded = text.utf8.withContiguousStorageIfAvailable { bytes -> [UInt32] in
                var out: [UInt32] = [], i = 0
                while i < bytes.count { let (c, length) = decodeValidUTF8(bytes, i); out.append(c); i += length }
                return out
            }
            #expect(decoded == text.unicodeScalars.map(\.value))
        }
        #expect(utf16Units(of: "").isEmpty)
    }

    /// `string(fromUTF16:)` gives what `String(decoding:as: UTF16.self)` gives, also for surrogates alone (U+FFFD).
    @Test func stringFromUTF16() {
        var random = SplitMix(state: 241124)
        let pieces: [UInt16] = [0x41, 0x7F, 0x80, 0x7FF, 0x800, 0xD7FF, 0xD800, 0xDBFF, 0xDC00, 0xDFFF, 0xE000, 0xFFFD, 0xFFFF]
        for _ in 0..<20_000 {
            var units: [UInt16] = []
            for _ in 0..<random.below(12) {
                units.append(random.below(3) == 0 ? pieces[random.below(pieces.count)] : UInt16(truncatingIfNeeded: random.next()))
            }
            let made = string(fromUTF16: units), expected = String(decoding: units, as: UTF16.self)
            #expect(made.utf8.elementsEqual(expected.utf8), "\(units.map { String($0, radix: 16) })")
        }
        #expect(string(fromUTF16: []).isEmpty)
    }
}

/// The composing normalizer looks for a composite only when the second character is NFC_QC=Maybe (S2, 2026-11-24).
/// That is exact only if every second of the data's composites is Maybe, and all are from U+0300 on.
@Suite struct CompositionSecondsTests {
    @Test func everySecondOfACompositeIsMaybe() {
        let nfc = full.canonicalNormalization.composingNormalizer()
        let table = nfc.compositions, data = nfc.decomposing.data
        var seconds: [UInt32] = []
        for k in 0..<table.bmpCount {
            seconds.append(UInt32(UInt16(littleEndian: table.base.loadUnaligned(fromByteOffset: 8 + 6 * k + 2, as: UInt16.self))))
        }
        for k in 0..<table.otherCount {
            seconds.append(UInt32(littleEndian: table.base.loadUnaligned(fromByteOffset: 8 + 6 * table.bmpCount + 12 * k + 4, as: UInt32.self)))
        }
        #expect(seconds.count > 900)
        let wrong = seconds.filter { $0 < 0x300 || !data.isMaybe($0) }
        #expect(wrong.isEmpty, "\(wrong.map { String($0, radix: 16) })")
        // Hangul is composed by its own rule, not by the table: its vowels and trailing consonants must be Maybe too.
        for c in UInt32(0x1161)...0x1175 { #expect(data.isMaybe(c)) }
        for c in UInt32(0x11A8)...0x11C2 { #expect(data.isMaybe(c)) }
    }
}

/// The value of plural operands without parsing text (S2, 2026-11-24): the same Double as parsing the digits' text,
/// for random digits and powers of 10, at the edges of the fast path too.
@Suite struct PluralOperandsValueTests {
    @Test func valueIsTheParsedText() {
        var random = SplitMix(state: 2411_24)
        var wrong: [String] = []
        for _ in 0..<200_000 {
            let count = 1 + random.below(18)
            var digits = (0..<count).map { _ in UInt8(random.below(10)) }
            if random.below(4) == 0 { digits[0] = 0 }
            let scale = random.below(60) - 30
            let text = String(decoding: digits.map { $0 + 48 }, as: UTF8.self) + "e\(scale)"
            let expected = Double(text) ?? 0
            let made = digits.withUnsafeBufferPointer { PluralOperands.value($0, scale) }
            if made.bitPattern != expected.bitPattern { wrong.append(text) }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect([UInt8]().withUnsafeBufferPointer { PluralOperands.value($0, 3) } == 0)
    }
}

/// `icuSimpleFormat` on UTF-8 bytes (S2, 2026-11-24) against the algorithm on scalars that it replaced (kept here as
/// the reference): random formats of marks, digits, quotes and characters outside ASCII.
@Suite struct SimpleFormatTests {
    static func byScalars(_ format: String, _ values: [String]) -> String {
        var out = ""
        let scalars = Array(format.unicodeScalars)
        var index = 0, quoted = false
        while index < scalars.count {
            let scalar = scalars[index]
            let next: UnicodeScalar? = index + 1 < scalars.count ? scalars[index + 1] : nil
            if quoted {
                if scalar == "'" { quoted = false } else { out.unicodeScalars.append(scalar) }
                index += 1
            } else if scalar == "'", next == "'" {
                out += "'"
                index += 2
            } else if scalar == "'", next == "{" || next == "}" {
                quoted = true
                index += 1
            } else if scalar == "{", index + 2 < scalars.count, scalars[index + 2] == "}", let digit = next, digit.value >= 48, digit.value <= 57,
                      Int(digit.value) - 48 < values.count {
                out += values[Int(digit.value) - 48]
                index += 3
            } else {
                out.unicodeScalars.append(scalar)
                index += 1
            }
        }
        return out
    }

    @Test func bytesGiveWhatScalarsGive() {
        var random = SplitMix(state: 2411_3)
        let pieces = ["{", "}", "'", "0", "1", "2", "9", "a", " ", "é", "😀", "{0}", "{1}", "''", "'{'", "\u{301}"]
        let values = ["X", "", "çà", "😀😀", "{0}"]
        for _ in 0..<50_000 {
            let format = (0..<random.below(10)).map { _ in pieces[random.below(pieces.count)] }.joined()
            let given = Array(values.prefix(random.below(4)))
            let made = icuSimpleFormat(format, given), expected = Self.byScalars(format, given)
            #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(format) \(given)")
        }
    }
}

/// The shortcuts of making a collator: an identifier without keywords skips their parse, and one in the canonical form
/// skips canonicalLocale. Both against the full functions, on the locales of the data with changes of case and of the
/// separator, keywords and extensions added.
@Suite struct CollatorIdentifierTests {
    @Test func shortcutsAgreeWithTheFullParse() {
        var identifiers = ["en", "de-AT", "zh-Hant-TW", "sr-Latn", "es-419", "root", "EN", "en_US", "en-us", "de-u-co-phonebk",
                           "de@collation=phonebook", "en-x-private", "a", "", "-", "en-", "und", "ja-JP-u-ca-japanese", "sl-rozaj",
                           "zh-hant", "zh-HANT", "i-klingon", "en-US-POSIX", "en-a-bc"]
        let (table, locales) = full.table("collation")
        let list = TableReader(table: table, locales: locales, kind: 30, name: "collation").locales
        for index in 0..<list.count {
            let line = list.name(index)
            identifiers += [line, line.uppercased(), line.lowercased(), String(line.map { $0 == "-" ? "_" : $0 }), line + "-u-kn-true",
                            line + "@colStrength=primary"]
        }
        var canonical = 0
        for identifier in identifiers {
            // "No keywords" must be right; a yes only takes the full parse (an extension of other keys, "-x-").
            if !hasKeywords(identifier) { #expect(LocaleKeywords(identifier).values.isEmpty, "\(identifier)") }
            if isCanonical(identifier) {
                canonical += 1
                #expect(canonicalLocale(identifier) == identifier, "\(identifier)")
            }
        }
        #expect(canonical > 100, "\(canonical) canonical identifiers")
    }
}

/// `DecimalNumber ==` without the descriptions (S2, 2026-11-24): the same answer as comparing them, on random numbers with
/// signs, zeros before and after, and points, in pairs that are often shown alike.
@Suite struct DecimalNumberEqualityTests {
    @Test func equalityIsThatOfTheDescriptions() {
        var random = SplitMix(state: 2024_11_24)
        func text() -> String {
            let signs = ["", "-", "+"]
            var t = signs[random.below(3)]
            for _ in 0..<random.below(4) { t += "0" }
            for _ in 0..<(1 + random.below(3)) { t += String(random.below(3)) }
            if random.below(2) == 0 {
                t += "."
                for _ in 0..<random.below(4) { t += String(random.below(3)) }
            }
            return t
        }
        var compared = 0, equal = 0
        for _ in 0..<50_000 {
            let first = text()
            guard let a = DecimalNumber(first), let b = DecimalNumber(random.below(3) == 0 ? first : text()) else { continue }
            compared += 1
            let expected = a.description == b.description
            if expected { equal += 1 }
            #expect((a == b) == expected, "\(a) \(b)")
        }
        #expect(compared > 40_000 && equal > 10_000, "\(compared) compared, \(equal) equal")
    }
}

/// The in-place join of lists (S2, 2026-11-24) against the simple formatter, on the patterns it takes and on those it
/// must leave to the formatter.
@Suite struct ListJoinTests {
    @Test func inPlaceJoinIsTheSimpleFormat() {
        let patterns = ["{0}, {1}", "{0} and {1}", "{0}、{1}", "{0}{1}", "{0} y {1}", "{0}, {1}.", "{1} {0}", "'{0}' {1}", "x{0}{1}",
                        "{0} {1} {0}", "{0}{1", "{0", "{0}{2}", "{0} '{1}'", "{0} {{1}", "", "{1}", "{0}"]
        var joined = 0
        for pattern in patterns {
            for (text, item) in [("a", "b"), ("", "c"), ("日本", "東京"), ("x{0}", "{1}y")] {
                var inPlace = text
                if ListPatternFormatter.appendJoined(&inPlace, pattern, item) {
                    joined += 1
                    #expect(inPlace.unicodeScalars.elementsEqual(icuSimpleFormat(pattern, [text, item]).unicodeScalars), "\(pattern)")
                }
            }
        }
        #expect(joined == 24, "\(joined) joins in place")
    }
}
