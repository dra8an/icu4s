// ICU4X's tests of its decimal, percent, units, relative time and compact formatters, on icu4s's formatters of the same
// shape: Tests/Golden/icu4x-formatter-tests.json from Verification/icu4x_formatter_cases.py (each case names the line of
// ICU4X's source that has its expected text). Ported on 2026-11-24, after CurrencyFormatter was found to differ from
// ICU4X ("€5" against "€5.00"; its own tests are CurrencyFormatterICU4XTests): these formatters had no ICU4X tests either.
//
// Where icu4s follows ICU4C 80 and not ICU4X (the bar is ICU4C), `icu4c` gives ICU4C's text and the reason, checked with
// the ICU4C oracles.

import Foundation
import Testing
import Core
import Numbers
import RelativeDates
import Units
import CompactNumbers
import TestSupport

struct ICU4XFormatterTests {
    struct Case: Sendable, CustomStringConvertible {
        let formatter: String, settings: String, locale: String, value: String, expected: String, source: String
        var description: String { "\(formatter) \(settings) \(locale) \(value) (\(source))" }
    }

    static let cases: [Case] = {
        let data = try! Data(contentsOf: URL(fileURLWithPath: LoadedData.checkout + "/Tests/Golden/icu4x-formatter-tests.json"))
        return (try! JSONSerialization.jsonObject(with: data) as! [[String: String]]).map {
            Case(formatter: $0["formatter"]!, settings: $0["settings"]!, locale: $0["locale"]!, value: $0["value"]!,
                 expected: $0["expected"]!, source: $0["source"]!)
        }
    }()

    /// Where icu4s gives ICU4C's text, not ICU4X's: the case's source, ICU4C's text.
    static let icu4c: [String: String] = [
        // A numbering system that the locale's data has no symbols for: ICU4C takes that system's own symbols (root's),
        // ICU4X keeps the locale's symbols with the system's digits (checked with icu_formatters.cpp, 2026-11-24).
        "components/decimal/src/decimal_formatter.rs:270": "١٬٢٣٤",   // en-u-nu-arab; ICU4X: ١,٢٣٤
        "components/decimal/src/decimal_formatter.rs:276": "๑,๒๓๔",   // ar-EG-u-nu-thai; ICU4X: ๑٬๒๓๔
        // Anii's percent pattern is "% #,#0" (CLDR 49): ICU4C groups the digits by two as the pattern says ("% 1 23 45" in
        // Verification's formatters-icu.txt for 12345); ICU4X takes the grouping of the decimal pattern.
        "components/experimental/src/dimension/percent/format.rs:193": "%\u{A0}1\u{202F}23\u{202F}45,67",
        "components/experimental/src/dimension/percent/format.rs:198": "%\u{A0}-1\u{202F}23\u{202F}45,67",
        "components/experimental/src/dimension/percent/format.rs:210": "%\u{A0}~1\u{202F}23\u{202F}45,67",
        "components/experimental/src/dimension/percent/format.rs:221": "%\u{A0}+1\u{202F}23\u{202F}45,67",
        // The long width of square meters in English: CLDR 49 has "{0} square meters" and ICU4C writes "1,000 square meters"
        // (unit-width-full-name); ICU4X's tests expect the short "1,000 m²" for en-US (its French long case has the words).
        "components/experimental/src/dimension/units/categorized_formatter.rs:465": "1,000 square meters",
        "components/experimental/src/dimension/units/categorized_formatter.rs:522": "1,000 square meters",
        "components/experimental/src/dimension/units/categorized_formatter.rs:586": "1,000 square meters",
    ]

    static func text(_ one: Case) -> String? {
        let number = DecimalNumber(one.value)!
        switch one.formatter {
        case "decimal":
            return full.numberFormat.decimalFormatter(inLocaleIdentifier: one.locale).format(number)
        case "percent":
            let display: PercentFormatter.Display = switch one.settings {
            case "approximate": .approximate
            case "explicitSign": .explicitSign
            default: .standard
            }
            return full.numberFormat.percentFormatter(display: display, inLocaleIdentifier: one.locale).format(number)
        case "relative":
            let words = one.settings.split(separator: " ")
            if words.count > 3 { return nil }   // a grouping strategy: see notApplicable
            let width: RelativeDateStyle = words[0] == "long" ? .long : words[0] == "short" ? .short : .narrow
            let unit = RelativeTimeFormatter.Unit.allCases.first { "\($0)" == words[1] }!
            return full.relativeDateFormat.relativeTimeFormatter(unit: unit, width: width, numeric: words[2] == "auto" ? .auto : .always,
                                                                 inLocaleIdentifier: one.locale).format(number)
        case "units":
            let words = one.settings.split(separator: " ")
            let width: UnitsFormatter.Width = words[1] == "long" ? .long : words[1] == "short" ? .short : .narrow
            return full.unitFormat.unitsFormatter(unitIdentifier: String(words[0]), width: width, inLocaleIdentifier: one.locale)
                .format(number)
        case "compact":
            if one.settings.contains("grouping") { return nil }   // see notApplicable
            return full.compactNumberFormat.compactDecimalFormatter(long: one.settings == "long", inLocaleIdentifier: one.locale)
                .format(number)
        default:
            return nil
        }
    }

    /// The cases with an option that icu4s's formatter does not have: ICU4X's grouping strategies of RelativeTimeFormatter
    /// (Min2, Never) and of CompactDecimalFormatter (Always, Never). icu4s writes them with the locale's grouping, as
    /// ICU4C's RelativeDateTimeFormatter and its compact notation do (the lower layer, `NumberOptions`, has the strategies).
    /// Not taken at all: ICU4X's `format_with_exponent` and the plural form of a compact number (`plural` test), which
    /// icu4s's CompactDecimalFormatter does not have.
    static let notApplicable: Set<String> = [
        "components/decimal/src/compact_formatter.rs:664", "components/decimal/src/compact_formatter.rs:665",
        "components/decimal/src/compact_formatter.rs:670", "components/decimal/src/compact_formatter.rs:671",
        "components/decimal/src/compact_formatter.rs:682", "components/decimal/src/compact_formatter.rs:683",
        "components/decimal/src/compact_formatter.rs:688", "components/decimal/src/compact_formatter.rs:689",
        "components/experimental/tests/relativetime/tests.rs:1177", "components/experimental/tests/relativetime/tests.rs:1178",
        "components/experimental/tests/relativetime/tests.rs:1187", "components/experimental/tests/relativetime/tests.rs:1188",
    ]

    @Test func counts() {
        #expect(Self.cases.count == 22 + 17 + 38 + 672 + 16)
        #expect(Self.cases.filter { Self.text($0) == nil }.map(\.source).sorted() == Self.notApplicable.sorted())
        #expect(Self.icu4c.keys.allSatisfy { key in Self.cases.contains { $0.source == key } })
    }

    @Test(arguments: cases.filter { !notApplicable.contains($0.source) }) func icu4xCase(_ one: Case) {
        let text = Self.text(one)
        let expected = Self.icu4c[one.source] ?? one.expected
        #expect(text.map { $0.unicodeScalars.elementsEqual(expected.unicodeScalars) } == true,
                "\(one): \(text ?? "nil") (expected: \(expected))")
    }
}
