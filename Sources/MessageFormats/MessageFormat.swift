// MessageFormat, ported from ICU4C 80's i18n/msgfmt.cpp (decision 139), with the sub-message choice of plurfmt.cpp,
// selfmt.cpp and choicfmt.cpp: a pattern with arguments ("{0} has {n, plural, one {# file} other {# files}}") formatted
// with the formatters of icu4s: numbers (NumberSkeletons: the decimal, percent, integer and currency formats,
// skeletons, patterns), plural rules (Plurals), dates (DatePatterns: date and time styles, skeletons, patterns). Not
// built: spellout, ordinal, duration (rule-based numbers, which the run leaves to the user), JDK apostrophe mode,
// custom formats (setFormat). Frozen for existing translations (decision 148); reviewed with the user on 2026-11-23: a
// time zone for dates, and a LocaleIdentifier form of the initializer (decision 157).

import Core
import Numbers
import NumberSkeletons
import Plurals
import DatePatterns
import Currencies
import CompactNumbers

extension MessageFormatData: @unchecked @retroactive Sendable {}

/// A value of an argument (ICU4C's Formattable): a string, a number, or a moment (seconds since 1970).
public enum MessageArgument: Sendable, Hashable {
    /// A text.
    case string(String)
    /// A number.
    case double(Double)
    /// A whole number.
    case int(Int)
    /// A moment, in seconds since 1970 (UTC).
    case date(secondsSince1970: Double)

    var isNumeric: Bool {
        switch self {
        case .double, .int: return true
        default: return false
        }
    }

    var doubleValue: Double? {
        switch self {
        case .double(let d): return d
        case .int(let i): return Double(i)
        default: return nil
        }
    }
}

/// A formatter of messages (ICU4C's MessageFormat with its default apostrophe mode).
public struct MessageFormat: Sendable {
    /// What a simple argument is formatted with.
    enum ArgumentFormatter {
        /// isDecimalFormat: ICU4C makes a DecimalFormat (the styles, a pattern), whose rounded number selects the plural
        /// form; not for a skeleton (LocalizedNumberFormatterAsFormat), where the plain number does.
        case number(NumberOptionsFormatter, isDecimalFormat: Bool)
        case date(DatePatternFormatter)
    }

    final class State: @unchecked Sendable {
        let pattern: MessagePattern
        let locale: String
        /// The formatter of each part that starts an argument with one, by the part's index (read in place: S2, 2026-11-24,
        /// the copies of a formatter for each call were a fifth of a message's time).
        let formatters: [ArgumentFormatter?]
        let defaultNumber: NumberOptionsFormatter
        let defaultDate: DatePatternFormatter?
        let cardinal: PluralRuleSet
        let ordinal: PluralRuleSet
        let offsetFromUTC: Int
        /// When given, dates are in this zone (its offset at each moment), not at `offsetFromUTC`.
        let timeZone: TimeZoneRules?
        /// The name of the argument of each part that names one ("" for the other parts), made once (S2, 2026-11-24:
        /// the name was made from the pattern's UTF-16 for every argument of every call).
        let argumentNames: [String]
        /// The pattern as a String, and the index in it of each UTF-16 offset of the pattern (and of its end): the runs of
        /// text between the parts are appended as substrings of it (S2, 2026-11-24: the message was written as UTF-16
        /// and made a String at the end). A part's limits are never inside a surrogate pair.
        let text: String
        let textIndexes: [String.Index]

        init(pattern: MessagePattern, locale: String, formatters: [Int: ArgumentFormatter], defaultNumber: NumberOptionsFormatter,
             defaultDate: DatePatternFormatter?, cardinal: PluralRuleSet, ordinal: PluralRuleSet, offsetFromUTC: Int, timeZone: TimeZoneRules?) {
            (self.pattern, self.locale, self.defaultNumber, self.defaultDate) = (pattern, locale, defaultNumber, defaultDate)
            var byIndex = [ArgumentFormatter?](repeating: nil, count: pattern.parts.count)
            for (index, formatter) in formatters { byIndex[index] = formatter }
            self.formatters = byIndex
            (self.cardinal, self.ordinal, self.offsetFromUTC, self.timeZone) = (cardinal, ordinal, offsetFromUTC, timeZone)
            text = String(decoding: pattern.msg, as: UTF16.self)
            var indexes: [String.Index] = []
            indexes.reserveCapacity(pattern.msg.count + 1)
            for index in text.utf16.indices { indexes.append(index) }
            indexes.append(text.endIndex)
            textIndexes = indexes
            argumentNames = pattern.parts.indices.map { i in
                i > 0 && pattern.parts[i - 1].type == .argStart ? pattern.substring(pattern.parts[i]) : ""
            }
        }
    }

