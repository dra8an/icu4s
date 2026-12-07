// numfmtdatadriventest.cpp of ICU4C with testdata/numberformattestspecification.txt: the cases that format a number
// with a DecimalFormat made from a pattern and changed by its setters.
// The file is read as ICU4C reads it (datadrivennumberformattestsuite.cpp); the setters are applied in the order
// of adjustDecimalFormat. A case with "C" in the field "breaks" is one that ICU4C does not pass: it is left out, as there.

import Foundation
import Testing
@testable import Core
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport
@testable import NumberParsing
@testable import CurrencyParsing

@Suite struct NumberDataDrivenTests {
    struct Outcome {
        var passed = 0
        var byTest: [String: Int] = [:]
        var leftOutByICU4C = 0
        var notDone: [String: Int] = [:]
        var wrong: [String] = []
        /// The cases that are not formatting: parsing, writing a pattern, plural forms.
        var otherKinds = 0
    }

    /// UnicodeString::unescape of ICU4C, for what the file has.
    static func unescape(_ text: String) -> String {
        guard text.contains("\\") else { return text }
        var out = String.UnicodeScalarView()
        let scalars = Array(text.unicodeScalars)
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            index += 1
            guard scalar == "\\", index < scalars.count else { out.append(scalar); continue }
            let next = scalars[index]
            index += 1
            let length = next == "u" ? 4 : next == "U" ? 8 : 0
            if length > 0, index + length <= scalars.count, let value = UInt32(String(String.UnicodeScalarView(scalars[index..<index + length])), radix: 16),
               let made = Unicode.Scalar(value) {
                out.append(made)
                index += length
            } else {
                out.append(next)
            }
        }
        return String(out)
    }

    static let roundingModes: [String: RoundingMode] = [
        "ceiling": .ceiling, "floor": .floor, "down": .down, "up": .up, "halfEven": .halfEven, "halfDown": .halfDown,
        "halfUp": .halfUp, "halfOdd": .halfOdd, "halfCeiling": .halfCeiling, "halfFloor": .halfFloor, "unnecessary": .unnecessary,
    ]

    /// The text of a number with every digit: 2 numbers with the same text are the same number.
    static let plain = full.numberFormat.formatter(NumberOptions(skeleton: "precision-unlimited group-off")!, inLocaleIdentifier: "en")

    /// One case. nil: passed. Else why it is not done ("-" before the reason), or what is wrong.
    /// The formatter of a case (newDecimalFormat and adjustDecimalFormat of ICU4C), and its currency; or why there is
    /// none: a text that starts with "-" is a case that is not done, another a problem; nil with the output "fail".
    static func formatter(_ tuple: [String: String]) -> (formatter: NumberOptionsFormatter?, currency: String?, reason: String?) {
        let locale = (tuple["locale"] ?? "en").replacing("_", with: "-")
        if locale.contains("@") { return (nil, nil, "-a locale with keywords") }
        guard var properties = DecimalFormatProperties(pattern: tuple["pattern"] ?? "0") else {
            return (nil, nil, tuple["output"] == "fail" ? nil : "the pattern is not taken")
        }
        func number(_ name: String) -> Int? { tuple[name].flatMap { Int($0) } }
        if let value = number("minIntegerDigits") { properties.setMinimumIntegerDigits(value) }
        if let value = number("maxIntegerDigits") { properties.setMaximumIntegerDigits(value) }
        if let value = number("minFractionDigits") { properties.setMinimumFractionDigits(value) }
        if let value = number("maxFractionDigits") { properties.setMaximumFractionDigits(value) }
        if let value = number("minGroupingDigits") { properties.minimumGroupingDigits = value }
        if let value = number("useSigDigits") { properties.setSignificantDigitsUsed(value != 0) }
        if let value = number("minSigDigits") { properties.setMinimumSignificantDigits(value) }
        if let value = number("maxSigDigits") { properties.setMaximumSignificantDigits(value) }
        if let value = number("useGrouping") { properties.groupingUsed = value != 0 }
        if let value = number("multiplier") { properties.setMultiplier(value) }
        if let value = tuple["roundingIncrement"].flatMap({ Double($0) }) { properties.roundingIncrement = value }
        if let value = number("formatWidth") { properties.formatWidth = value }
        if let value = tuple["padCharacter"] { properties.setPadCharacter(value) }
        if let value = number("useScientific") { properties.setScientificNotation(value != 0) }
        if let value = number("grouping") { properties.groupingSize = value }
        if let value = number("grouping2") { properties.secondaryGroupingSize = value }
        if let name = tuple["roundingMode"] {
            guard let mode = roundingModes[name] else { return (nil, nil, "-the rounding mode \"\(name)\"") }
            properties.roundingMode = mode
        }
        if let usage = tuple["currencyUsage"] { properties.currencyCash = usage == "cash" }
        if let value = number("minimumExponentDigits") { properties.minimumExponentDigits = value }
        if let value = number("exponentSignAlwaysShown") { properties.exponentSignAlwaysShown = value != 0 }
        if let value = number("decimalSeparatorAlwaysShown") { properties.decimalSeparatorAlwaysShown = value != 0 }
        if let name = tuple["padPosition"] { properties.padPosition = ["beforePrefix": 0, "afterPrefix": 1, "beforeSuffix": 2, "afterSuffix": 3][name] }
        if let value = tuple["positivePrefix"] { properties.positivePrefix = value }
        if let value = tuple["positiveSuffix"] { properties.positiveSuffix = value }
        if let value = tuple["negativePrefix"] { properties.negativePrefix = value }
        if let value = tuple["negativeSuffix"] { properties.negativeSuffix = value }
        if let value = number("signAlwaysShown") { properties.signAlwaysShown = value != 0 }
        if tuple["localizedPattern"] != nil { return (nil, nil, "-a pattern with the symbols of the locale") }
        var options = NumberOptions()
        options.decimalFormat = properties
        // "test select": the plural form of the number as the pattern rounds it.
        options.selectsPluralForms = tuple["plural"] != nil
        // The currency: the one that is set. A pattern with a currency sign and no currency has the currency of the region of the locale.
        let formatter: NumberOptionsFormatter
        var currency: String? = nil
        if let code = tuple["currency"] {
            currency = code
            formatter = full.currencyFormat.resolve(code, options, locale)
        } else {
            let hasSign = [properties.positivePrefixPattern, properties.positiveSuffixPattern, properties.negativePrefixPattern, properties.negativeSuffixPattern]
                .contains { $0?.contains("\u{A4}") ?? false }
            if hasSign || properties.currencyCash != nil, let code = full.currencyFormat.localCurrencyCode(inLocaleIdentifier: locale) {
                currency = code
                formatter = full.currencyFormat.resolve(code, options, locale)
            } else if options.selectsPluralForms {
                // A table set with the plural rules (the notation is not compact, so its compact table is not read).
                formatter = full.compactNumberFormat.resolve(options, locale)
            } else {
                formatter = full.numberFormat.resolve(options, locale)
            }
        }
        return (formatter, currency, nil)
    }

    static func run(_ tuple: [String: String]) -> String? {
        let made = formatter(tuple)
        guard let formatter = made.formatter else { return made.reason }
        let special: [String: Double] = ["NaN": .nan, "Inf": .infinity, "-Inf": -.infinity]
        if var plural = tuple["plural"] {
            guard let value = special[tuple["format"]!] ?? Double(tuple["format"]!) else { return "the number is not taken" }
            // ICU4C does not check this column (the values are ICU4J's). For "2E0" in sr ICU4C gives "few", not
            // "other" (Verification/oracle/icu_plural_select.cpp).
            if tuple["format"] == "2" && tuple["pattern"] == "0E0" && plural == "other" { plural = "few" }
            let category = "\(formatter.pluralCategory(ofRounded: value, precision: nil))"
            return category == plural ? nil : "the plural form \(category), expected \(plural)"
        }
        let input = tuple["format"]!, expected = tuple["output"]!
        let text: String
        if let value = special[input] {
            text = formatter.format(value)
        } else {
            guard let made = formatter.format(decimal: input) else { return expected == "fail" ? nil : "the number is not taken" }
            text = made
            // The same number as a Double, when the Double is that number.
            if let double = Double(input), plain.format(double) == plain.format(decimal: input), formatter.format(double) != text {
                return "as a Double: \(formatter.format(double)), as a decimal: \(text)"
            }
        }
        if expected == "fail" { return "an error is expected, got \(text)" }
        return text == expected ? nil : "got \(text), expected \(expected)"
    }

    static let outcome: Outcome = {
        var outcome = Outcome()
        let path = LoadedData.checkout + "/Tests/Golden/numberformattestspecification.txt"
        var lines = try! String(contentsOfFile: path, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var state = 0, name = "", fields: [String: String] = [:], columns: [String] = []
        for (index, raw) in lines.enumerated() {
            var line = raw
            while line.last == "\r" { line.removeLast() }
            if line.allSatisfy({ $0 == " " || $0 == "\t" }) {
                if state == 2 { state = 0 }
                continue
            }
            if line.hasPrefix("//") { continue }
            if state == 0 {
                if line.hasPrefix("test ") {
                    name = line
                    fields = [:]
                } else if line.hasPrefix("set ") {
                    let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
                    if parts.count == 3 { fields[parts[1]] = unescape(parts[2]) }
                } else if line.hasPrefix("begin") {
                    state = 1
                }
            } else if state == 1 {
                columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                state = 2
            } else {
                let values = line.split(separator: "\t", maxSplits: columns.count - 1, omittingEmptySubsequences: false).map(String.init)
                for (column, title) in columns.enumerated() { fields[title] = column < values.count ? unescape(values[column]) : nil }
                guard fields["format"] != nil, fields["output"] != nil || fields["plural"] != nil else { outcome.otherKinds += 1; continue }
                if (fields["breaks"] ?? "").uppercased().contains("C") { outcome.leftOutByICU4C += 1; continue }
                switch run(fields) {
                case nil: outcome.passed += 1; outcome.byTest[name, default: 0] += 1
                case let reason? where reason.hasPrefix("-"): outcome.notDone[String(reason.dropFirst()), default: 0] += 1
                case let problem?: outcome.wrong.append("line \(index + 1) [\(name)] \(line.replacing("\t", with: " | ")): \(problem)")
                }
            }
        }
        lines = []
        return outcome
    }()

    @Test func formatting() {
        let outcome = NumberDataDrivenTests.outcome
        #expect(outcome.wrong.isEmpty, "\(outcome.wrong.prefix(20).joined(separator: "\n"))")
        // 394 cases in 64 tests of the file (with the 13 of "test select", the plural form). 5 are cases that ICU4C does not pass.
        #expect(outcome.passed == 394 && outcome.byTest.count == 64 && outcome.leftOutByICU4C == 5, "\(outcome.passed) \(outcome.byTest.count)")
        #expect(outcome.notDone.isEmpty)
        // The other cases of the file: parsing (not done yet), writing a pattern.
        #expect(outcome.otherKinds == 560, "\(outcome.otherKinds)")
        // Some tests of the file by name.
        #expect(outcome.byTest["test rounding mode setters"] == 11 && outcome.byTest["test scientific notation"] == 23 && outcome.byTest["test affix setters"] == 8)
    }
}

