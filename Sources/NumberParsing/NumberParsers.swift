// The parsers of the number formatters (decisions 218, 219, 228): each made with the same settings as its formatter,
// so that it reads what the formatter writes, in ICU4C's strict mode.

import ParsingCore
import Core
import Numbers

/// Reads a decimal number as `DecimalFormatter` writes it in a locale: "1.234,5" in German, "١٢٣٫٤" in Arabic. Strict, as
/// ICU4C's `DecimalFormat` with `setLenient(false)`: the locale's separators (or the strict sets of ICU4C that hold
/// them), groups of the pattern's sizes, the signs of the pattern, letters without regard to case.
public struct DecimalParser: Sendable {
    package let rules: NumberParseRules

    @usableFromInline
    package init(_ formatter: DecimalFormatter) { rules = NumberParseRules(writer: formatter.writer) }

    /// The number of the whole text ("-1,234.5"), or nil if the text is not a number of the formatter's form. "NaN" and
    /// "∞" are no `DecimalNumber`: nil.
    public func parse(_ text: String) -> DecimalNumber? { rules.parseWhole(text) }
}

extension DecimalParser {
    /// A parser of decimal numbers in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, grouping: NumberGrouping = .auto) {
        self.init(DecimalFormatter(locale: locale, grouping: grouping))
    }

    /// A parser of decimal numbers in a locale known only at run time ("de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String, grouping: NumberGrouping = .auto) {
        self.init(DecimalFormatter(locale: locale, grouping: grouping))
    }
}

/// Reads a percentage as `PercentFormatter` writes it: "12 %" in German is 0.12. Strict, as `DecimalParser`; the
/// percent sign must be where the pattern has it.
public struct PercentParser: Sendable {
    package let rules: NumberParseRules

    @usableFromInline
    package init(_ formatter: PercentFormatter) { rules = NumberParseRules(writer: formatter.writer) }

    /// The number of the whole text ("12%" is 0.12), or nil if the text is not a percentage of the formatter's form.
    public func parse(_ text: String) -> DecimalNumber? { rules.parseWhole(text) }
}

extension PercentParser {
    /// A parser of percentages in a locale that the code names (`.de`).
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self.init(PercentFormatter(locale: locale)) }

    /// A parser of percentages in a locale known only at run time ("de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self.init(PercentFormatter(locale: locale)) }
}

extension NumberParseRules {
    /// The value of the whole text; nil if the parse fails or stops before the end.
    package func parseWhole(_ text: String) -> DecimalNumber? {
        let units = Array(text.utf16)
        var parse = NumberParse(units, self)
        let result = parse.parse()
        guard result.charEnd == units.count else { return nil }
        return parse.value(result)
    }

    /// The value and the currency of the whole text; nil if the parse fails or stops before the end.
    package func parseWholeCurrency(_ text: String) -> (DecimalNumber, String)? {
        let units = Array(text.utf16)
        var parse = NumberParse(units, self)
        let result = parse.parse()
        guard result.charEnd == units.count, let value = parse.value(result), let names = currency, result.currency >= 0 else { return nil }
        return (value, names.codes[result.currency])
    }

    /// The currency's code of a parse (for the comparisons): the code of `currencyIndex`.
    package func currencyCode(_ index: Int) -> String? {
        guard let names = currency, index >= 0, index < names.codes.count else { return nil }
        return names.codes[index]
    }

    /// ICU4C's parse from a position: whether it succeeded, where it stopped (ICU4C's parse position, or its error
    /// index when it failed), the value, and "NaN", "Infinity" or "-Infinity" for those. For the comparisons and
    /// ICU4C's tests.
    package func parse(_ text: String, from start: Int = 0) -> (success: Bool, end: Int, value: DecimalNumber?, special: String?, currency: String?) {
        let units = Array(text.utf16)
        guard start < units.count else { return (false, start, nil, nil, nil) }
        var parse = NumberParse(units, self)
        let result = parse.parse(from: start)
        var special: String? = nil
        if result.flags & ParsedNumber.nan != 0 {
            special = "NaN"
        } else if result.flags & ParsedNumber.infinity != 0 {
            special = result.flags & ParsedNumber.negative != 0 ? "-Infinity" : "Infinity"
        }
        return (result.success, result.charEnd, parse.value(result), special, currencyCode(result.currency))
    }
}
