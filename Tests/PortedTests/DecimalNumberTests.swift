// ICU4X's tests of its decimal number (utils/fixed_decimal/src, ICU4X 2.4.0), on DecimalNumber (decision 109: the value
// is ICU4X's Decimal, so the bar for it is ICU4X). The cases are taken out of the Rust files by
// Verification/icu4x_decimal_cases.py (Tests/Golden/icu4x-decimal.tsv).

import Testing
import ICU4S
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
import TestSupport

private func roundingMode(_ name: Substring) -> RoundingMode {
    switch name {
    case "Ceil": return .ceiling
    case "Floor": return .floor
    case "Expand": return .up
    case "Trunc": return .down
    case "HalfExpand": return .halfUp
    case "HalfTrunc": return .halfDown
    case "HalfEven": return .halfEven
    case "HalfCeil": return .halfCeiling
    case "HalfFloor": return .halfFloor
    default: fatalError("rounding mode \(name)")
    }
}

private func increment(_ name: Substring) -> DecimalNumber.RoundingIncrement {
    switch name {
    case "MultiplesOf1": return .multiplesOf1
    case "MultiplesOf2": return .multiplesOf2
    case "MultiplesOf5": return .multiplesOf5
    case "MultiplesOf25": return .multiplesOf25
    default: fatalError("increment \(name)")
    }
}

/// One operation of a case on a number: "round_with_mode -1 HalfCeil".
private func apply(_ operation: Substring, to number: inout DecimalNumber) {
    let parts = operation.split(separator: " ")
    let position = parts.count > 1 ? Int(parts[1])! : 0
    switch parts[0] {
    case "ceil": number.round(at: position, mode: .ceiling)
    case "floor": number.round(at: position, mode: .floor)
    case "expand": number.round(at: position, mode: .up)
    case "trunc": number.round(at: position, mode: .down)
    case "round": number.round(at: position)
    case "round_with_mode": number.round(at: position, mode: roundingMode(parts[2]))
    case "round_with_mode_and_increment": number.round(at: position, mode: roundingMode(parts[2]), increment: increment(parts[3]))
    case "multiply_pow10": number.multiplyPow10(position)
    case "pad_start": number.padStart(position)
    case "pad_end": number.padEnd(position)
    case "set_max_position": number.setMaxPosition(position)
    case "trim_start": number.trimStart()
    case "trim_end": number.trimEnd()
    case "trim_end_if_integer": number.trimEndIfInteger()
    default: fatalError("operation \(operation)")
    }
}

@Suite struct DecimalNumberTests {
    /// test_pad, test_set_max_position, test_rounding and test_rounding_increment of decimal.rs and signed_decimal.rs.
    @Test func icu4xCases() {
        let cases = golden("icu4x-decimal.tsv")
        var failures: [String] = []
        for line in cases {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard var number = DecimalNumber(String(fields[0])) else {
                failures.append("\(line): not a number")
                continue
            }
            for operation in fields[1].split(separator: "|") { apply(operation, to: &number) }
            if number.description != fields[2] { failures.append("\(line) → \(number)") }
        }
        #expect(cases.count == 429)
        #expect(failures.isEmpty, "\(failures.count) of \(cases.count):\n\(failures.prefix(40).joined(separator: "\n"))")
    }

    /// test_from_str of signed_decimal.rs: the text back, and the 4 magnitudes (shown, and of the digits that are not 0).
    @Test func fromString() {
        let cases: [(String, [Int])] = [
            ("-00123400", [7, 5, 2, 0]), ("+00123400", [7, 5, 2, 0]), ("0.0123400", [0, -2, -5, -7]),
            ("-00.123400", [1, -1, -4, -6]), ("0012.3400", [3, 1, -2, -4]), ("-0012340.0", [6, 4, 1, -1]),
            ("1234", [3, 3, 0, 0]), ("0.000000001", [0, -9, -9, -9]), ("0.0000000010", [0, -9, -9, -10]),
            ("1000000", [6, 6, 6, 0]), ("10000001", [7, 7, 0, 0]), ("123", [2, 2, 0, 0]), ("922337203685477580898230948203840239384.9823094820384", [38, 38, -13, -13]),
            ("0.009", [0, -3, -3, -3]), ("-0.009", [0, -3, -3, -3]), ("-0", [0, 0, 0, 0]), ("0", [0, 0, 0, 0]), ("000", [2, 0, 0, 0]),
            ("-00.0", [1, 0, 0, -1]), ("-1", [0, 0, 0, 0]),
        ]
        for (text, magnitudes) in cases {
            let number = DecimalNumber(text)!
            #expect(number.description == text, "\(text)")
            #expect([number.shownMagnitudes.upperBound, number.nonzeroMagnitudeStart, number.nonzeroMagnitudeEnd, number.shownMagnitudes.lowerBound] == magnitudes, "\(text)")
        }
        for bad in ["", "-", "+", "1.2.3", "1-2", "NaN", "Infinity", "1e", "0x10", " 1", "1,5"] {
            #expect(DecimalNumber(bad) == nil, "\(bad)")
        }
    }

