// The lower layer's number formatter: ICU4C's NumberFormatter with all its settings (NumberOptions), from a skeleton,
// a DecimalFormat pattern or a style of the locale (i18n/number_formatimpl.cpp, number_rounding.cpp, number_scientific.cpp,
// number_longnames.cpp), so that the text is ICU4C's. It writes with the writer of the core (NumberWriter), as the small
// formatters do (decision 117): here are only the steps that the settings add: the scale, the rounding of the settings,
// the notations, the names of a currency, the patterns of a unit, the padding.

import CData
import Core
import Plurals
import Numbers
import CompactNumbers
import NumberingSystems

/// A number formatter with every setting of ICU4C's NumberFormatter (`NumberOptions`), from settings, a number skeleton
/// ("percent .00") or a DecimalFormat pattern.
public struct NumberOptionsFormatter: Sendable, NumberPiecesWriter {
    // Overnight T3, decision 194: the state is one final class of lets (the rule on types in CLAUDE.md), so that a copy
    // of the formatter is one reference: a large struct was copied wherever it was read from a class outside its methods.
    // The setters below make a new state; they are for the set-up of a formatter (the product Units), not for each number.
    @usableFromInline package var state: NumberOptionsState

    /// The settings of the formatter.
    public var options: NumberOptions { state.options }
    /// The writer of the digits and the text around them.
    package var writer: NumberWriter { state.writer }
    /// The writer's pattern has the long name of the currency ("¤¤¤"), which depends on the plural form of the number:
    /// looked for once (S2, 2026-11-24: on every call).
    var patternHasCurrencyName: Bool { state.patternHasCurrencyName }
    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { writer.requestedLocale }
    /// True when the data has all that the full data has for the locale.
    package var isComplete: Bool { writer.isComplete }
    /// The numbering system of the digits, for example "latn".
    public var numberingSystem: String { writer.numberingSystem }

    /// A formatter of a style (ICU4C's NumberFormat) whose numbering system is written by rules ("hant", "armn"):
    /// the rules, which write the whole number, as ICU4C's rule-based number format. A skeleton or a pattern has the
    /// digits of ASCII for such a system, as ICU4C's NumberFormatter and DecimalFormat.
    var rules: (text: String, symbols: String)? { state.rules }
    /// The same for a system that the library writes by hand (roman, hebr, ...): its digits, for whole numbers.
    var byHand: Digits? { state.byHand }
    /// For compact notation: the patterns (the module CompactNumbers), and the plural rules that choose among them.
    var compact: (any CompactFacts)? { state.compact }
    package var pluralRules: CompiledPluralRules? { state.pluralRules }
    /// For an amount of money: the symbols, the names and the digits of the currency (the module Currencies).
    var currency: (any CurrencyFacts)? { state.currency }
    /// What the formatter cannot do, because its data does not have it: "compact notation" for a formatter
    /// that is not from `CompactNumberFormat`. Such a formatter writes the number in simple notation.
    public package(set) var missing: [String] {
        get { state.missing }
        set { state = state.with(missing: newValue) }
    }
    /// For a unit of measure: the pattern for each plural form ("{0} meters"), from the product Units.
    package var unitPatterns: [String?]? {
        get { state.unitPatterns }
        set { state = state.with(unitPatterns: newValue) }
    }
    /// For a unit that is converted before it is written (a mixed unit, the unit of a region for a usage), from the
    /// product Units: it takes the number, and gives the number to write, the pattern of the unit or units
    /// around it ("5 ft, {0} in"), and a precision when the unit has one of its own.
    package var unitConversion: NumberOptionsState.Conversion? {
        get { state.unitConversion }
        set { state = state.with(unitConversion: newValue) }
    }
    // Decision 109.
    /// For the formatters of a DecimalNumber: the number is written as it is, with the digits and the
    /// zeros that it shows, and no rounding.
    package var writesAsIs: Bool {
        get { state.writesAsIs }
        set { state = state.with(writesAsIs: newValue) }
    }
    /// The plural ranges of the locale (3 digits for each pair of plural forms: start, end, result; DataBuild/kind_plurals.py).
    package var pluralRanges: String { state.pluralRanges }

