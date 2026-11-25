// One form of each initializer of the small number formatters (decision 112): the same call for a locale known when
// the app is built and one known only at run time, so the user never needs to know how the data is cut.
//
//     DecimalFormatter(locale: "de")                  a string, known at run time or not
//     DecimalFormatter(locale: .de)                   a locale that the code names (the data tool then ships exactly it)
//
// Every initializer is @_alwaysEmitIntoClient: its body, which calls the functions of the data structs, is compiled into
// the app, so the app's object files show the data tool the kinds, the named values and the values taken at run time,
// as the functions of the data structs do (`NumberFormat.tables.decimalFormatter(in:)` stays as the lower form).

import Core

extension DecimalFormatter {
    /// A formatter of decimal numbers in a locale that the code names (`.de`): the data tool gives the app exactly that locale's data; `grouping`: when to show group separators.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, in: locale)
    }

    /// A formatter of decimal numbers in a locale that is known only at run time (an identifier such as "de-AT"); `grouping`: when to show group separators.
    @_alwaysEmitIntoClient
    public init(locale: String, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, inLocaleIdentifier: locale)
    }

}

extension PercentFormatter {
    /// A formatter of percentages in a locale that the code names (`.de`): the data tool gives the app exactly that locale's data.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, in: locale)
    }

    /// A formatter of percentages in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, inLocaleIdentifier: locale)
    }

}

extension ScientificFormatter {
    /// A formatter of numbers in scientific notation in a locale that the code names (`.de`): the data tool gives the app exactly that locale's data; `engineering`: the exponent a multiple of 3.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, in: locale)
    }

    /// A formatter of numbers in scientific notation in a locale that is known only at run time (an identifier such as "de-AT"); `engineering`: the exponent a multiple of 3.
    @_alwaysEmitIntoClient
    public init(locale: String, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, inLocaleIdentifier: locale)
    }

}

// Whether the data has all that the full data has for the locale (and the currency): a locale that the data does not have
// is written with its parent's data or root's, a currency with its code.
extension DecimalFormatter {
    /// Whether the data has all that the full data has for the locale; if not, the locale's parent's or root's data
    /// writes the numbers.
    package var isComplete: Bool { writer.isComplete }
}
extension PercentFormatter {
    /// Whether the data has all that the full data has for the locale; if not, the locale's parent's or root's data
    /// writes the numbers.
    package var isComplete: Bool { writer.isComplete }
}
extension ScientificFormatter {
    /// Whether the data has all that the full data has for the locale; if not, the locale's parent's or root's data
    /// writes the numbers.
    package var isComplete: Bool { writer.isComplete }
}