/// dcfmtest.cpp of ICU4C with testdata/dcfmtest.txt: a pattern with the symbols of en-US, a rounding mode, a decimal
/// number as text, the text. ICU4C formats each case twice (a Formattable and a StringPiece of the number): both are
/// the decimal number here. The mode "unnecessary" gives an error where rounding changes the number ("Inexact"): no
/// text here. The "parse" line is not run.
@Suite struct DecimalFormatDataDrivenTests {
    @Test func DataDrivenTests() throws {
        let text = try String(contentsOfFile: LoadedData.checkout + "/Tests/Golden/dcfmtest.txt", encoding: .utf8)
        let modes: [String: RoundingMode] = ["ceiling": .ceiling, "floor": .floor, "down": .down, "up": .up, "halfeven": .halfEven,
                                                "halfdown": .halfDown, "halfup": .halfUp, "halfodd": .halfOdd, "halfceiling": .halfCeiling,
                                                "halffloor": .halfFloor, "unnecessary": .unnecessary]
        let line = /^\s*format\s+(\S+)\s+([a-z]+)\s+"([^"]*)"\s+"([^"]*)"/
        var run = 0, inexact = 0
        for (number, row) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            guard let match = try line.firstMatch(in: String(row)) else { continue }
            let (pattern, mode, input, expected) = (String(match.1), String(match.2), String(match.3), String(match.4))
            var format = try DecimalFormatModel(pattern, "en-US")
            if let rounding = modes[mode] { format.properties.roundingMode = rounding }
            let result = format.format(decimal: input)
            if expected == "Inexact" {
                #expect(result == "ERROR", "line \(number + 1): \(pattern) \(mode) \(input): \(result)")   // the model's text for nil
                inexact += 1
                continue
            }
            #expect(result == expected, "line \(number + 1): \(pattern) \(mode) \(input)")
            run += 1
        }
        #expect(run == 1486 && inexact == 4)
    }
}