    /// `compact`: makes the compact patterns for a numbering system, the long style or not, and for an amount of money
    /// or not (the module CompactNumbers). `currency`: makes the facts of a currency by its code (the module Currencies).
    package init(numbers: NumbersTable, locale: String, options given: NumberOptions,
                 compact makeCompact: ((_ system: String, _ long: Bool, _ forCurrency: Bool) -> (any CompactFacts)?)? = nil,
                 plurals: TableReader? = nil, currency makeCurrency: ((String) -> (any CurrencyFacts)?)? = nil) {
        var options = given
        var currency: (any CurrencyFacts)?
        if case .currency(let code) = options.unit, let makeCurrency { currency = makeCurrency(code) }
        let place = LocaleStart(table: numbers.table, kind: "numbers", identifier: locale)
        let (system, found) = NumberWriter.system(numbers, place: place, locale: locale, requested: options.numberingSystem)
        // A pattern or a style of the locale: its properties become settings (NumberStyle.swift).
        if let resolver = options.resolver {
            var hasCurrency = false
            if case .currency = options.unit { hasCurrency = true }
            let context = NumberOptionsContext(
                localePattern: { item in (item >= 3 ? currency?.ownPattern : nil) ?? numbers.pattern(item, system: system, from: place.start) },
                currencyDigits: { cash in currency.map { $0.digits[cash ? 2 : 0] } ?? 2 }, hasCurrency: hasCurrency)
            resolver(&options, context)
        }
        let rules = options.patternStyle != nil ? found.rules : nil
        // `system` is the one that is written (latn for a system with no digits); `found.system` the one asked for.
        let byHand = options.patternStyle != nil && found.digits == nil && found.rules == nil && found.isSupported && found.system != "latn" ? found : nil
        // The pattern of the locale for the kind of number: a currency with its name has the pattern of a plain number
        // (but a pattern of the currency itself also then, as in ICU4C).
        var request = NumberWriterRequest()
        request.numberingSystem = options.numberingSystem
        switch options.unit {
        case .none, .measure: request.patternItem = 0
        // A percentage with its name, or in compact notation, is a unit of measure (as in ICU4C).
        case .percent, .permille: request.patternItem = options.isUnitOfMeasure ? 0 : 1
        case .currency: request.patternItem = currency == nil || options.currencyWidth == .fullName ? 0 : options.sign.isAccounting ? 4 : 3
        }
        request.currency = currency
        request.currencyWidth = options.currencyWidth
        request.patternOverride = options.affixPattern
        request.grouping = options.grouping
        var isCompact = false
        if case .compact = options.notation { isCompact = true }
        request.isCompact = isCompact
        request.groupingAsDecimalFormat = options.groupingAsDecimalFormat
        request.patternGrouping = options.patternGrouping
        let writer = NumberWriter(numbers: numbers, locale: locale, request, place: place)
        let pattern = writer.pattern
        let patternHasCurrencyName = [pattern.positive.prefix, pattern.positive.suffix, pattern.negative?.prefix ?? "", pattern.negative?.suffix ?? ""]
            .contains(where: { $0.contains("\u{A4}\u{A4}\u{A4}") })
        // Compact notation.
        var compact: (any CompactFacts)?, pluralRules: CompiledPluralRules?, pluralRanges = ""
        if case .compact(let long) = options.notation, let makeCompact {
            // An amount of money has compact patterns of its own ("$0K"), but not with the name of the currency.
            compact = makeCompact(writer.numberingSystem, long, currency != nil && options.currencyWidth != .fullName)
        }
        if let plurals, compact != nil || currency != nil || options.isUnitOfMeasure || options.selectsPluralForms {
            (pluralRules, pluralRanges) = pluralRulesAndRanges(plurals, locale: locale)
        }
        var missing: [String] = []
        if isCompact && compact == nil { missing.append("compact notation") }
        // A unit of measure: the product Units gives the patterns, and takes this away.
        if options.isUnitOfMeasure { missing.append("units") }
        if case .currency = options.unit, currency == nil { missing.append("currencies") }
        state = NumberOptionsState(options: options, writer: writer, patternHasCurrencyName: patternHasCurrencyName, rules: rules,
                                   byHand: byHand, compact: compact, pluralRules: pluralRules, currency: currency, missing: missing,
                                   unitPatterns: nil, unitConversion: nil, writesAsIs: false, pluralRanges: pluralRanges)
    }

