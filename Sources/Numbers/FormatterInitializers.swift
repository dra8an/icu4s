// One form of each initializer of the small number formatters (decision 112): the same call for a locale known when
// the app is built and one known only at run time, so the user never needs to know how the data is cut.
//
//     DecimalFormatter(locale: "de")                  a string, known at run time or not
//     DecimalFormatter(locale: .de)                   a locale that the code names (the data tool then ships exactly it)
//
// Every initializer is @_alwaysEmitIntoClient: its body, which calls the functions of the data structs, is compiled into
// the app, so the app's object files show the data tool the kinds, the named values and the values taken at run time,
// as the functions of the data structs do (`NumberFormat.tables.decimalFormatter(in:)` stays as the lower form).

import ICU4S

extension DecimalFormatter {
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, inLocaleIdentifier: locale)
    }

}

extension PercentFormatter {
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, inLocaleIdentifier: locale)
    }

}

extension ScientificFormatter {
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, inLocaleIdentifier: locale)
    }

}

// Whether the data has all that the full data has for the locale (and the currency): a locale that the data does not have
// is written with its parent's data or root's, a currency with its code.
extension DecimalFormatter { public var isComplete: Bool { writer.isComplete } }
extension PercentFormatter { public var isComplete: Bool { writer.isComplete } }
extension ScientificFormatter { public var isComplete: Bool { writer.isComplete } }