/// The parse cases of numberformattestspecification.txt in strict mode (overnight T21, decision 228): ICU4C's
/// numfmtdatadriventest.cpp, isParsePass and isParseCurrencyPass, for the cases with "lenient 0" (its harness parses
/// leniently unless a case says otherwise: those cases are not applicable by design, decision 219). As there, a parse
/// passes when it reads something (the parse position is not 0), whatever follows.
@Suite struct NumberDataDrivenParseTests {
    @Test func strictParsing() throws {
        let path = LoadedData.checkout + "/Tests/Golden/numberformattestspecification.txt"
        let lines = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var state = 0, name = "", fields: [String: String] = [:], columns: [String] = []
        var passed = 0, lenient = 0, leftOutByICU4C = 0, notDone = 0, wrong: [String] = []
        for (index, line) in lines.enumerated() {
            if line.allSatisfy({ $0 == " " || $0 == "\t" }) { if state == 2 { state = 0 }; continue }
            if line.hasPrefix("//") { continue }
            if state == 0 {
                if line.hasPrefix("test ") { (name, fields) = (line, [:]) }
                else if line.hasPrefix("set ") {
                    let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
                    if parts.count == 3 { fields[parts[1]] = NumberDataDrivenTests.unescape(parts[2]) }
                } else if line.hasPrefix("begin") { state = 1 }
                continue
            }
            if state == 1 { columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init); state = 2; continue }
            guard columns.contains("parse") else { continue }
            var tuple = fields
            let values = line.split(separator: "\t", maxSplits: columns.count - 1, omittingEmptySubsequences: false).map(String.init)
            for (column, title) in columns.enumerated() where column < values.count { tuple[title] = NumberDataDrivenTests.unescape(values[column]) }
            guard tuple["lenient"] == "0" else { lenient += 1; continue }
            if (tuple["breaks"] ?? "").uppercased().contains("C") { leftOutByICU4C += 1; continue }
            // The plus sign of signAlwaysShown is no setting of the parsers (their formatters' sign display is not read).
            if tuple["signAlwaysShown"] != nil { notDone += 1; continue }
            let made = NumberDataDrivenTests.formatter(tuple)
            guard let formatter = made.formatter else { wrong.append("line \(index + 1): no formatter (\(made.reason ?? ""))"); continue }
            let locale = (tuple["locale"] ?? "en").replacing("_", with: "-")
            var names: CurrencyParseNames? = nil
            if tuple["outputCurrency"] != nil, let code = made.currency {
                let symbol = full.currencyFormat.texts(ofCurrency: code, inLocaleIdentifier: locale)[0]
                names = CurrencyParser.names(code: code, symbol: symbol, tables: full.currencyFormat, locale: locale)
            }
            let rules = NumberParseRules(writer: formatter.writer, currency: names)
            let result = rules.parse(tuple["parse"]!)
            let expected = tuple["output"]!
            let problem: String?
            if !result.success || result.end == 0 {
                problem = expected == "fail" ? nil : "failed at \(result.end)"
            } else if expected == "fail" {
                problem = "read \(result.value?.description ?? result.special ?? "?"), expected to fail"
            } else if ["NaN", "Inf", "-Inf"].contains(expected) {
                problem = result.special == ["NaN": "NaN", "Inf": "Infinity", "-Inf": "-Infinity"][expected] ? nil : "got \(result.special ?? "?")"
            } else {
                let want = DecimalNumber(expected == "-0.0" ? "-0" : expected).map { $0.trimmedStart().trimmedEnd().description }
                var got = result.value?.description
                if let currency = tuple["outputCurrency"], result.currency != currency { got = (got ?? "") + " " + (result.currency ?? "no currency") }
                problem = got == want ? nil : "got \(got ?? "nothing"), expected \(expected)"
            }
            if let problem { wrong.append("line \(index + 1) [\(name)] \(line.replacing("\t", with: " | ")): \(problem)") } else { passed += 1 }
        }
        #expect(wrong.isEmpty, "\(wrong.joined(separator: "\n"))")
        #expect(passed == 89 && leftOutByICU4C == 4 && notDone == 5 && lenient == 428, "\(passed) \(leftOutByICU4C) \(notDone) \(lenient)")
    }
}
