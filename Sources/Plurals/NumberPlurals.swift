// The form of a number (a DecimalNumber, or any PluralOperandsConvertible), and the rules and the plural ranges of a
// locale for a number formatter.

import Core

extension PluralRuleSet {
    /// The plural form of a number as it is shown (a DecimalNumber of the module Numbers): "1" is one, "1.0" and "1.50" are other in English (ICU4X's
    /// PluralRules::category_for of a Decimal).
    public func category(for number: some PluralOperandsConvertible) -> PluralCategory {
        rules.category(number.pluralOperands)
    }
}

/// The plural rules of a locale (cardinal), and its plural ranges (3 digits for each pair of forms: start, end, result).
package func pluralRulesAndRanges(_ plurals: TableReader, locale: String) -> (rules: CompiledPluralRules, ranges: String) {
    let start = LocaleStart(table: plurals, kind: "plurals", identifier: locale).start
    let text = plurals.find(from: start, key: 0).map { plurals.string($0.reference) }
    return (CompiledPluralRules(text ?? ""), plurals.find(from: start, key: 2).map { plurals.string($0.reference) } ?? "")
}