    let state: State

    /// Formats with numbered arguments ("{0}", "{1}").
    public func format(_ arguments: [MessageArgument]) throws -> String {
        var out = ""
        out.reserveCapacity(state.text.utf8.count + 32)
        try format(0, nil, { name, number in number.flatMap { $0 >= 0 && $0 < arguments.count ? arguments[$0] : nil } }, &out)
        return out
    }

    /// Formats with named arguments ("{name}").
    public func format(named arguments: [String: MessageArgument]) throws -> String {
        var out = ""
        out.reserveCapacity(state.text.utf8.count + 32)
        try format(0, nil, { name, _ in arguments[name] }, &out)
        return out
    }

    /// ICU4C's PluralSelectorContext.
    final class PluralContext {
        let startIndex: Int
        let argName: String
        let number: MessageArgument
        let offset: Double
        var numberArgIndex = -1
        /// The formatter of the number: the index of its part in `State.formatters`; -1: the locale's decimal format;
        /// nil: not chosen yet.
        var formatterIndex: Int?
        var numberString = ""
        var forReplaceNumber = false

        init(_ start: Int, _ name: String, _ argument: MessageArgument, _ offset: Double) {
            (startIndex, argName, self.offset) = (start, name, offset)
            number = offset == 0 ? argument : .double((argument.doubleValue ?? 0) - offset)
        }
    }

    /// A moment in the time zone, else at the offset from UTC (ICU4C: in the default time zone).
    func formatDate(_ formatter: DatePatternFormatter, _ seconds: Double) -> String {
        if let zone = state.timeZone { return formatter.format(secondsSince1970: seconds, in: zone) }
        return formatter.format(secondsSince1970: seconds, offsetFromUTC: state.offsetFromUTC)
    }

    func formatNumber(_ f: NumberOptionsFormatter, _ argument: MessageArgument) throws -> String {
        switch argument {
        case .double(let d): return f.format(d)
        case .int(let i): return f.format(i)
        default: throw MessageFormatError.illegalArgument
        }
    }

    func formatDate(_ f: DatePatternFormatter, _ argument: MessageArgument) throws -> String {
        switch argument {
        case .date(let s): return formatDate(f, s)
        case .double(let ms): return formatDate(f, ms / 1000)
        case .int(let ms): return formatDate(f, Double(ms) / 1000)
        default: throw MessageFormatError.illegalArgument
        }
    }

    /// An argument with the formatter of the part at `index` (-1: the locale's decimal format), read in place.
    func formatArgument(at index: Int, _ argument: MessageArgument) throws -> String {
        if index < 0 { return try formatNumber(state.defaultNumber, argument) }
        switch state.formatters[index] {
        case .number(let f, _)?: return try formatNumber(f, argument)
        case .date(let f)?: return try formatDate(f, argument)
        case nil: throw MessageFormatError.illegalArgument
        }
    }

