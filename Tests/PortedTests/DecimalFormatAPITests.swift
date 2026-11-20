// dcfmapts.cpp of ICU4C: the tests of DecimalFormat's API that format. The getters, the setters of symbols and
// affixes, writing a pattern back, parsing and the errors of the C++ objects are not here.

import Testing
@testable import ICU4S
@testable import Numbers
@testable import CompactNumbers
@testable import Currencies
@testable import NumberSkeletons
import TestSupport

@Suite struct DecimalFormatAPITests {
    /// The grouping of "0" and "#,##0" in en, set off and on again (testAPI).
    @Test func testAPI() throws {
        var zero = try DecimalFormatModel("0", "en")
        zero.properties.groupingUsed = false
        #expect(zero.format(1111) == "1111")
        zero.properties.groupingUsed = true
        #expect(zero.format(1111) == "1111")
        var grouped = try DecimalFormatModel("#,##0", "en")
        grouped.properties.groupingUsed = false
        #expect(grouped.format(1111) == "1111")
        grouped.properties.groupingUsed = true
        #expect(grouped.format(1111) == "1,111")
    }

    /// 2.55 and -2.55 with a rounding increment of 1, in the first 7 rounding modes (the default format of en-US).
    @Test func testRounding() {
        let modes: [(RoundingMode, String, String)] = [(.ceiling, "3", "-2"), (.floor, "2", "-3"), (.down, "2", "-2"), (.up, "3", "-3"),
                                                          (.halfEven, "3", "-3"), (.halfDown, "3", "-3"), (.halfUp, "3", "-3")]
        for (mode, positive, negative) in modes {
            var format = DecimalFormatModel(style: 0, "en-US")
            format.properties.roundingMode = mode
            format.properties.roundingIncrement = 1.0
            #expect(format.format(2.55) == positive && format.format(-2.55) == negative, "\(mode)")
        }
    }

    /// The scale (a power of 10) of the default format with at most 4 fraction digits, then of "#,##0%".
    @Test func TestScale() throws {
        var format = DecimalFormatModel(style: 0, "en-US")
        format.properties.setMaximumFractionDigits(4)
        for (index, (value, scale, expected)) in [(100.0, 3, "100,000"), (10034.0, -2, "100.34"), (0.86, -3, "0.0009"), (-0.000455, 1, "-0%"),
                                                    (-0.000555, 1, "-1%"), (0.000455, 1, "0%"), (0.000555, 1, "1%")].enumerated() {
            if index > 2 { try format.applyPattern("#,##0%") }
            format.properties.multiplierScale = scale
            #expect(format.format(value) == expected, "\(value) \(scale)")
        }
    }

    /// "###" with the grouping set off, then on with a size of 3.
    @Test func TestBadFastpath() throws {
        var format = try DecimalFormatModel("###")
        #expect(format.format(1234) == "1234")
        format.properties.groupingUsed = false
        #expect(format.format(1234) == "1234")
        format.properties.groupingUsed = true
        format.properties.groupingSize = 3
        #expect(format.format(1234) == "1,234")
    }

    /// The number as the format rounds it (formatToDecimalQuantity): the steps of the formatter before the text,
    /// for a plain notation.
    func operands(_ format: DecimalFormatModel, _ input: DecimalQuantity) -> (operands: PluralOperands, negative: Bool, notFinite: Bool) {
        let formatter = format.formatter
        var value = input
        formatter.round(&value)
        value.minInteger = max(value.minInteger, formatter.options.minIntegerDigits)
        if let maximum = formatter.options.maxIntegerDigits { value.applyMaxInteger(maximum) }
        return (value.pluralOperands(), value.isNegative, value.isNaN || value.isInfinite)
    }

