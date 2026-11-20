// The small formatter of compact notation (decision 109), with its one form of initializer (decision 112): see
// Numbers/DecimalFormatters.swift and Numbers/FormatterInitializers.swift. A module of its own (decision 117): an app that
// writes no compact numbers does not carry the compact patterns and their code.

import ICU4S
import Numbers

/// Writes a number in compact notation: "1.2K", or long "1.2 thousand". The number is rounded as ICU4X and ICU4C do it:
/// to a whole number of the unit, or to 2 significant digits. ICU4X's CompactDecimalFormatter.
public struct CompactDecimalFormatter: Sendable {
    /// The formatter of the lower layer, in a box: a copy of this formatter is one reference (a struct of the size of
    /// NumberOptionsFormatter would give every app large code to copy it).
    let storage: NumberFormatterBox
    package var base: NumberOptionsFormatter { storage.value }

    init(base: NumberOptionsFormatter) { storage = NumberFormatterBox(base) }

    public func format(_ number: DecimalNumber) -> String { base.format(number, asIs: false) }
}

extension CompactNumberFormat {
    /// A formatter of numbers in compact notation: short ("1.2K") or long ("1.2 thousand").
    public func compactDecimalFormatter(long: Bool = false, in locale: LocaleIdentifier) -> CompactDecimalFormatter {
        CompactDecimalFormatter(base: resolve(compactOptions(long), String(cString: locale.identifier)))
    }

    public func compactDecimalFormatter(long: Bool = false, inLocaleIdentifier identifier: String) -> CompactDecimalFormatter {
        CompactDecimalFormatter(base: resolve(compactOptions(long), identifier))
    }

    func compactOptions(_ long: Bool) -> NumberOptions {
        var options = NumberOptions()
        options.notation = .compact(long: long)
        return options
    }
}

extension CompactDecimalFormatter {
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(locale: String, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, inLocaleIdentifier: locale)
    }

}

extension CompactDecimalFormatter { public var isComplete: Bool { base.isComplete && base.missing.isEmpty } }