    func format(_ msgStart: Int, _ plural: PluralContext?, _ argument: (String, Int?) -> MessageArgument?, _ out: inout String) throws {
        let pattern = state.pattern
        let msg = pattern.msg
        var prevIndex = pattern.parts[msgStart].limit
        var i = msgStart + 1
        while true {
            let part = pattern.parts[i]
            if prevIndex < part.index { out += state.text[state.textIndexes[prevIndex]..<state.textIndexes[part.index]] }
            if part.type == .msgLimit { return }
            prevIndex = part.limit
            if part.type == .replaceNumber {
                let context = plural!
                if context.forReplaceNumber {
                    out += context.numberString.isEmpty ? try formatArgument(at: context.formatterIndex!, context.number) : context.numberString
                } else {
                    out += try formatNumber(state.defaultNumber, context.number)
                }
                i += 1
                continue
            }
            if part.type != .argStart {
                i += 1
                continue
            }
            let argLimit = pattern.parts[i].limitPartIndex
            let argType = part.argType
            i += 1
            let namePart = pattern.parts[i]
            let argName = state.argumentNames[i]
            let value = argument(argName, namePart.type == .argNumber ? namePart.value : nil)
            i += 1
            if value == nil {
                out += "{\(argName)}"
            } else if let context = plural, context.numberArgIndex == i - 2 {
                if context.offset == 0 {
                    out += context.numberString.isEmpty ? try formatArgument(at: context.formatterIndex!, context.number) : context.numberString
                } else {
                    out += try formatArgument(at: context.formatterIndex!, value!)
                }
            } else if state.formatters[i - 2] != nil {
                out += try formatArgument(at: i - 2, value!)
            } else if argType == .none {
                switch value! {
                case .double, .int: out += try formatNumber(state.defaultNumber, value!)
                case .date(let s):
                    guard let df = state.defaultDate else { throw MessageFormatError.notBuilt("the locale's calendar for a date") }
                    out += formatDate(df, s)
                case .string(let s): out += s
                }
            } else if argType == .choice {
                guard let number = value!.doubleValue else { throw MessageFormatError.illegalArgument }
                try format(findChoiceSubMessage(i, number), nil, argument, &out)
            } else if argType.hasPluralStyle {
                guard let number = value!.doubleValue else { throw MessageFormatError.illegalArgument }
                let offset = pattern.pluralOffset(i)
                let context = PluralContext(i, argName, value!, offset)
                let start = try findPluralSubMessage(i, context, number, ordinal: argType == .selectordinal)
                try format(start, context, argument, &out)
            } else if argType == .select {
                guard case .string(let keyword) = value! else { throw MessageFormatError.illegalArgument }
                try format(findSelectSubMessage(i, keyword), nil, argument, &out)
            } else {
                throw MessageFormatError.illegalArgument
            }
            prevIndex = pattern.parts[argLimit].limit
            i = argLimit + 1
        }
    }

    // ------------------------------------------------------------------------------------------------ sub-messages

    func findChoiceSubMessage(_ start: Int, _ number: Double) -> Int {
        let pattern = state.pattern
        var partIndex = start + 2
        var msgStart = partIndex
        while true {
            msgStart = partIndex
            partIndex = pattern.parts[partIndex].limitPartIndex + 1
            if partIndex >= pattern.parts.count { break }
            let part = pattern.parts[partIndex]
            partIndex += 1
            if part.type == .argLimit { break }
            let boundary = pattern.numericValue(part)
            let selectorIndex = pattern.parts[partIndex].index
            partIndex += 1
            let boundaryChar = pattern.msg[selectorIndex]
            if boundaryChar == 0x3C ? !(number > boundary) : !(number >= boundary) { break }
        }
        return msgStart
    }

    func findSelectSubMessage(_ start: Int, _ keyword: String) -> Int {
        let pattern = state.pattern
        var partIndex = start, msgStart = 0
        repeat {
            let part = pattern.parts[partIndex]
            partIndex += 1
            if part.type == .argLimit { break }
            if pattern.matches(part, keyword) { return partIndex }
            if msgStart == 0 && pattern.matches(part, "other") { msgStart = partIndex }
            partIndex = pattern.parts[partIndex].limitPartIndex
            partIndex += 1
        } while partIndex < pattern.parts.count
        return msgStart
    }

    func findOtherSubMessage(_ start: Int) -> Int {
        let pattern = state.pattern
        var partIndex = start
        if pattern.parts[partIndex].hasNumericValue { partIndex += 1 }
        repeat {
            let part = pattern.parts[partIndex]
            partIndex += 1
            if part.type == .argLimit { break }
            if pattern.matches(part, "other") { return partIndex }
            if pattern.parts[partIndex].hasNumericValue { partIndex += 1 }
            partIndex = pattern.parts[partIndex].limitPartIndex
            partIndex += 1
        } while partIndex < pattern.parts.count
        return 0
    }

    func findFirstPluralNumberArg(_ msgStart: Int, _ argName: String) -> Int {
        let pattern = state.pattern
        var i = msgStart + 1
        while true {
            let part = pattern.parts[i]
            if part.type == .msgLimit { return 0 }
            if part.type == .replaceNumber { return -1 }
            if part.type == .argStart {
                if !argName.isEmpty && (part.argType == .none || part.argType == .simple) && pattern.matches(pattern.parts[i + 1], argName) { return i }
                i = part.limitPartIndex
            }
            i += 1
        }
    }