    /// The plural operands of a formatted number: v, f, t, i, n, whether it is whole, whether it is negative.
    @Test func TestFixedDecimal() throws {
        func check(_ format: DecimalFormatModel, _ input: DecimalQuantity, v: Int, f: UInt64, t: UInt64, i: UInt64, n: Double? = nil,
                   whole: Bool, negative: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
            let (o, isNegative, _) = operands(format, input)
            #expect(o.v == v && o.f == f && o.t == t && o.i == i, "v \(o.v) f \(o.f) t \(o.t) i \(o.i)", sourceLocation: sourceLocation)
            if let n { #expect(o.n == n, sourceLocation: sourceLocation) }
            #expect((o.t == 0) == whole && isNegative == negative, sourceLocation: sourceLocation)
        }
        func decimal(_ text: String) -> DecimalQuantity { DecimalQuantity(decimal: text)! }

        var format = try DecimalFormatModel("###")
        check(format, DecimalQuantity(44), v: 0, f: 0, t: 0, i: 44, n: 44, whole: true, negative: false)
        check(format, DecimalQuantity(-44), v: 0, f: 0, t: 0, i: 44, n: 44, whole: true, negative: true)

        format = try DecimalFormatModel("###.00##")
        for sign in [1.0, -1.0] {
            check(format, DecimalQuantity(sign * 123.456), v: 3, f: 456, t: 456, i: 123, n: 123.456, whole: false, negative: sign < 0)
        }
        format.properties.setMaximumIntegerDigits(2)
        for sign in [1.0, -1.0] {
            check(format, DecimalQuantity(sign * 123.456), v: 3, f: 456, t: 456, i: 23, n: 23.456, whole: false, negative: sign < 0)
        }
        format.properties.setMaximumIntegerDigits(2_000_000_000)
        format.properties.setMaximumFractionDigits(2)
        for sign in [1.0, -1.0] {
            check(format, DecimalQuantity(sign * 123.456), v: 2, f: 46, t: 46, i: 123, n: 123.46, whole: false, negative: sign < 0)
        }
        format.properties.setMaximumFractionDigits(6)
        format.properties.roundingIncrement = 7.3
        for sign in [1.0, -1.0] {
            check(format, DecimalQuantity(sign * 30.0), v: 2, f: 20, t: 2, i: 29, n: 29.2, whole: false, negative: sign < 0)
        }

        check(try DecimalFormatModel("###"), DecimalQuantity(123.456), v: 0, f: 0, t: 0, i: 123, whole: true, negative: false)
        check(try DecimalFormatModel("###.0"), DecimalQuantity(123.01), v: 1, f: 0, t: 0, i: 123, whole: true, negative: false)
        check(try DecimalFormatModel("###.0"), DecimalQuantity(123.06), v: 1, f: 1, t: 1, i: 123, whole: false, negative: false)
        format = try DecimalFormatModel("@@@@@")
        check(format, DecimalQuantity(123), v: 2, f: 0, t: 0, i: 123, whole: true, negative: false)
        check(format, DecimalQuantity(1.23), v: 4, f: 2300, t: 23, i: 1, whole: false, negative: false)
        #expect(operands(format, DecimalQuantity(Double.infinity)).notFinite)
        #expect(!operands(format, DecimalQuantity(0.0)).notFinite)
        #expect(operands(format, DecimalQuantity(Double.nan)).notFinite)

        // Decimal numbers of more digits than a double has.
        format = try DecimalFormatModel("#####################0.00####################")
        check(format, decimal("12.34"), v: 2, f: 34, t: 34, i: 12, whole: false, negative: false)
        check(format, decimal("12.3456789012345678900123456789"), v: 22, f: 3456789012345678900, t: 34567890123456789, i: 12, whole: false, negative: false)
        check(format, decimal("123456789012345678901234567890.123456789012345678901234567890"), v: 22, f: 1234567890123456789,
              t: 1234567890123456789, i: 345678901234567890, whole: false, negative: false)
        check(format, decimal("1.0000000000000000000012"), v: 22, f: 12, t: 12, i: 1, whole: false, negative: false)
        check(format, decimal("1.000000000000000000000012"), v: 2, f: 0, t: 0, i: 1, whole: true, negative: false)
        check(format, decimal("-1.0000000000000000000012"), v: 22, f: 12, t: 12, i: 1, whole: false, negative: true)
        check(format, decimal("1000000000000000000000.3"), v: 2, f: 30, t: 3, i: 0, whole: false, negative: false)
        check(format, decimal("1000000000000000050000.3"), v: 2, f: 30, t: 3, i: 50000, whole: false, negative: false)
        check(format, DecimalQuantity(4503599627370496), v: 2, f: 0, t: 0, i: 4503599627370496, whole: true, negative: false)
        check(format, DecimalQuantity(4503599627370497), v: 2, f: 0, t: 0, i: 4503599627370497, whole: true, negative: false)
        check(format, DecimalQuantity(Int(Int64.max)), v: 2, f: 0, t: 0, i: 223372036854775807, whole: true, negative: false)
    }
}