    /// The text of a number. Empty where ICU4C gives an error: when it would have more than 999,999 digits before or
    /// after the decimal separator (a scale of 1e200000000), or when the rounding mode `unnecessary` would round it.
    public func format(_ value: Double) -> String { format(DecimalQuantity(value)) }
    /// The text of a whole number. Empty where ICU4C gives an error, as for a Double.
    public func format(_ value: Int) -> String { format(DecimalQuantity(value)) }

    /// A number in decimal notation, with every digit of it: "1234567890.0123456789". nil when the text is not a number,
    /// when the number would have more than 999,999 digits before or after the decimal separator ("1e220000000"), or
    /// when the rounding mode `unnecessary` would round it: where ICU4C gives an error.
    public func format(decimal text: String) -> String? { DecimalQuantity(decimal: text).flatMap { formatChecked($0) } }

    /// The scale of the settings (a percentage's ×100, a skeleton's `scale/` and `%x100`), as the formatter applies it
    /// before rounding (also for the plural selection of a message, which ICU4C makes on the number as it is formatted).
    package func scale(_ value: inout DecimalQuantity) {
        if value.isNaN || value.isInfinite { return }
        value.adjustMagnitude(options.scalePowerOfTen)
        if let factor = options.scaleFactor.flatMap(DecimalQuantity.init(decimal:)) { value.multiply(by: factor) }
    }

    // ------------------------------------------------------------ rounding

    /// RoundingImpl::apply of ICU4C, with the precision of the settings, of a conversion, of compact notation or of the
    /// currency.
    package func round(_ value: inout DecimalQuantity) { round(&value, convertedPrecision: nil) }

    /// `round` with the precision of a conversion given (no copy of the formatter to set it: S2, 2026-11-28, the copies
    /// were 14% of a number with a usage).
    /// `asIs`: in place of the formatter's `writesAsIs`, for one number (no copy of the formatter: the code review of
    /// 2026-12-02, a copy makes a new state since overnight T3).
    func round(_ value: inout DecimalQuantity, convertedPrecision: NumberPrecision?, asIs: Bool? = nil) {
        if asIs ?? writesAsIs { return }
        var precision = convertedPrecision ?? options.precision ?? .fraction(min: 0, max: 6)
        if options.precision == nil && convertedPrecision == nil {
            if compact != nil {
                precision = compactPrecision
            } else if currency != nil {
                precision = .currency(cash: false)
            }
        }
        if case .currency(let cash) = precision { precision = currency?.precision(cash: cash) ?? .fraction(min: 2, max: 2) }
        applyPrecision(precision, to: &value, mode: options.roundingMode, hideTrailingZerosIfWhole: options.hideTrailingZerosIfWhole)
    }

    // ------------------------------------------------------------ the text

    /// A number as the formatter rounds it, for a conversion that needs it before the number is written.
    package func rounded(_ value: Double, precision: NumberPrecision?) -> Double {
        var quantity = DecimalQuantity(value)
        round(&quantity, convertedPrecision: precision)
        return quantity.doubleValue
    }

    /// The plural form of a number as the formatter rounds it; "other" for a number that is not finite.
    package func pluralCategory(ofRounded value: Double, precision: NumberPrecision?) -> PluralCategory {
        if value.isNaN || value.isInfinite { return .other }
        var quantity = DecimalQuantity(value)
        round(&quantity, convertedPrecision: precision)
        return pluralRules?.category(quantity.pluralOperands()) ?? .other
    }

    /// The plural form of a DecimalNumber as it is shown (its zeros count); "other" without plural rules.
    package func pluralCategory(of number: DecimalNumber) -> PluralCategory {
        // Not a number and the infinities are "other", as ICU4C's PluralRules::select gives them.
        if number.quantity.isNaN || number.quantity.isInfinite { return .other }
        return pluralRules?.category(number.quantity.pluralOperands()) ?? .other
    }

    /// The plural form of a whole number.
    package func pluralCategory(of value: Int) -> PluralCategory {
        pluralRules?.category(DecimalQuantity(value).pluralOperands()) ?? .other
    }

    package func format(_ input: DecimalQuantity) -> String { formatChecked(input) ?? "" }