    /// PluralSelectorProvider::select: the keyword of the formatted number.
    func select(_ context: PluralContext, ordinal: Bool) throws -> String {
        let otherIndex = findOtherSubMessage(context.startIndex)
        context.numberArgIndex = findFirstPluralNumberArg(otherIndex, context.argName)
        if context.numberArgIndex > 0, state.formatters[context.numberArgIndex] != nil { context.formatterIndex = context.numberArgIndex }
        if context.formatterIndex == nil {
            context.formatterIndex = -1
            context.forReplaceNumber = true
        }
        let index = context.formatterIndex!
        context.numberString = try formatArgument(at: index, context.number)
        let rules = ordinal ? state.ordinal : state.cardinal
        if index < 0 { return rules.rules.category(roundedOperands(state.defaultNumber, context.number)).rawValue }
        if case .number(let f, true)? = state.formatters[index] { return rules.rules.category(roundedOperands(f, context.number)).rawValue }
        return rules.rules.category(PluralOperands(context.number.doubleValue ?? 0)).rawValue
    }

    /// The plural operands of a number as a decimal format scales and rounds it (ICU4C selects on the formatted number:
    /// 0.02 as a percentage is 2%, "two" in English ordinals).
    func roundedOperands(_ f: NumberOptionsFormatter, _ number: MessageArgument) -> PluralOperands {
        var quantity: DecimalQuantity
        switch number {
        case .int(let n): quantity = DecimalQuantity(n)
        default: quantity = DecimalQuantity(number.doubleValue ?? 0)
        }
        f.scale(&quantity)
        f.round(&quantity)
        return quantity.pluralOperands()
    }

    func findPluralSubMessage(_ start: Int, _ context: PluralContext, _ number: Double, ordinal: Bool) throws -> Int {
        let pattern = state.pattern
        var partIndex = start
        let offset: Double
        if pattern.parts[partIndex].hasNumericValue {
            offset = pattern.numericValue(pattern.parts[partIndex])
            partIndex += 1
        } else {
            offset = 0
        }
        _ = offset
        var keyword = "", haveKeywordMatch = false, msgStart = 0
        repeat {
            let part = pattern.parts[partIndex]
            partIndex += 1
            if part.type == .argLimit { break }
            if pattern.parts[partIndex].hasNumericValue {
                let value = pattern.parts[partIndex]
                partIndex += 1
                if number == pattern.numericValue(value) { return partIndex }
            } else if !haveKeywordMatch {
                if pattern.matches(part, "other") {
                    if msgStart == 0 {
                        msgStart = partIndex
                        if keyword == "other" { haveKeywordMatch = true }
                    }
                } else {
                    if keyword.isEmpty {
                        keyword = try select(context, ordinal: ordinal)
                        if msgStart != 0 && keyword == "other" { haveKeywordMatch = true }
                    }
                    if !haveKeywordMatch && pattern.matches(part, keyword) {
                        msgStart = partIndex
                        haveKeywordMatch = true
                    }
                }
            }
            partIndex = pattern.parts[partIndex].limitPartIndex
            partIndex += 1
        } while partIndex < pattern.parts.count
        return msgStart
    }
}

extension MessageFormatData {
    /// The formatter of a number skeleton, from the table that it needs: currency, compact notation. A unit of measure
    /// is not built here (its data is large; the module Units has it).
    func skeletonFormatter(_ options: NumberOptions, _ locale: String) throws -> NumberOptionsFormatter {
        if options.isUnitOfMeasure || options.usage != nil { throw MessageFormatError.notBuilt("a unit of measure in a number skeleton") }
        var isCompact = false
        if case .compact = options.notation { isCompact = true }
        let formatter: NumberOptionsFormatter
        if case .currency = options.unit {
            formatter = isCompact
                ? CompactCurrencyFormat(numbers: self.numbers, currencies: self.currencies, plurals: self.plurals, compact: self.compact, locales: self.locales)
                    .formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
                : CurrencyFormat(numbers: self.numbers, currencies: self.currencies, plurals: self.plurals, locales: self.locales).formatter(currencyCode: nil, options, inLocaleIdentifier: locale)
        } else if isCompact {
            formatter = CompactNumberFormat(numbers: self.numbers, compact: self.compact, plurals: self.plurals, locales: self.locales).formatter(options, inLocaleIdentifier: locale)
        } else {
            formatter = NumberFormat(numbers: self.numbers, locales: self.locales).formatter(options, inLocaleIdentifier: locale)
        }
        guard formatter.missing.isEmpty else { throw MessageFormatError.notBuilt(formatter.missing.joined(separator: ", ")) }
        return formatter
    }

