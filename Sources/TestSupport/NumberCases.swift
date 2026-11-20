// The formatter for a number skeleton of ICU4C, as the tests and the comparison with ICU4C make it.

import ICU4S
import Numbers
import CompactNumbers
import Currencies
import NumberSkeletons
import Units

/// The formatter of the library for a number skeleton of ICU. nil: the library does not take the skeleton,
/// or its formatter says that it cannot do a part of it (a unit of measure, a percentage as a unit).
public func numberFormatter(skeleton: String, locale: String, data full: LoadedData = .full) -> NumberOptionsFormatter? {
    guard let options = NumberOptions(skeleton: skeleton) else { return nil }
    return numberFormatter(options: options, locale: locale, data: full)
}

/// A formatter with the settings, from the table that they need (units, currencies, compact notation).
public func numberFormatter(options: NumberOptions, locale: String, data full: LoadedData = .full) -> NumberOptionsFormatter? {
    var isCompact = false
    if case .compact = options.notation { isCompact = true }
    let formatter: NumberOptionsFormatter
    var isMixed = false
    if case .measure(let name) = options.unit { isMixed = name.contains("-and-") }
    if options.usage != nil || isMixed {
        formatter = full.convertedUnitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale)
    } else if options.isUnitOfMeasure {
        formatter = isCompact ? full.compactUnitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale)
            : full.unitFormat.formatter(unitIdentifier: nil, options, inLocaleIdentifier: locale)
    } else if case .currency = options.unit {
        formatter = isCompact ? full.compactCurrencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
            : full.currencyFormat.formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
    } else {
        formatter = isCompact ? full.compactNumberFormat.formatter(options, inLocaleIdentifier: locale) : full.numberFormat.formatter(options, inLocaleIdentifier: locale)
    }
    return formatter.missing.isEmpty ? formatter : nil
}

