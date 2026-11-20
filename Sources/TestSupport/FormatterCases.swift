// The small number formatters of decision 109 by their names in Verification/formatter-cases.txt, for icu4s-verify
// formatters and for FormatterGoldenTests.

import ICU4S
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
import NumberRanges
import Units

/// A formatter of decision 109 by its name in Verification/formatter-cases.txt ("decimal off", "percent approximate",
/// "currency EUR long", "units meter short"), for a locale: its function that formats a DecimalNumber.
public func smallNumberFormatter(_ name: String, locale: String) -> (DecimalNumber) -> String {
    let data = LoadedData.full
    func grouping(_ name: String) -> NumberGrouping {
        switch name { case "off": .off; case "min2": .min2; case "onAligned": .onAligned; case "thousands": .thousands; default: .auto }
    }
    let words = name.split(separator: " ").map(String.init)
    switch words[0] {
    case "decimal": return data.numberFormat.decimalFormatter(grouping: grouping(words[1]), inLocaleIdentifier: locale).format
    case "percent":
        let display: PercentFormatter.Display = words[1] == "approximate" ? .approximate : words[1] == "explicitSign" ? .explicitSign : .standard
        return data.numberFormat.percentFormatter(display: display, inLocaleIdentifier: locale).format
    case "scientific", "engineering":
        return data.numberFormat.scientificFormatter(engineering: words[0] == "engineering", inLocaleIdentifier: locale).format
    case "compact": return data.compactNumberFormat.compactDecimalFormatter(long: words[1] == "long", inLocaleIdentifier: locale).format
    case "currency":
        let width: CurrencyFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
        return data.currencyFormat.currencyFormatter(currencyCode: words[1], width: width, inLocaleIdentifier: locale).format
    case "units":
        let width: UnitsFormatter.Width = words[2] == "long" ? .long : words[2] == "narrow" ? .narrow : .short
        return data.unitFormat.unitsFormatter(unitIdentifier: words[1], width: width, inLocaleIdentifier: locale).format
    default: fatalError("formatter \(name)")
    }
}

/// The text of a case of Verification/formatter-cases.txt: one number, or a range "a..b" ("range decimal auto"). nil for a
/// number that DecimalNumber does not read.
public func smallNumberFormatterCase(_ name: String, _ number: String, locale: String) -> String? {
    guard name.hasPrefix("range ") else { return DecimalNumber(number).map(smallNumberFormatter(name, locale: locale)) }
    let ends = number.components(separatedBy: "..")
    guard ends.count == 2, let a = DecimalNumber(ends[0]), let b = DecimalNumber(ends[1]) else { return nil }
    let data = LoadedData.full
    let words = name.split(separator: " ").dropFirst().map(String.init)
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