    /// test_sign_display of signed_decimal.rs.
    @Test func signDisplay() {
        let numbers: [DecimalNumber] = [DecimalNumber(163), DecimalNumber(-163), DecimalNumber(0), DecimalNumber("-0")!]
        let expected: [(SignDisplay, [String])] = [
            (.auto, ["163", "-163", "0", "-0"]), (.always, ["+163", "-163", "+0", "-0"]), (.never, ["163", "163", "0", "0"]),
            (.exceptZero, ["+163", "-163", "0", "0"]), (.negative, ["163", "-163", "0", "0"]),
        ]
        for (display, texts) in expected {
            #expect(numbers.map { $0.withSignDisplay(display).description } == texts, "\(display)")
        }
    }

    /// test_float of decimal.rs: a Double with each precision.
    @Test func fromDouble() {
        #expect(DecimalNumber(1.5)?.description == "1.5")
        #expect(DecimalNumber(0.1)?.description == "0.1")
        #expect(DecimalNumber(-0.0)?.description == "-0")
        #expect(DecimalNumber(1234567, precision: .integer)?.description == "1234567")
        #expect(DecimalNumber(1.5, precision: .integer) == nil)
        #expect(DecimalNumber(.nan) == nil)
        #expect(DecimalNumber(.infinity) == nil)
        #expect(DecimalNumber(1.25, precision: .magnitude(-1))?.description == "1.2")
        #expect(DecimalNumber(1.5, precision: .magnitude(-3))?.description == "1.500")
        #expect(DecimalNumber(12345.6789, precision: .significant(3))?.description == "12300")
        #expect(DecimalNumber(0.00012, precision: .significant(4))?.description == "0.0001200")
        #expect(DecimalNumber(1e25)?.description == "10000000000000000000000000")
        #expect(DecimalNumber(1e-7)?.description == "0.0000001")
    }
}

/// The small number formatters of decision 109 against ICU4C's NumberFormatter with the skeleton that writes the same
/// digits (Tests/Golden/formatters-icu4c.txt: the cases of Verification/formatter-cases.txt in en, de, ar). The comparison
/// of all identifiers is in Scripts/verify-icu4c.sh numbers.
@Suite struct FormatterGoldenTests {
    @Test func againstICU4C() throws {
        var count = 0, wrong: [String] = []
        for line in golden("formatters-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let text = smallNumberFormatterCase(f[1], f[2], locale: f[0])
            if text != f[3] { wrong.append("\(f[0]) \(f[1]) \(f[2]): \(text ?? "nil") | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 2790)
    }

    /// The plural form of a DecimalNumber is that of its text as ICU4C's PluralRules::select of a decimal number gives it
    /// (`category(forDecimal:)`, checked against ICU4C in Scripts/verify-icu4c.sh numbers): the zeros it shows count.
    @Test func pluralCategory() throws {
        let numbers = ["0", "1", "1.0", "1.50", "2", "0.5", "11", "21", "101", "1000000", "1e6", "0042", "-1", "1.5e3", "0.00"]
        let full = LoadedData.full
        var wrong: [String] = []
        for locale in ["en", "fr", "ru", "ar", "pl", "lt", "cy", "he", "es", "it", "pt", "ja"] {
            let rules = full.pluralRules.rules(inLocaleIdentifier: locale)
            for text in numbers {
                let number = try #require(DecimalNumber(text))
                if rules.category(for: number) != rules.category(forDecimal: number.description) { wrong.append("\(locale) \(text)") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong)")
        let english = full.pluralRules.rules(inLocaleIdentifier: "en")
        #expect(english.category(for: DecimalNumber(1)) == .one)
        #expect(english.category(for: DecimalNumber("1.0")!) == .other)
    }
}
