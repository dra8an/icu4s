// Spelled-out numbers (overnight T23, decision 220): "one thousand two hundred thirty-four", "vierundzwanzigste",
// "twenty-first", with CLDR's rules of ICU's rule-based number format (the kind numbers/spellout), on the engine of
// RuleNumbers (one engine: the no-duplication rule). A product of its own: a number app that does not spell out carries
// none of it.

import CData
import Core
import NumberingSystems
import Numbers
import Plurals
import RuleNumbers

/// Writes a number in words, as ICU4C's RuleBasedNumberFormat with the locale's spell-out rules.
public struct SpelledOutNumberFormatter: Sendable {
    /// What the number is written as.
    public enum Style: Sendable, Hashable {
        /// A cardinal number: "one hundred twenty-three" (`%spellout-cardinal`).
        case cardinal
        /// An ordinal number: "one hundred twenty-third" (`%spellout-ordinal`).
        case ordinal
        /// A year: "nineteen ninety-nine" (`%spellout-numbering-year`).
        case year
        /// A number as it is counted, with no gender (`%spellout-numbering`).
        case numbering
        /// An ordinal number in digits: "123rd" (`%digits-ordinal`).
        case digitsOrdinal
    }

    /// The grammatical gender of the counted thing, where the locale's rules have one.
    public enum Gender: String, Sendable, Hashable, CaseIterable {
        case masculine, feminine, neuter, common
    }

    /// The grammatical case, where the locale's rules have one.
    public enum GrammaticalCase: String, Sendable, Hashable, CaseIterable {
        case nominative, genitive, dative, accusative, instrumental, locative, prepositional, ablative, vocative, ergative, oblique
    }

    package let rules: RuleNumbers
    package let set: Int
    /// The capitalization of the first letter (the setting of the other formatters).
    public let capitalization: Capitalization

    /// How the text starts: as the rules have it, or with a capital letter (the start of a sentence).
    public enum Capitalization: Sendable, Hashable {
        case none, beginningOfSentence
    }

    package init(rules: RuleNumbers, set: Int, capitalization: Capitalization) {
        (self.rules, self.set, self.capitalization) = (rules, set, capitalization)
    }

    /// The text of a whole number.
    public func format(_ value: Int) -> String { capitalized(rules.text(Int64(value), set: set)) }

    /// The text of a number with a fraction, NaN or an infinity, as the rules write it.
    public func format(_ value: Double) -> String {
        if value == value.rounded(.down), abs(value) < 9_223_372_036_854_775_807 { return format(Int(value)) }
        return capitalized(rules.text(value, set: set))
    }

    /// The text of a decimal number: by the rules of whole numbers when it is whole and fits in 64 bits, else as a
    /// Double (ICU4C: RuleBasedNumberFormat::format of a decimal quantity).
    public func format(_ value: DecimalNumber) -> String {
        if value.nonzeroMagnitudeEnd >= 0, let whole = Int(exactly: Double(value.description) ?? .nan), String(whole) == value.description.split(separator: ".")[0] {
            return format(whole)
        }
        return capitalized(rules.text(Double(value.description) ?? .nan, set: set))
    }

    func capitalized(_ text: String) -> String {
        guard capitalization == .beginningOfSentence, let first = text.unicodeScalars.first else { return text }
        let title = first.properties.titlecaseMapping
        return title + String(text.unicodeScalars.dropFirst())
    }
}

extension SpelledOutNumberData: @unchecked @retroactive Sendable {}

/// The rule sets' names of a style, with a gender and a case (decision 220, point 1): the name, then without the case,
/// then without the gender; a cardinal falls back to the numbering set.
extension SpelledOutNumberFormatter.Style {
    func setNames(gender: SpelledOutNumberFormatter.Gender?, grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase?) -> [String] {
        let base: String
        switch self {
        case .cardinal: base = "%spellout-cardinal"
        case .ordinal: base = "%spellout-ordinal"
        case .year: base = "%spellout-numbering-year"
        case .numbering: base = "%spellout-numbering"
        case .digitsOrdinal: base = "%digits-ordinal"
        }
        var names: [String] = []
        if let gender, let grammaticalCase { names.append(base + "-" + gender.rawValue + "-" + grammaticalCase.rawValue) }
        if let grammaticalCase, gender == nil { names.append(base + "-" + grammaticalCase.rawValue) }
        if let gender { names.append(base + "-" + gender.rawValue) }
        names.append(base)
        if self == .cardinal { names.append("%spellout-numbering") }
        return names
    }
}

