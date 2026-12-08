// Spelled-out numbers (overnight T23, decision 220): "one thousand two hundred thirty-four", "vierundzwanzigste",
// "twenty-first", with CLDR's rules of ICU's rule-based number format (the kind numbers/spellout), on the engine of
// RuleNumbers (one engine: the no-duplication rule). A product of its own: a number app that does not spell out carries
// none of it, and it does not depend on Numbers (a DecimalNumber goes in through the product SpelledOutDecimalNumbers).

import CData
import Core
import NumberingSystems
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
        /// Masculine: "uno" in Spanish.
        case masculine
        /// Feminine: "una" in Spanish.
        case feminine
        /// Neuter: "ett" in Swedish.
        case neuter
        /// Common gender (Danish, Swedish: "en").
        case common
    }

    /// The grammatical case, where the locale's rules have one.
    public enum GrammaticalCase: String, Sendable, Hashable, CaseIterable {
        /// Nominative: the subject.
        case nominative
        /// Genitive: of something.
        case genitive
        /// Dative: to something.
        case dative
        /// Accusative: the object.
        case accusative
        /// Instrumental: with or by something.
        case instrumental
        /// Locative: in or at something.
        case locative
        /// Prepositional (Russian): after some prepositions.
        case prepositional
        /// Ablative: from something.
        case ablative
        /// Vocative: when someone is called.
        case vocative
        /// Ergative: the agent of a verb.
        case ergative
        /// Oblique: any case other than the nominative (Hindi).
        case oblique
    }

    /// How the text starts: as the rules have it, or with a capital letter.
    public enum Capitalization: Sendable, Hashable {
        /// As the rules write it.
        case none
        /// With its first letter in title case, for the start of a sentence.
        case beginningOfSentence
    }

    /// The rules could not be read: `rule` names the rule set and the rule, or says what is missing.
    public struct RuleError: Error, Sendable, CustomStringConvertible {
        /// The rule set and the rule that could not be read ("%spellout: 10: <<"), or what is wrong.
        public let rule: String
        public var description: String { "rules not read: " + rule }
    }

    /// What the formatter was made with, read only (a final class: no copy code for the formatter).
    package final class State: Sendable {
        package let rules: RuleNumbers
        package let set: Int
        package let capitalization: Capitalization
        /// The locale's identifier and the data, for the decimal format of a number beyond the rules
        /// (SpelledOutDecimalNumbers).
        package let locale: String
        package let data: SpelledOutNumberData
        init(rules: RuleNumbers, set: Int, capitalization: Capitalization, locale: String, data: SpelledOutNumberData) {
            (self.rules, self.set, self.capitalization, self.locale, self.data) = (rules, set, capitalization, locale, data)
        }
    }

    package let state: State

    package init(rules: RuleNumbers, set: Int, capitalization: Capitalization, locale: String, data: SpelledOutNumberData) {
        state = State(rules: rules, set: set, capitalization: capitalization, locale: locale, data: data)
    }

    /// How the text starts: as the rules have it, or with a capital letter.
    public var capitalization: Capitalization { state.capitalization }

    /// The text of a whole number.
    public func format(_ value: Int) -> String { capitalized(state.rules.text(Int64(value), set: state.set)) }

    /// The text of a number that may have a fraction, NaN or an infinity, as the rules write it ("one point five").
    /// As ICU4C, a Double takes the rules' path for Doubles even when it is whole (a rule's decimal pattern then shows
    /// its fraction: "1.234 million").
    public func format(_ value: Double) -> String { capitalized(state.rules.text(value, set: state.set)) }

    /// The text with its first letter in title case if the formatter's capitalization asks for it.
    package func capitalized(_ text: String) -> String {
        guard state.capitalization == .beginningOfSentence, let first = text.unicodeScalars.first else { return text }
        return first.properties.titlecaseMapping + String(text.unicodeScalars.dropFirst())
    }
}

extension SpelledOutNumberData: @unchecked @retroactive Sendable {}