    /// A DecimalNumber as it is (see `writesAsIs`); a formatter whose own settings round (compact notation) rounds it.
    /// `approximately`: with the approximately sign of the locale ("~5%").
    package func format(_ number: DecimalNumber, asIs: Bool = true, approximately: Bool = false) -> String {
        // A notation that moves the digits (scientific, compact) has its own digits: the zeros that the number shows
        // before and after its digits do not count.
        let quantity = asIs ? number.quantity : number.quantity.unpadded
        if writesAsIs == asIs { return formatted(quantity, approximately: approximately) }
        // The setting for this number as a parameter (the code review of 2026-12-02: a copy with it set makes a new state
        // since overnight T3); a conversion of units still gets a copy, as it reads the setting through the formatter.
        if unitConversion == nil { return formatted(quantity, approximately: approximately, asIs: asIs) }
        var copy = self
        copy.writesAsIs = asIs
        return copy.formatted(quantity, approximately: approximately)
    }

    private func formatted(_ quantity: DecimalQuantity, approximately: Bool, asIs: Bool? = nil) -> String {
        if approximately {
            let made = pieces(quantity, approximately: true, asIs: asIs)
            return made.tooManyDigits ? "" : assemble(made)
        }
        return formatChecked(quantity, asIs: asIs) ?? ""
    }

    /// The text, or nil for a number with too many digits (see `NumberPieces.maxDigits`).
    func formatChecked(_ input: DecimalQuantity, asIs: Bool? = nil) -> String? {
        if let rules, let text = Digits.byRules(input.doubleValue, rules: rules.text, symbols: rules.symbols) { return text }
        if let byHand, let whole = Int(exactly: input.doubleValue), whole >= 0 { return byHand.text(whole) }
        if let unitConversion {
            // The converted number, as the formatter without its conversion and unit patterns would write it with the
            // conversion's pattern and precision (S2, 2026-11-28: a copy of the formatter with those changed was made
            // for each number).
            let converted = unitConversion(input.doubleValue, self)
            return formatChecked(DecimalQuantity(converted.value), pattern: converted.pattern, precision: converted.precision, unitPatterns: nil)
        }
        let made = pieces(input, approximately: false, asIs: asIs)
        return made.tooManyDigits ? nil : assemble(made)
    }

    /// `formatChecked` of a converted number, with its pattern, its precision and the unit patterns given.
    private func formatChecked(_ input: DecimalQuantity, pattern: String?, precision: NumberPrecision?, unitPatterns: [String?]?) -> String? {
        if let rules, let text = Digits.byRules(input.doubleValue, rules: rules.text, symbols: rules.symbols) { return text }
        if let byHand, let whole = Int(exactly: input.doubleValue), whole >= 0 { return byHand.text(whole) }
        let made = pieces(input, approximately: false, pattern: pattern, precision: precision, unitPatterns: unitPatterns)
        return made.tooManyDigits ? nil : assemble(made)
    }

    /// The pieces of one formatted number, as ICU4C's NumberFormatterImpl has them before it joins them: the digits, the
    /// exponent (the inner modifier), the prefix and the suffix of the pattern (the middle one), the pattern of a unit or
    /// a currency name (the outer one). `approximately`: with the approximately sign ("~5").
    package func pieces(_ input: DecimalQuantity, approximately: Bool = false) -> NumberPieces {
        pieces(input, approximately: approximately, asIs: nil)
    }

    /// `pieces` with the setting `writesAsIs` for this number (nil: the formatter's).
    func pieces(_ input: DecimalQuantity, approximately: Bool, asIs: Bool?) -> NumberPieces {
        if let unitConversion {
            let converted = unitConversion(input.doubleValue, self)
            return pieces(DecimalQuantity(converted.value), approximately: approximately, pattern: converted.pattern, precision: converted.precision,
                          unitPatterns: nil)
        }
        return pieces(input, approximately: approximately, pattern: nil, precision: nil, unitPatterns: unitPatterns, asIs: asIs)
    }

