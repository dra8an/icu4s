// The formatting components: numbers and dates (the rows of Verification/benchmarks/benchmark-plan.md). The numbers
// have at most 6 digits after the point and no trailing zeros, so that ICU4C's default precision writes what icu4s's
// small formatters write; the currency rounds to its digits on both sides.

import Core
import Numbers
import Currencies
import CompactNumbers
import NumberSkeletons
import Plurals
import DatePatterns

/// 2,000 numbers from -50,000,000.00 to +50,000,000, with 0 to 2 digits after the point.
let benchNumbers: [String] = (0..<2_000).map { i in
    let cents = i * 7_919 * 313 % 10_000_000_000 - 5_000_000_000
    var text = String(cents.magnitude / 100)
    let fraction = cents.magnitude % 100
    if fraction != 0 { text += fraction % 10 == 0 ? "." + String(fraction / 10) : (fraction < 10 ? ".0" : ".") + String(fraction) }
    return (cents < 0 ? "-" : "") + text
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
        measure("date.create.long-short.\(locale)", items: 1) {
            var hash = OutputHash()
            hash.add(DatePatternFormatter(date: .long, time: .short, calendar: .gregorian, locale: locale)
                .format(secondsSince1970: 0, in: berlin))
            return hash.value
        }
    }
}
