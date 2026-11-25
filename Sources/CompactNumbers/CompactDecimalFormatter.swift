// The small formatter of compact notation (decision 109), with its one form of initializer (decision 112): see
// Numbers/DecimalFormatters.swift and Numbers/FormatterInitializers.swift. A module of its own (decision 117): an app that
// writes no compact numbers does not carry the compact patterns and their code.

import Core
import Plurals
import Numbers
import NumberingSystems

/// Writes a number in compact notation: "1.2K", or long "1.2 thousand". The number is rounded as ICU4X and ICU4C do it:
/// to a whole number of the unit, or to 2 significant digits. ICU4X's CompactDecimalFormatter.
public struct CompactDecimalFormatter: Sendable {
    package let writer: NumberWriter
    /// The compact patterns of the locale; nil when the data has none (then the number is written in simple notation).
    let compact: CompactData?
    let pluralRules: CompiledPluralRules?
    package let pluralRanges: String
    /// The prefix and the suffix of each compact pattern for each sign type, made once (S2, 2026-11-24: they were made
    /// from the pattern for every number), in the places of `compact.patterns`.
    let affixes: CompactAffixes?

    /// The text of a number in compact notation: 1234 is "1.2K", or with `long` "1.2 thousand".
    public func format(_ number: DecimalNumber) -> String {
        // The notation has its own digits: the zeros that the number shows before and after its digits do not count.
        writer.text(pieces(number.quantity.unpadded, approximately: false))
    }

    package func pieces(_ input: DecimalQuantity, approximately: Bool) -> NumberPieces {
        var value = input
        // The compact pattern, and its affixes made once; nil: the writer's own pattern.
        var pattern: NumberPattern?, made: [NumberWriter.Affix]?, omitsNumber = false
        // As the lower layer: the rounding of compact notation, or the default one when there are no patterns.
        let precision = compact == nil ? NumberPrecision.fraction(min: 0, max: 6) : compactPrecision
        let round: (inout DecimalQuantity) -> Void = { applyPrecision(precision, to: &$0, mode: .halfEven, hideTrailingZerosIfWhole: false) }
        if let compact, !value.isNaN, !value.isInfinite {
            if let (row, column) = compact.move(&value, round: round, rules: pluralRules), let parsed = compact.patterns[row][column] {
                // A pattern with no place for the number ("mille" for exactly 1000 in French): the text alone.
                (pattern, made, omitsNumber) = (parsed, affixes?.values[row][column], parsed.positive.integerTotal == 0)
            }
        } else {
            round(&value)
        }
        value.minInteger = max(value.minInteger, 1)
        var pieces = writer.pieces(value, pattern: pattern, approximately: approximately, affixes: made)
        if omitsNumber { pieces.number = "" }
        return pieces
    }

    package func assemble(_ pieces: NumberPieces) -> String { writer.assemble(pieces) }
}

extension CompactNumberFormat {
    /// A formatter of numbers in compact notation: short ("1.2K") or long ("1.2 thousand").
    @usableFromInline
    package func compactDecimalFormatter(long: Bool = false, in locale: LocaleIdentifier) -> CompactDecimalFormatter {
        compactDecimalFormatter(long, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation in a locale that is known only at run time (an identifier such as "de-AT").
    @usableFromInline
    package func compactDecimalFormatter(long: Bool = false, inLocaleIdentifier identifier: String) -> CompactDecimalFormatter {
        compactDecimalFormatter(long, identifier)
    }

    func compactDecimalFormatter(_ long: Bool, _ locale: String) -> CompactDecimalFormatter {
        var request = NumberWriterRequest()
        request.isCompact = true
        let writer = NumberWriter(numbers: NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")),
                                  locale: locale, request)
        let table = TableReader(table: self.compact, locales: self.locales, kind: 8, name: "numbers/compact")
        let compact = CompactData(table: table, start: LocaleStart(table: table, kind: "numbers/compact", identifier: locale).start,
                                  system: writer.numberingSystem, long: long, currency: false)
        let plurals = compact == nil ? nil : pluralRulesAndRanges(TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals"), locale: locale)
        return CompactDecimalFormatter(writer: writer, compact: compact, pluralRules: plurals?.rules, pluralRanges: plurals?.ranges ?? "",
                                       affixes: compact.map { CompactAffixes($0, writer) })
    }
}

extension CompactDecimalFormatter {
    /// A formatter of numbers in compact notation in a locale that the code names (`.de`); `long`: "1.2 thousand".
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, in: locale)
    }

    /// A formatter of numbers in compact notation in a locale that is known only at run time (an identifier such as "de-AT"); `long`: "1.2 thousand".
    @_alwaysEmitIntoClient
    public init(locale: String, long: Bool = false) {
        self = CompactNumberFormat.tables.compactDecimalFormatter(long: long, inLocaleIdentifier: locale)
    }

}

extension CompactDecimalFormatter {
    /// Whether the data has all that the full data has for the locale, the compact patterns too (without them the
    /// number is written in simple notation).
    package var isComplete: Bool { writer.isComplete && compact != nil }
}

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension CompactDecimalFormatter {
    /// The text of a whole number: 1234 is "1.2K" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 1234567.8 is "1.2M" in English.
    /// Use a ``DecimalNumber`` to choose the digits. Not a number and the infinities are written as ICU4C writes them
    /// ("NaN", "∞").
    @_alwaysEmitIntoClient
    public func format(_ value: Double) -> String {
        if let number = DecimalNumber(value) { return format(number) }
        return format(nonFinite: value)
    }

    /// The text of a Double that is not a number or infinite, as the formatter writes a number.
    @usableFromInline
    func format(nonFinite value: Double) -> String { format(DecimalNumber(quantity: DecimalQuantity(value))) }
}

/// The affixes of each compact pattern of a formatter for each sign type (`NumberWriter.affixes`), in the places of
/// `CompactData.patterns`; made with the formatter, then only read.
final class CompactAffixes: Sendable {
    let values: [[[NumberWriter.Affix]?]]

    init(_ compact: CompactData, _ writer: NumberWriter) {
        values = compact.patterns.map { forms in forms.map { $0.map { NumberWriter.affixes($0, writer.affixSymbols) } } }
    }
}
