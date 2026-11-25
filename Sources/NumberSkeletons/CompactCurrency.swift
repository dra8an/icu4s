// The lower layer (NumberOptionsFormatter) in compact notation ("1.2K") and for amounts of money in compact notation
// ("$1.2K"), with the parts of the modules CompactNumbers and Currencies (decision 117).

import CData
import CompactNumbers
import Currencies
import Core
import Numbers
import NumberingSystems

extension CompactCurrencyFormat: @unchecked @retroactive Sendable {}

extension CompactCurrencyFormat {
    /// A formatter of amounts in compact notation ("$1.2K"), in a currency and a locale that the code names.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in compact notation, in a currency that the code names and a locale that is known only at run time.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, identifier)
    }

    /// A formatter of amounts in compact notation, in a currency that is known only at run time ("EUR").
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(currencyCode, options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in compact notation, in a currency and a locale that are known only at run time.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(currencyCode, options, identifier)
    }

    func resolve(_ currency: String?, _ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if let currency { options.unit = .currency(currency) }
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  compact: compactPatterns(TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact"), locale: locale),
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"),
                                  currency: currencyFacts(TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies"), locale: locale))
    }
}

extension CompactNumberFormat {
    /// A formatter of numbers in compact notation, in a locale that the code names. With settings that have another
    /// notation, the notation is the short compact one ("1.2K").
    public func formatter(_ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation, in a locale that is known only at run time.
    public func formatter(_ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(options, identifier)
    }

    package func resolve(_ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  compact: compactPatterns(TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact"), locale: locale),
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"))
    }
}

extension CurrencyFormat {
    // The lower layer's formatter of amounts of money. A currency is a value that the code names (`.eur`): the tool sees it and ships the names of this currency.
    // The functions with `currencyCode:` take the 3 letters at run time; then the configuration of the app lists
    // the currencies to ship.

    /// A formatter of amounts in a currency that the code names, in a locale that the code names.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency that the code names, in a locale that is known only at run time.
    public func formatter(currency: CurrencyIdentifier, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(String(cString: currency.code), options, identifier)
    }

    /// A formatter of amounts in a currency that is known only at run time ("EUR").
    /// `currencyCode`: nil when the settings already have a currency.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(currencyCode, options, String(cString: locale.identifier))
    }

    /// A formatter of amounts in a currency and a locale that are known only at run time.
    public func formatter(currencyCode: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(currencyCode, options, identifier)
    }

    package func resolve(_ currency: String?, _ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if let currency { options.unit = .currency(currency) }
        return NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, options: options,
                                  plurals: TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"),
                                  currency: currencyFacts(TableReader(table: self.currencies, locales: self.locales, kind: 9, name: "currencies"), locale: locale))
    }
}