    /// `pieces` with the pattern and precision of a conversion and the unit patterns given, not read from the formatter
    /// (so that a converted number needs no copy of the formatter).
    private func pieces(_ input: DecimalQuantity, approximately: Bool, pattern convertedPattern: String?, precision convertedPrecision: NumberPrecision?,
                        unitPatterns: [String?]?, asIs: Bool? = nil) -> NumberPieces {
        func round(_ value: inout DecimalQuantity) { self.round(&value, convertedPrecision: convertedPrecision, asIs: asIs) }
        var value = input
        scale(&value)
        var exponentText = ""
        var pattern = writer.pattern
        // Whether the pattern and the symbols are still the writer's own: then the writer's affixes, made once, count (S2).
        var ownPattern = true, ownSymbols = true
        var omitsNumber = false
        // The name of a currency depends on the plural form of the number as it is rounded, before a compact notation moves it.
        var nameOperands: PluralOperands?
        if (currency != nil && options.currencyWidth == .fullName) || unitPatterns != nil, options.notation == .simple || compact != nil {
            var copy = value
            round(&copy)
            nameOperands = copy.pluralOperands()
        }
        // A pattern with the name of the currency in it ("#,##0.00 ¤¤¤"): the name in the plural form of the rounded number.
        var affixSymbols = writer.affixSymbols
        if let currency, patternHasCurrencyName {
            var copy = value
            round(&copy)
            let category = copy.isNaN || copy.isInfinite ? .other : pluralRules?.category(copy.pluralOperands()) ?? .other
            affixSymbols = affixSymbols.withCurrencyName(currency.name(category))
            ownSymbols = false
        }
        switch options.notation {
        case .simple:
            round(&value)
        case .compact:
            // The module CompactNumbers moves and rounds the number, and gives the pattern for it.
            guard let compact, !value.isNaN, !value.isInfinite else { round(&value); break }
            let found = compact.apply(&value, round: { round(&$0) }, rules: pluralRules)
            if let parsed = found.pattern { (pattern, omitsNumber, ownPattern) = (parsed, found.omitsNumber, false) }
        case .scientific(let engineering, let minExponentDigits, let exponentSign):
            var zeroFraction: Int?
            if case .significant(let minSignificant, _)? = options.precision {
                zeroFraction = max(0, minSignificant - (options.scientificInterval ?? 1))
            }
            exponentText = writer.scientific(&value, interval: options.scientificInterval ?? (engineering ? 3 : 1), requireMinInteger: options.requireMinInteger,
                                             zeroFraction: zeroFraction, minExponentDigits: minExponentDigits, exponentSign: exponentSign,
                                             round: { round(&$0) })
        }
        // The plural form is chosen before the width of the whole part cuts digits, as ICU4C (IntegerWidth applies when the
        // number is written): "1" with integer-width-trunc in scientific notation is "0E0 meter" (found 2026-11-25 by the
        // number monkey with another seed).
        let operands = pluralRules == nil || value.isNaN || value.isInfinite ? nil : nameOperands ?? value.pluralOperands()
        // The width of the whole part.
        value.minInteger = max(value.minInteger, options.minIntegerDigits)
        if let maximum = options.maxIntegerDigits { value.applyMaxInteger(maximum) }
        var pieces = writer.pieces(value, pattern: ownPattern ? nil : pattern, affixSymbols: ownSymbols ? nil : affixSymbols, sign: options.sign, approximately: approximately,
                                   perMille: options.unit == .permille, dropCurrencySigns: currency != nil && options.currencyWidth == .hidden,
                                   decimalSeparatorAlways: options.decimalSeparatorAlways)
        (pieces.exponent, pieces.exponentValue) = (exponentText, exponentText.isEmpty ? nil : value.exponent)
        if omitsNumber { (pieces.number, pieces.exponent) = ("", "") }
        // The name of the currency, with the pattern of the locale for a number and a name: "{0} {1}"; or the pattern of
        // a unit of measure ("{0} meters"); for each plural form, and the form of this number.
        let category = operands.map { pluralRules!.category($0) } ?? .other
        pieces.outerCategory = PluralCategory.allCases.firstIndex(of: category) ?? 5
        if let currency, options.currencyWidth == .fullName { pieces.outer = currency.namePatterns }
        if let convertedPattern { pieces.outer = Array(repeating: convertedPattern, count: 6) }
        // The units formatter gives a pattern for each form ("other" for the forms without one).
        if let unitPatterns { pieces.outer = unitPatterns }
        return pieces
    }

