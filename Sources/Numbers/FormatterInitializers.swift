// One form of each initializer of the small number formatters (decision 112): the same call for a locale known when
// the app is built and one known only at run time, so the user never needs to know how the data is cut.
//
//     DecimalFormatter(locale: "de")                  a string, known at run time or not
//     DecimalFormatter(locale: Locale.current)        a Foundation locale
//     DecimalFormatter(locale: .de)                   a locale that the code names (the data tool then ships exactly it)
//
// Every initializer is @_alwaysEmitIntoClient: its body, which calls the functions of the data structs, is compiled into
// the app, so the app's object files show the data tool the kinds, the named values and the values taken at run time,
// as the functions of the data structs do (`NumberFormat.tables.decimalFormatter(in:)` stays as the lower form).

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import ICU4S

extension DecimalFormatter {
    @_alwaysEmitIntoClient
    public init(locale: ICULocale, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, grouping: NumberGrouping = .auto) {
        self = NumberFormat.tables.decimalFormatter(grouping: grouping, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: Locale, grouping: NumberGrouping = .auto) {
        self.init(locale: locale.identifier(.bcp47), grouping: grouping)
    }
}

extension PercentFormatter {
    @_alwaysEmitIntoClient
    public init(locale: ICULocale, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, display: Display = .standard) {
        self = NumberFormat.tables.percentFormatter(display: display, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: Locale, display: Display = .standard) {
        self.init(locale: locale.identifier(.bcp47), display: display)
    }
}

extension ScientificFormatter {
    @_alwaysEmitIntoClient
    public init(locale: ICULocale, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, engineering: Bool = false) {
        self = NumberFormat.tables.scientificFormatter(engineering: engineering, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: Locale, engineering: Bool = false) {
        self.init(locale: locale.identifier(.bcp47), engineering: engineering)
    }
}

extension CompactDecimalFormatter {
    @_alwaysEmitIntoClient
    public init(locale: ICULocale, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: Locale, long: Bool = false) {
        self.init(locale: locale.identifier(.bcp47), long: long)
    }
}

extension CurrencyFormatter {
    /// A currency by its 3 letters ("EUR"), known at run time or not.
    @_alwaysEmitIntoClient
    public init(currency: String, width: Width = .short, locale: String) {
        self = CurrencyFormat.tables.currencyFormatter(currencyCode: currency, width: width, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(currency: String, width: Width = .short, locale: ICULocale) {
        self = CurrencyFormat.tables.currencyFormatter(currencyCode: currency, width: width, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(currency: String, width: Width = .short, locale: Locale) {
        self.init(currency: currency, width: width, locale: locale.identifier(.bcp47))
    }

    /// A currency that the code names (`.eur`): the data tool then ships exactly it.
    @_alwaysEmitIntoClient
    public init(currency: CurrencyIdentifier, width: Width = .short, locale: String) {
        self = CurrencyFormat.tables.currencyFormatter(currency: currency, width: width, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(currency: CurrencyIdentifier, width: Width = .short, locale: ICULocale) {
        self = CurrencyFormat.tables.currencyFormatter(currency: currency, width: width, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(currency: CurrencyIdentifier, width: Width = .short, locale: Locale) {
        self.init(currency: currency, width: width, locale: locale.identifier(.bcp47))
    }
}

// Whether the data has all that the full data has for the locale (and the currency): a locale that the data does not have
// is written with its parent's data or root's, a currency with its code.
extension DecimalFormatter { public var isComplete: Bool { base.isComplete } }
extension PercentFormatter { public var isComplete: Bool { base.isComplete } }
extension ScientificFormatter { public var isComplete: Bool { base.isComplete } }
extension CompactDecimalFormatter { public var isComplete: Bool { base.isComplete && base.missing.isEmpty } }
extension CurrencyFormatter { public var isComplete: Bool { base.isComplete && base.missing.isEmpty } }
