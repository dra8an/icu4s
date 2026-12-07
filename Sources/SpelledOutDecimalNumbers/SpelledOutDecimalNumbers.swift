// A DecimalNumber into SpelledOutNumberFormatter (overnight T23): the glue of the products SpelledOutNumbers and Numbers,
// so that a spell-out app does not carry Numbers, nor a number app the spell-out.

import CData
import Core
import Numbers
import SpelledOutNumbers

extension SpelledOutNumberFormatter {
    /// The text of a decimal number, as ICU4C's RuleBasedNumberFormat writes a decimal quantity: a whole number within
    /// 64 bits by the rules of whole numbers; else, if it rounds to a number within 64 bits, as a Double; else (a number
    /// too large for the rules) in the digits of the locale's decimal format.
    public func format(_ value: DecimalNumber) -> String {
        if let whole = SpelledOutDecimal.int64(value) { return format(Int(whole)) }
        if SpelledOutDecimal.int64(value.rounded(at: 0)) != nil {
            return format(Double(value.description) ?? 0)
        }
        return capitalized(NumberFormat(numbers: state.data.numbers, locales: state.data.locales)
            .decimalFormatter(inLocaleIdentifier: state.locale).format(value))
    }
}

enum SpelledOutDecimal {
    /// The number as an Int64, if it is whole and fits.
    static func int64(_ value: DecimalNumber) -> Int64? {
        guard value.isZero || value.nonzeroMagnitudeEnd >= 0 else { return nil }
        var text = value.description
        if text.hasPrefix("+") { text.removeFirst() }
        return Int64(text)
    }
}
