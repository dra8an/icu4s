// The formatting components: numbers and dates (the rows of Verification/benchmarks/benchmark-plan.md). The numbers
// have at most 6 digits after the point and no trailing zeros, so that ICU4C's default precision writes what icu4s's
// small formatters write; the currency rounds to its digits on both sides.

import Core
import Numbers
import Currencies
import NumberParsing
import CurrencyParsing
import CompactNumbers
import NumberSkeletons
import SpelledOutNumbers
import Plurals
import DatePatterns
import DatePatternParsing

/// 2,000 numbers from -50,000,000.00 to +50,000,000, with 0 to 2 digits after the point.
let benchNumbers: [String] = (0..<2_000).map { i in
    let cents = i * 7_919 * 313 % 10_000_000_000 - 5_000_000_000
    var text = String(cents.magnitude / 100)
    let fraction = cents.magnitude % 100
    if fraction != 0 { text += fraction % 10 == 0 ? "." + String(fraction / 10) : (fraction < 10 ? ".0" : ".") + String(fraction) }
    return (cents < 0 ? "-" : "") + text
}

/// Spelled-out numbers (overnight T23): the whole parts of the benchmark's numbers (below 10^15) with the numbering
/// style, ICU4C's default rule set of URBNF_SPELLOUT.
func spelloutRows() {
    let values = benchNumbers.map { Int(Double($0)!.truncatingRemainder(dividingBy: 1e15)) }
    for locale in ["en", "de", "ru", "ar", "hi", "ja"] {
        let spellout = SpelledOutNumberFormatter(.numbering, locale: locale)!
        measure("number.spellout.\(locale)", items: values.count) {
            var hash = OutputHash()
            for value in values { hash.add(spellout.format(value)) }
            return hash.value
        }
    }
}

func numberRows() {
    let values = benchNumbers.map { DecimalNumber($0)! }
    for locale in ["en", "de", "ar", "hi", "ja"] {
        let decimal = DecimalFormatter(locale: locale), percent = PercentFormatter(locale: locale)
        let currency = CurrencyFormatter(currency: "EUR", locale: locale), compact = CompactDecimalFormatter(locale: locale)
        let rules = PluralRuleSet(locale: locale)
        measure("number.decimal.\(locale)", items: values.count) {
            var hash = OutputHash()
            for value in values { hash.add(decimal.format(value)) }
            return hash.value
        }
        measure("number.percent.\(locale)", items: values.count) {
            var hash = OutputHash()
            for value in values { hash.add(percent.format(value)) }
            return hash.value
        }
        measure("number.currency.\(locale)", items: values.count) {
            var hash = OutputHash()
            for value in values { hash.add(currency.format(value)) }
            return hash.value
        }
        // The formatter of number options (NumberSkeletons, ICU4C's NumberFormatter): sign always, 2 fraction digits.
        var options = NumberOptions()
        options.sign = .always
        options.precision = .fraction(min: 2, max: 2)
        let optionsFormatter = NumberOptionsFormatter(options, locale: locale)
        measure("number.options.\(locale)", items: benchNumbers.count) {
            var hash = OutputHash()
            for text in benchNumbers { hash.add(optionsFormatter.format(decimal: text) ?? "") }
            return hash.value
        }
        measure("number.compact.\(locale)", items: values.count) {
            var hash = OutputHash()
            for value in values { hash.add(compact.format(value)) }
            return hash.value
        }
        // The parsers (overnight T21): what the formatters wrote, read back; the hash of the value in hundredths (in
        // ten-thousandths for the percent: its value is a hundredth of the number).
        let decimalTexts = values.map { decimal.format($0) }, percentTexts = values.map { percent.format($0) }
        // Swiss francs: ICU4C does not read a currency of one character at the end after the currency spacing ("1.234,50 €";
        // Docs/ICU4C-bugs/numbers/Currency-after-spacing-at-the-end-not-read.md).
        let francs = CurrencyFormatter(currency: "CHF", locale: locale)
        let currencyTexts = values.map { francs.format($0) }
        let decimalParser = DecimalParser(locale: locale), percentParser = PercentParser(locale: locale)
        let currencyParser = CurrencyParser(currency: "CHF", locale: locale)
        func scaled(_ number: DecimalNumber?, _ factor: Double) -> String {
            guard let number, let value = Double(number.description) else { return "fail" }
            return String(Int64((value * factor).rounded()))
        }
        measure("number.parse.decimal.\(locale)", items: values.count) {
            var hash = OutputHash()
            for text in decimalTexts { hash.add(scaled(decimalParser.parse(text), 100)) }
            return hash.value
        }
        measure("number.parse.percent.\(locale)", items: values.count) {
            var hash = OutputHash()
            for text in percentTexts { hash.add(scaled(percentParser.parse(text), 10_000)) }
            return hash.value
        }
        measure("number.parse.currency.\(locale)", items: values.count) {
            var hash = OutputHash()
            for text in currencyTexts { hash.add(scaled(currencyParser.parse(text)?.amount, 100)) }
            return hash.value
        }
        measure("number.create.decimal.\(locale)", items: 1) {
            var hash = OutputHash()
            hash.add(DecimalFormatter(locale: locale).format(1))
            return hash.value
        }
        measure("plural.select.\(locale)", items: values.count) {
            var hash = OutputHash()
            // The keyword (rawValue), as the ICU4C side hashes it ("\(category)" goes through reflection).
            for value in values { hash.add(rules.category(for: value).rawValue) }
            return hash.value
        }
    }
}

/// 1,000 moments from 1990 to 2040, a little more than 18 days apart, at changing times of day.
let benchMoments: [Double] = (0..<1_000).map { 631_152_000 + Double($0) * 1_580_123.0 }

func dateRows() {
    let berlin = TimeZoneRules(.europe_berlin)
    for locale in ["en", "de", "ar", "hi", "ja"] {
        let formatter = DatePatternFormatter(date: .long, time: .short, calendar: .gregorian, locale: locale)
        measure("date.pattern.long-short.\(locale)", items: benchMoments.count) {
            var hash = OutputHash()
            for moment in benchMoments { hash.add(formatter.format(secondsSince1970: moment, in: berlin)) }
            return hash.value
        }
        // The date parser (overnight T22): the long date with the medium time, in UTC, read back; the hash of the seconds.
        let parseFormatter = DatePatternFormatter(date: .long, time: .medium, calendar: .gregorian, locale: locale)
        let parser = DatePatternParser(date: .long, time: .medium, calendar: .gregorian, locale: locale)
        let parseTexts = benchMoments.map { parseFormatter.format(secondsSince1970: $0, offsetFromUTC: 0) }
        measure("date.parse.long-medium.\(locale)", items: parseTexts.count) {
            var hash = OutputHash()
            for text in parseTexts { hash.add(parser.parse(text).map { String(Int64($0)) } ?? "fail") }
            return hash.value
        }
        measure("date.create.long-short.\(locale)", items: 1) {
            var hash = OutputHash()
            hash.add(DatePatternFormatter(date: .long, time: .short, calendar: .gregorian, locale: locale)
                .format(secondsSince1970: 0, in: berlin))
            return hash.value
        }
    }
}