    /// One number from its pieces, with the padding of the settings.
    package func assemble(_ pieces: NumberPieces) -> String { writer.assemble(pieces, padding: options.padding) }

    /// One number from its pieces, without padding when `padded` is false (the ends of a range).
    package func assemble(_ pieces: NumberPieces, padded: Bool) -> String { writer.assemble(pieces, padding: padded ? options.padding : nil) }
}

extension NumberFormat {
    // The public functions call `resolve`, which is internal, so the object files of an app show which of
    // them the app uses (see the same note in DateFormat.swift).

    /// A formatter of numbers in a locale that the code names.
    @usableFromInline
    package func formatter(_ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in a locale that is known only at run time.
    @usableFromInline
    package func formatter(_ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(options, identifier)
    }

    package func resolve(_ options: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        let table = TableReader(table: self.numbers, locales: self.locales, kind: 3, name: "numbers")
        return NumberOptionsFormatter(numbers: NumbersTable(table: table), locale: locale, options: options)
    }
}

/// A formatter of the lower layer, shared by the copies of a small formatter that is made of one (UnitsFormatter): a copy
/// is one reference, not the copy of a large struct.
package final class NumberFormatterBox: Sendable {
    package let value: NumberOptionsFormatter
    package init(_ value: NumberOptionsFormatter) { self.value = value }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension NumberOptionsFormatter {
    /// A formatter of numbers in a locale that the code names.
    @_alwaysEmitIntoClient
    public init(_ options: NumberOptions = NumberOptions(), locale: LocaleIdentifier) {
        self = NumberFormat.tables.formatter(options, in: locale)
    }

    /// A formatter of numbers in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(_ options: NumberOptions = NumberOptions(), locale: String) {
        self = NumberFormat.tables.formatter(options, inLocaleIdentifier: locale)
    }
}

/// The state of a `NumberOptionsFormatter`, made once and then only read (overnight T3, decision 194).
@usableFromInline
package final class NumberOptionsState: Sendable {
    /// A conversion of a unit before it is written (see `NumberOptionsFormatter.unitConversion`).
    package typealias Conversion = @Sendable (Double, NumberOptionsFormatter) -> (value: Double, pattern: String?, precision: NumberPrecision?)

    let options: NumberOptions
    let writer: NumberWriter
    let patternHasCurrencyName: Bool
    let rules: (text: String, symbols: String)?
    let byHand: Digits?
    let compact: (any CompactFacts)?
    let pluralRules: CompiledPluralRules?
    let currency: (any CurrencyFacts)?
    let missing: [String]
    let unitPatterns: [String?]?
    let unitConversion: Conversion?
    let writesAsIs: Bool
    let pluralRanges: String

    init(options: NumberOptions, writer: NumberWriter, patternHasCurrencyName: Bool, rules: (text: String, symbols: String)?,
         byHand: Digits?, compact: (any CompactFacts)?, pluralRules: CompiledPluralRules?, currency: (any CurrencyFacts)?,
         missing: [String], unitPatterns: [String?]?, unitConversion: Conversion?, writesAsIs: Bool, pluralRanges: String) {
        self.options = options
        self.writer = writer
        self.patternHasCurrencyName = patternHasCurrencyName
        self.rules = rules
        self.byHand = byHand
        self.compact = compact
        self.pluralRules = pluralRules
        self.currency = currency
        self.missing = missing
        self.unitPatterns = unitPatterns
        self.unitConversion = unitConversion
        self.writesAsIs = writesAsIs
        self.pluralRanges = pluralRanges
    }

    /// A copy with one of the fields that the set-up of a formatter changes (the product Units, a formatter as it is).
    func with(missing: [String]? = nil, unitPatterns: [String?]?? = nil, unitConversion: Conversion?? = nil, writesAsIs: Bool? = nil) -> NumberOptionsState {
        NumberOptionsState(options: options, writer: writer, patternHasCurrencyName: patternHasCurrencyName, rules: rules, byHand: byHand,
                           compact: compact, pluralRules: pluralRules, currency: currency, missing: missing ?? self.missing,
                           unitPatterns: unitPatterns ?? self.unitPatterns, unitConversion: unitConversion ?? self.unitConversion,
                           writesAsIs: writesAsIs ?? self.writesAsIs, pluralRanges: pluralRanges)
    }
}