/// The rule sets' names of a style, with a gender and a case (decision 220, point 1): the name, then without the case,
/// then without the gender; a cardinal falls back to the numbering set.
extension SpelledOutNumberFormatter.Style {
    /// The names of the rule sets that the formatter tries, in order; the data tool cuts by them (overnight T25).
    package func setNames(gender: SpelledOutNumberFormatter.Gender?, grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase?) -> [String] {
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
    /// The symbols of the locale's default numbering system and its plural rules, for the rules' patterns and plural
    /// texts.
    func context(locale: String) -> (RuleNumbers.Symbols, @Sendable (Bool, Int) -> String) {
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
        return (symbols, { isOrdinal, value in (isOrdinal ? ordinal : cardinal).category(PluralOperands(value)).rawValue })
    }

    /// The rules of a locale (its spell-out sets and, for `.digitsOrdinal`, its ordinal sets), with the locale's
    /// symbols and plural rules; nil if the locale has no such rules.
    package func rules(ordinalDigits: Bool, locale: String) -> RuleNumbers? {
        let table = TableReader(table: self.rules, locales: self.locales, kind: 59, name: "numbers/spellout")
        let place = LocaleStart(table: table, kind: "numbers/spellout", identifier: locale)
        guard let text = table.find(from: place.start, key: ordinalDigits ? 1 : 0).map({ table.string($0.reference) }) else { return nil }
        let (symbols, plural) = context(locale: locale)
        return RuleNumbers.spellout(text, symbols: symbols, pluralKeyword: plural)
    }

    /// A formatter of a style; nil if the locale has no rules of the style (decision 220, point 2).
    @usableFromInline
    package func formatter(_ style: SpelledOutNumberFormatter.Style, gender: SpelledOutNumberFormatter.Gender?,
                           grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase?, capitalization: SpelledOutNumberFormatter.Capitalization,
                           inLocaleIdentifier locale: String) -> SpelledOutNumberFormatter? {
        guard let rules = rules(ordinalDigits: style == .digitsOrdinal, locale: locale) else { return nil }
        for name in style.setNames(gender: gender, grammaticalCase: grammaticalCase) {
            if let set = rules.setIndex(named: name) {
                return SpelledOutNumberFormatter(rules: rules, set: set, capitalization: capitalization, locale: locale, data: self)
            }
        }
        return nil
    }

    /// A formatter of a style in a locale that the code names (`.de`).
    @usableFromInline
    package func formatter(_ style: SpelledOutNumberFormatter.Style, gender: SpelledOutNumberFormatter.Gender?,
                           grammaticalCase: SpelledOutNumberFormatter.GrammaticalCase?, capitalization: SpelledOutNumberFormatter.Capitalization,
                           in locale: LocaleIdentifier) -> SpelledOutNumberFormatter? {
        formatter(style, gender: gender, grammaticalCase: grammaticalCase, capitalization: capitalization,
                  inLocaleIdentifier: String(cString: locale.identifier))
    }

    /// A formatter of the caller's rules, with the symbols and plural rules of a locale.
    @usableFromInline
    package func formatter(rules text: String, set name: String?, capitalization: SpelledOutNumberFormatter.Capitalization,
                           inLocaleIdentifier locale: String) throws(SpelledOutNumberFormatter.RuleError) -> SpelledOutNumberFormatter {
        let (symbols, plural) = context(locale: locale)
        var why = "the rules"
        guard let rules = RuleNumbers.spellout(text, symbols: symbols, pluralKeyword: plural, failure: { why = $0 }) else {
            throw SpelledOutNumberFormatter.RuleError(rule: why)
        }
        let set: Int
        if let name {
            guard let index = rules.setIndex(named: name) else { throw SpelledOutNumberFormatter.RuleError(rule: "no rule set " + name) }
            set = index
        } else {
            set = rules.defaultSet
        }
        return SpelledOutNumberFormatter(rules: rules, set: set, capitalization: capitalization, locale: locale, data: self)
    }
}

extension SpelledOutNumberFormatter {
    /// A formatter of a style in a locale that the code names (`.de`): the data tool gives the app exactly that locale's
    /// rules. With a gender and a grammatical case where the locale has them (else the plain form of the style; a
    /// cardinal without rules of its own is the numbering form). Nil if the locale has no rules of the style.
    @_alwaysEmitIntoClient
    public init?(_ style: Style = .cardinal, gender: Gender? = nil, grammaticalCase: GrammaticalCase? = nil,
                 capitalization: Capitalization = .none, locale: LocaleIdentifier) {
        guard let made = SpelledOutNumberData.tables.formatter(style, gender: gender, grammaticalCase: grammaticalCase,
                                                                capitalization: capitalization, in: locale) else { return nil }
        self = made
    }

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

    /// A formatter of the caller's own rules, in ICU4C's syntax of RuleBasedNumberFormat ("%spellout: 0: zero; 1: one;
    /// ..."), with the number symbols and plural rules of a locale. `set` names the rule set to write with; nil: ICU4C's
    /// default (`%spellout-numbering`, `%digits-ordinal` or `%duration`, else the last public set). Throws when a rule
    /// cannot be read. A number takes at most 20,000 rules (rules that call each other without end write what they
    /// had by then).
    @_alwaysEmitIntoClient
    public init(rules: String, set: String? = nil, capitalization: Capitalization = .none, locale: String) throws(RuleError) {
        self = try SpelledOutNumberData.tables.formatter(rules: rules, set: set, capitalization: capitalization, inLocaleIdentifier: locale)
    }
}

// The spell-out's questions to the rules, here and not in RuleNumbers: a numbering-system app (which links RuleNumbers
// and not this product) does not carry them.
extension RuleNumbers {
    /// The index of a rule set by its name ("%spellout-cardinal"); nil if the rules have none.
    package func setIndex(named name: String) -> Int? { sets.firstIndex { $0.name == name } }

    /// The names of the rule sets, in their order.
    package var setNames: [String] { sets.map(\.name) }

    /// The rule set that ICU4C's RuleBasedNumberFormat formats with by default (initDefaultRuleSet): "%spellout-numbering",
    /// "%digits-ordinal" or "%duration", else the last public set.
    package var defaultSet: Int {
        if let named = sets.firstIndex(where: { ["%spellout-numbering", "%digits-ordinal", "%duration"].contains($0.name) }) { return named }
        return sets.lastIndex { !$0.name.hasPrefix("%%") } ?? sets.count - 1
    }
}