extension SpelledOutNumberData {
    /// The rules of a locale (its spell-out sets and, for `.digitsOrdinal`, its ordinal sets), with the locale's
    /// symbols and plural rules; nil if the locale has no such rules.
    package func rules(ordinalDigits: Bool, locale: String) -> RuleNumbers? {
        let table = TableReader(table: self.rules, locales: self.locales, kind: 59, name: "numbers/spellout")
        let place = LocaleStart(table: table, kind: "numbers/spellout", identifier: locale)
        guard let text = table.find(from: place.start, key: ordinalDigits ? 1 : 0).map({ table.string($0.reference) }) else { return nil }
        let numbers = NumbersTable(table: TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers"))
        let start = LocaleStart(table: numbers.table, kind: "numbers", identifier: locale).start
        // The symbols and digits of the locale's default numbering system (ICU4C's DecimalFormatSymbols of the locale);
        // a system without digits of its own (written by rules) takes those of "latn".
        let digits = numbers.defaultDigits(from: start)
        let system = digits.digits == nil ? "latn" : digits.system
        let symbols = RuleNumbers.Symbols(decimal: numbers.symbol(0, system: system, from: start) ?? ".",
                                          group: numbers.symbol(1, system: system, from: start) ?? ",",
                                          minus: numbers.symbol(5, system: system, from: start) ?? "-",
                                          digits: (digits.digits ?? []).compactMap { $0.unicodeScalars.first })
        let plurals = TableReader(table: self.plurals, locales: self.locales, kind: 7, name: "plurals")
        let pluralStart = LocaleStart(table: plurals, kind: "plurals", identifier: locale).start
        let cardinal = CompiledPluralRules(plurals.find(from: pluralStart, key: 0).map { plurals.string($0.reference) } ?? "")
        let ordinal = CompiledPluralRules(plurals.find(from: pluralStart, key: 1).map { plurals.string($0.reference) } ?? "")
        return RuleNumbers(text, symbols: symbols) { isOrdinal, value in
            (isOrdinal ? ordinal : cardinal).category(PluralOperands(value)).rawValue
        }
    }

    /// A formatter of a style; nil if the locale has no rules of the style (decision 220, point 2).
    @usableFromInline
    package func formatter(_ style: SpelledOutNumberFormatter.Style, gender: SpelledOutNumberFormatter.Gender?,
                           grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase?, capitalization: SpelledOutNumberFormatter.Capitalization,
                           inLocaleIdentifier locale: String) -> SpelledOutNumberFormatter? {
        guard let rules = rules(ordinalDigits: style == .digitsOrdinal, locale: locale) else { return nil }
        for name in style.setNames(gender: gender, grammaticalCase: grammaticalCase) {
            if let set = rules.setIndex(named: name) { return SpelledOutNumberFormatter(rules: rules, set: set, capitalization: capitalization) }
        }
        return nil
    }
}

extension SpelledOutNumberFormatter {
    /// A formatter of a style in a locale known at run time ("de-AT"), with a gender and a grammatical case where the
    /// locale has them (else the plain form of the style; a cardinal without rules of its own is the numbering form).
    /// Nil if the locale has no rules of the style (no ordinal numbers in words, say).
    @_alwaysEmitIntoClient
    public init?(_ style: Style = .cardinal, gender: Gender? = nil, grammaticalCase: GrammaticalCase? = nil,
                 capitalization: Capitalization = .none, locale: String) {
        guard let made = SpelledOutNumberData.tables.formatter(style, gender: gender, grammaticalCase: grammaticalCase,
                                                                capitalization: capitalization, inLocaleIdentifier: locale) else { return nil }
        self = made
    }
}
