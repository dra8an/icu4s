// The small number formatters of decision 109 by their names in Verification/formatter-cases.txt, for icu4s-verify
// formatters and for FormatterGoldenTests.

import Core
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
import NumberRanges
import Units

/// The formatters of decision 109, with both of the functions that the cases call.
public protocol SmallNumberFormatter {
    func format(_ number: DecimalNumber) -> String
    func format(_ value: Double) -> String
}
extension DecimalFormatter: SmallNumberFormatter {}
extension PercentFormatter: SmallNumberFormatter {}
extension ScientificFormatter: SmallNumberFormatter {}
extension CompactDecimalFormatter: SmallNumberFormatter {}
extension CurrencyFormatter: SmallNumberFormatter {}
extension UnitsFormatter: SmallNumberFormatter {}

/// A formatter of decision 109 by its name in Verification/formatter-cases.txt ("decimal off", "percent approximate",
/// "currency EUR long", "units meter short"), for a locale: its function that formats a DecimalNumber.
public func smallNumberFormatter(_ name: String, locale: String) -> (DecimalNumber) -> String {
    let formatter = smallNumberFormatterValue(name, locale: locale)
    return { formatter.format($0) }
}

/// A formatter of decision 109 by its name in Verification/formatter-cases.txt, for a locale.
public func smallNumberFormatterValue(_ name: String, locale: String) -> any SmallNumberFormatter {
    let data = LoadedData.full
    func grouping(_ name: String) -> NumberGrouping {
        switch name { case "off": .off; case "min2": .min2; case "onAligned": .onAligned; case "thousands": .thousands; default: .auto }
    }
    let words = name.split(separator: " ").map(String.init)
    switch words[0] {
    case "decimal": return data.numberFormat.decimalFormatter(grouping: grouping(words[1]), inLocaleIdentifier: locale)
    case "percent":
        let display: PercentFormatter.Display = words[1] == "approximate" ? .approximate : words[1] == "explicitSign" ? .explicitSign : .standard
        return data.numberFormat.percentFormatter(display: display, inLocaleIdentifier: locale)
    case "scientific", "engineering":
        return data.numberFormat.scientificFormatter(engineering: words[0] == "engineering", inLocaleIdentifier: locale)
    case "compact": return data.compactNumberFormat.compactDecimalFormatter(long: words[1] == "long", inLocaleIdentifier: locale)
    case "currency":
        let width: CurrencyFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
        return data.currencyFormat.currencyFormatter(currencyCode: words[1], width: width, inLocaleIdentifier: locale)
    case "units":
        let width: UnitsFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
        return data.unitFormat.unitsFormatter(unitIdentifier: words[1], width: width, inLocaleIdentifier: locale)
    default: fatalError("formatter \(name)")
    }
}

/// The text of a case of Verification/formatter-cases.txt: one number, or a range "a..b" ("range decimal auto"). nil for a
/// number that DecimalNumber does not read.
public func smallNumberFormatterCase(_ name: String, _ number: String, locale: String) -> String? {
    if ["NaN", "Infinity", "-Infinity"].contains(number) {   // through format(_: Double)
        return smallNumberFormatterValue(name, locale: locale).format(Double(number == "NaN" ? "nan" : number.lowercased())!)
    }
    guard name.hasPrefix("range ") else { return DecimalNumber(number).map(smallNumberFormatter(name, locale: locale)) }
    let ends = number.components(separatedBy: "..")
    guard ends.count == 2 else { return nil }
    let data = LoadedData.full
    let words = name.split(separator: " ").dropFirst().map(String.init)
    // NaN and the infinities go to formatRange(_: Double, _: Double) with both ends, the rest as DecimalNumber reads them.
    let nonFinite = ["NaN", "Infinity", "-Infinity"]
    if nonFinite.contains(ends[0]) || nonFinite.contains(ends[1]) {
        func double(_ text: String) -> Double { text == "NaN" ? .nan : text == "Infinity" ? .infinity : text == "-Infinity" ? -.infinity : Double(text)! }
        let (a, b) = (double(ends[0]), double(ends[1]))
        switch words[0] {
        case "decimal": return data.numberFormat.decimalFormatter(grouping: words[1] == "off" ? .off : .auto, inLocaleIdentifier: locale).formatRange(a, b)
        case "percent": return data.numberFormat.percentFormatter(inLocaleIdentifier: locale).formatRange(a, b)
        case "compact": return data.compactNumberFormat.compactDecimalFormatter(long: words[1] == "long", inLocaleIdentifier: locale).formatRange(a, b)
        case "currency":
            let width: CurrencyFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
            return data.currencyFormat.currencyFormatter(currencyCode: words[1], width: width, inLocaleIdentifier: locale).formatRange(a, b)
        default: fatalError("range formatter \(name)")
        }
    }
    guard let a = DecimalNumber(ends[0]), let b = DecimalNumber(ends[1]) else { return nil }
    switch words[0] {
    case "decimal": return data.numberFormat.decimalFormatter(grouping: words[1] == "off" ? .off : .auto, inLocaleIdentifier: locale).formatRange(a, b)
    case "percent": return data.numberFormat.percentFormatter(inLocaleIdentifier: locale).formatRange(a, b)
    case "compact": return data.compactNumberFormat.compactDecimalFormatter(long: words[1] == "long", inLocaleIdentifier: locale).formatRange(a, b)
    case "currency":
        let width: CurrencyFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
        return data.currencyFormat.currencyFormatter(currencyCode: words[1], width: width, inLocaleIdentifier: locale).formatRange(a, b)
    default: fatalError("range formatter \(name)")
    }
}