    /// A formatter of a pattern in a locale. Dates are in the locale's calendar when it is one of `calendars`, else in
    /// `fallback` (the app names the calendars: each brings its code), in `timeZone` when given, else at `offsetFromUTC`
    /// seconds from UTC (ICU4C: the default time zone).
    @usableFromInline
    package func messageFormat(_ pattern: String, in locale: LocaleIdentifier, calendars: [CalendarIdentifier], fallback: CalendarIdentifier,
                              offsetFromUTC: Int, timeZone: TimeZoneRules?) throws -> MessageFormat {
        try messageFormat(pattern, inLocaleIdentifier: String(cString: locale.identifier), calendars: calendars, fallback: fallback,
                          offsetFromUTC: offsetFromUTC, timeZone: timeZone)
    }

    /// The same for a locale that is known only at run time.
    @usableFromInline
    package func messageFormat(_ pattern: String, inLocaleIdentifier locale: String, calendars: [CalendarIdentifier], fallback: CalendarIdentifier,
                              offsetFromUTC: Int, timeZone: TimeZoneRules? = nil) throws -> MessageFormat {
        let parsed = try MessagePattern(pattern)
        let numberFormat = NumberFormat(numbers: self.numbers, locales: self.locales)
        let dateFormat = DateFormat(names: self.names, patterns: self.patterns, numbers: self.numbers, regions: self.regions, locales: self.locales)
        let calendar = dateFormat.calendarIdentifier(ofLocaleIdentifier: locale)
        func dateFormatter(date: DateStyle?, time: DateStyle?) -> DatePatternFormatter {
            dateFormat.formatter(date: date, time: time, calendarIdentifier: calendar, among: calendars, inLocaleIdentifier: locale)
                ?? dateFormat.formatter(date: date, time: time, calendar: fallback, inLocaleIdentifier: locale)
        }
        let defaultNumber = numberFormat.formatter(style: .decimal, inLocaleIdentifier: locale)
        // createAppropriateFormat for each simple argument.
        var formatters: [Int: MessageFormat.ArgumentFormatter] = [:]
        for (index, part) in parsed.parts.enumerated() where part.type == .argStart && part.argType == .simple {
            let type = parsed.substring(parsed.parts[index + 2]).lowercased()
            let stylePart = parsed.parts[index + 3]
            let style = stylePart.type == .argStyle ? parsed.substring(stylePart) : ""
            let trimmed = String(String.UnicodeScalarView(style.unicodeScalars.drop { MessagePattern.isPatternWhiteSpace(UInt16(truncatingIfNeeded: $0.value)) }
                .reversed().drop { MessagePattern.isPatternWhiteSpace(UInt16(truncatingIfNeeded: $0.value)) }.reversed()))
            let keyword = trimmed.lowercased()
            switch type {
            case "number":
                switch keyword {
                case "": formatters[index] = .number(defaultNumber, isDecimalFormat: true)
                case "currency":
                    // NumberFormat::createCurrencyInstance: the currency of the locale (ucurr_forLocale), else XXX.
                    let currencyFormat = CurrencyFormat(numbers: self.numbers, currencies: self.currencies, plurals: self.plurals, locales: self.locales)
                    let code = currencyFormat.localCurrencyCode(inLocaleIdentifier: locale) ?? "XXX"
                    formatters[index] = .number(currencyFormat.formatter(style: .standard, currencyCode: code, inLocaleIdentifier: locale), isDecimalFormat: true)
                case "percent": formatters[index] = .number(numberFormat.formatter(style: .percent, inLocaleIdentifier: locale), isDecimalFormat: true)
                case "integer":
                    // createIntegerFormat: the DecimalFormat of the locale's decimal style, with at most 0 fraction digits.
                    var options = NumberOptions()
                    options.useStyle(NumberStyle.decimal.rawValue)
                    options.resolver = { options, context in
                        if let item = options.patternStyle, let pattern = context.localePattern(item).flatMap(NumberPattern.init) {
                            var properties = DecimalFormatProperties()
                            properties.apply(pattern, ignoreRounding: .ifCurrency)
                            properties.maximumFractionDigits = 0
                            if properties.minimumFractionDigits > 0 { properties.minimumFractionDigits = 0 }
                            options.formatState = properties
                            options.patternStyle = nil
                        }
                        NumberOptions.resolveFormat(&options, context)
                    }
                    formatters[index] = .number(numberFormat.formatter(options, inLocaleIdentifier: locale), isDecimalFormat: true)
                default:
                    if trimmed.hasPrefix("::") {
                        guard let options = NumberOptions(skeleton: String(trimmed.dropFirst(2))) else { throw MessageFormatError.illegalArgument }
                        formatters[index] = .number(try skeletonFormatter(options, locale), isDecimalFormat: false)
                    } else {
                        guard let f = numberFormat.formatter(pattern: style, inLocaleIdentifier: locale) else { throw MessageFormatError.patternSyntax(offset: stylePart.index) }
                        formatters[index] = .number(f, isDecimalFormat: true)
                    }
                }
            case "date", "time":
                if trimmed.hasPrefix("::") {
                    let skeleton = String(trimmed.dropFirst(2))
                    // ICU4C's createInstanceForSkeleton: its pattern generator takes the patterns of the calendar that
                    // the identifier names, else of the calendar that the locale's data names (calendar/default: "fa"
                    // Persian), else the Gregorian ones, also where the region's calendar formats the date: "az-IR"
                    // (Persian) has "y MMM d", not "G y MMM d". Found 2026-11-25 by the MessageFormat monkey in every
                    // identifier.
                    let table = TableReader(table: self.names, locales: self.locales, kind: 2, name: "dates/names")
                    let patternCalendar = LocaleKeywords(locale)["ca"] != nil ? calendar
                        : table.find(from: LocaleStart(table: table, kind: "dates/names", identifier: locale).start, key: 8).map { table.string($0.reference) } ?? "gregorian"
                    if patternCalendar != calendar,
                       let pattern = dateFormat.formatter(skeleton: skeleton, calendarIdentifier: patternCalendar, among: calendars, inLocaleIdentifier: locale)?.pattern,
                       let formatter = dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: calendars, inLocaleIdentifier: locale) {
                        formatters[index] = .date(formatter)
                        continue
                    }
                    formatters[index] = .date(dateFormat.formatter(skeleton: skeleton, calendarIdentifier: calendar, among: calendars, inLocaleIdentifier: locale)
                        ?? dateFormat.formatter(skeleton: skeleton, calendar: fallback, inLocaleIdentifier: locale))
                } else {
                    let styles: [String: DateStyle] = ["": .medium, "short": .short, "medium": .medium, "long": .long, "full": .full]
                    if let s = styles[keyword] {
                        formatters[index] = .date(type == "date" ? dateFormatter(date: s, time: nil) : dateFormatter(date: nil, time: s))
                    } else {
                        formatters[index] = .date(dateFormat.formatter(pattern: style, calendarIdentifier: calendar, among: calendars, inLocaleIdentifier: locale)
                            ?? dateFormat.formatter(pattern: style, calendar: fallback, inLocaleIdentifier: locale))
                    }
                }
            case "spellout", "ordinal", "duration":
                throw MessageFormatError.notBuilt(type)
            default:
                throw MessageFormatError.illegalArgument
            }
        }
        let plurals = PluralRules(table: self.plurals, locales: self.locales)
        let state = MessageFormat.State(pattern: parsed, locale: locale, formatters: formatters, defaultNumber: defaultNumber,
                                        defaultDate: dateFormatter(date: .short, time: .short),
                                        cardinal: plurals.rules(.cardinal, inLocaleIdentifier: locale), ordinal: plurals.rules(.ordinal, inLocaleIdentifier: locale),
                                        offsetFromUTC: offsetFromUTC, timeZone: timeZone)
        return MessageFormat(state: state)
    }
}

// One form of each initializer (decision 112).

extension MessageFormat {
    /// Dates in the Gregorian calendar, or in the locale's when it is one of `calendars`; in `timeZone` when given (its
    /// offset at each moment, with summer time), else at `offsetFromUTC` seconds from UTC. The zone comes from the
    /// app (TimeZones), so that only an app that formats in a zone ships zone data.
    @_alwaysEmitIntoClient
    public init(_ pattern: String, locale: LocaleIdentifier, calendars: [CalendarIdentifier] = [], offsetFromUTC: Int = 0,
                timeZone: TimeZoneRules? = nil) throws {
        self = try MessageFormatData.tables.messageFormat(pattern, in: locale, calendars: calendars, fallback: .gregorian,
                                                          offsetFromUTC: offsetFromUTC, timeZone: timeZone)
    }

    /// The same for a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(_ pattern: String, locale: String, calendars: [CalendarIdentifier] = [], offsetFromUTC: Int = 0,
                timeZone: TimeZoneRules? = nil) throws {
        self = try MessageFormatData.tables.messageFormat(pattern, inLocaleIdentifier: locale, calendars: calendars, fallback: .gregorian,
                                                          offsetFromUTC: offsetFromUTC, timeZone: timeZone)
    }
}
