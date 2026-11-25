// Relative dates and times: "yesterday", "in 3 days", "last Monday", "2 hours ago". A port of ICU4C's
// RelativeDateTimeFormatter (icu4c/source/i18n/reldatefmt.cpp), with the texts of the kind dates/relative
// (DataBuild/kind_relative_dates.py), the number formatting and the plural rules of Numbers.

import CData
import Core
import Numbers
import NumberSkeletons
import NumberingSystems

/// The width of the texts (UDateRelativeDateTimeFormatterStyle): "in 3 days", "in 3 days" (short: "in 3 days" in English,
/// "in 3 Tagen" / "in 3 Tg." in German), "in 3d".
public enum RelativeDateStyle: Int, Sendable, CaseIterable {
    /// The full words: "in 3 days".
    case long = 0
    /// Short words: "in 3 days" in English, "in 3 Tg." in German.
    case short
    /// The shortest form: "in 3d".
    case narrow
}

/// UDateDirection: which one of a unit: the one before the last, the last, this one, the next, the one after the next;
/// or "plain", the unit alone ("Sunday", "day").
public enum RelativeDirection: Int, Sendable, CaseIterable {
    /// The one before the last: "the day before yesterday".
    case lastTwo = 0
    /// The last: "last week", "yesterday".
    case last
    /// This one: "this week", "today".
    case this
    /// The next: "next week", "tomorrow".
    case next
    /// The one after the next: "the day after tomorrow".
    case nextTwo
    /// The unit alone, with no direction: "Sunday", "day".
    case plain
}

/// UDateRelativeUnit: a unit counted with a number, for `format(_:_:_:)` ("in 3 days").
public enum RelativeUnit: Int, Sendable, CaseIterable {
    /// Seconds: "in 3 seconds".
    case seconds = 0
    /// Minutes.
    case minutes
    /// Hours.
    case hours
    /// Days: "in 3 days".
    case days
    /// Weeks.
    case weeks
    /// Months.
    case months
    /// Years.
    case years
}

/// UDateAbsoluteUnit: a unit with a direction and no number, for `format(_:_:)` ("next Tuesday", "this year", "now").
public enum AbsoluteUnit: Int, Sendable, CaseIterable {
    /// Sunday: "next Sunday".
    case sunday = 0
    /// Monday.
    case monday
    /// Tuesday.
    case tuesday
    /// Wednesday.
    case wednesday
    /// Thursday.
    case thursday
    /// Friday.
    case friday
    /// Saturday.
    case saturday
    /// The day: "yesterday", "today", "tomorrow".
    case day
    /// The week: "last week".
    case week
    /// The month.
    case month
    /// The year: "this year".
    case year
    /// Now: "now" (only with `.plain`).
    case now
    /// The quarter.
    case quarter
    /// The hour: "this hour".
    case hour
    /// The minute: "this minute".
    case minute
}

/// URelativeDateTimeUnit: the unit of `format(offset:_:)` and `formatNumeric(_:_:)`.
public enum RelativeDateTimeUnit: Int, Sendable, CaseIterable {
    /// Years.
    case year = 0
    /// Quarters.
    case quarter
    /// Months.
    case month
    /// Weeks.
    case week
    /// Days: "in 3 days", "tomorrow".
    case day
    /// Hours.
    case hour
    /// Minutes.
    case minute
    /// Seconds.
    case second
    /// Sundays: "in 3 Sundays", "next Sunday".
    case sunday
    /// Mondays.
    case monday
    /// Tuesdays.
    case tuesday
    /// Wednesdays.
    case wednesday
    /// Thursdays.
    case thursday
    /// Fridays.
    case friday
    /// Saturdays.
    case saturday
}

/// How the text starts (UDisplayContext): as it is, or with a capital letter at the start of a sentence.
public enum RelativeCapitalization: Sendable {
    /// The text as the locale has it.
    case none
    /// With a capital letter, for the start of a sentence ("Yesterday").
    case beginningOfSentence
}

extension RelativeDateFormat {
    /// A formatter of relative dates in a locale that is known only at run time. `numberOptions`: how the number is
    /// written (as ICU4C's NumberFormat that a caller gives); by default the decimal format of the locale.
    @usableFromInline
    package func formatter(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none,
                          numberOptions: NumberOptions? = nil, inLocaleIdentifier identifier: String) -> RelativeDateFormatter {
        RelativeDateFormatter(tables: self, style: style, capitalization: capitalization, numberOptions: numberOptions, locale: identifier)
    }

    /// A formatter of relative dates in a locale that the code names.
    @usableFromInline
    package func formatter(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none,
                          numberOptions: NumberOptions? = nil, in locale: LocaleIdentifier) -> RelativeDateFormatter {
        RelativeDateFormatter(tables: self, style: style, capitalization: capitalization, numberOptions: numberOptions,
                                 locale: String(cString: locale.identifier))
    }
}

/// Relative dates and times in one locale, width and capitalization, as ICU4C's RelativeDateTimeFormatter: a number of a
/// unit ("in 3 days", "2 hours ago"), or a unit with a direction ("yesterday", "next Tuesday", "now"). Made by
/// `RelativeDateFormat`'s `formatter`.
public struct RelativeDateFormatter: Sendable {
    let table: TableReader
    let start: Int?
    let style: RelativeDateStyle
    let capitalization: RelativeCapitalization
    let numbers: NumberOptionsFormatter
    /// The language of the locale, for the rules of title case.
    let language: String
    /// True when the texts are those that the full data gives for the locale.
    package let isComplete: Bool

    // The keys of the kind: field << 16 | width << 8 | item (DataBuild/kind_relative_dates.py).
    static let fields = ["era", "year", "quarter", "month", "week", "weekOfMonth", "day", "dayOfYear", "weekday", "weekdayOfMonth",
                         "sun", "mon", "tue", "wed", "thu", "fri", "sat", "dayperiod", "hour", "minute", "second", "zone"]
    static let name = 0, relativeZero = 4, future = 16, past = 24, weekdayName = 40, dateTime = 48

    init(tables: RelativeDateFormat, style: RelativeDateStyle, capitalization: RelativeCapitalization,
         numberOptions: NumberOptions?, locale: String) {
        table = TableReader(table: tables.relative, locales: tables.locales, kind: 17, name: "dates/relative")
        let place = LocaleStart(table: table, kind: "dates/relative", identifier: locale)
        start = place.start
        isComplete = place.isComplete
        (self.style, self.capitalization) = (style, capitalization)
        language = String(locale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "")
        // ICU4C's NumberFormat::createInstance(locale, UNUM_DECIMAL): a DecimalFormat, which groups as the pattern does.
        var options = numberOptions ?? NumberOptions()
        if numberOptions == nil { options.groupingAsDecimalFormat = true }
        options.selectsPluralForms = true
        numbers = NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: tables.numbers, locales: tables.locales, kind: 3, name: "numbers")),
                                     locale: locale, options: options, compact: nil,
                                     plurals: TableReader(table: tables.plurals, locales: tables.locales, kind: 7, name: "plurals"))
    }

    static func key(_ field: String, _ width: Int, _ item: Int) -> Int {
        (1 + fields.firstIndex(of: field)!) << 16 | width << 8 | item
    }

    /// A text in the style, or else in the wider styles (narrow, short, long: ICU4C's fallBackCache from root).
    func text(_ field: String, _ item: Int) -> String? {
        for width in stride(from: style.rawValue, through: 0, by: -1) {
            if let found = table.find(from: start, key: RelativeDateFormatter.key(field, width, item)) { return table.string(found.reference) }
        }
        return nil
    }

    /// The pattern with a number: the plural form in the style and the wider styles, or else the form "other" there
    /// (RelativeDateTimeCacheData::getRelativeDateTimeUnitFormatter).
    func pattern(_ field: String, future: Bool, _ category: PluralCategory) -> String? {
        let base = future ? RelativeDateFormatter.future : RelativeDateFormatter.past
        let forms: [PluralCategory] = [.zero, .one, .two, .few, .many, .other]
        let index = forms.firstIndex(of: category) ?? 5
        return text(field, base + index) ?? (index == 5 ? nil : text(field, base + 5))
    }

    /// The field of the data for a unit (RelDateTimeFmtDataSink::relUnitFromGeneric and absUnitFromGeneric).
    static let relativeFields = ["second", "minute", "hour", "day", "week", "month", "year"]
    static let absoluteFields = ["sun", "mon", "tue", "wed", "thu", "fri", "sat", "day", "week", "month", "year", "second", "quarter", "hour", "minute"]
    static let dateTimeFields = ["year", "quarter", "month", "week", "day", "hour", "minute", "second", "sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    /// adjustForContext: at the start of a sentence, a first letter in lower case becomes title case, with the rules
    /// of the language as ICU4C's toTitle has them: "i" is "İ" in Turkish and Azerbaijani, "ij" is "IJ" in Dutch.
    func adjusted(_ text: String) -> String {
        guard capitalization == .beginningOfSentence, let first = text.unicodeScalars.first, first.properties.isLowercase else { return text }
        let rest = text.unicodeScalars.dropFirst()
        if first == "i" && (language == "tr" || language == "az") { return "\u{130}" + String(rest) }
        if first == "i" && language == "nl" && rest.first == "j" { return "IJ" + String(rest.dropFirst()) }
        return first.properties.titlecaseMapping + String(rest)
    }

    /// The number, and the plural form of the number as written (QuantityFormatter::formatAndSelect).
    func numberAndForm(_ value: Double) -> (String, PluralCategory) {
        (numbers.format(value), numbers.pluralCategory(ofRounded: value, precision: nil))
    }

    /// "in 3 days", "3 days ago" (formatImpl): `direction` must be `.last` or `.next` (else nil, as ICU4C's error).
    public func format(_ quantity: Double, _ direction: RelativeDirection, _ unit: RelativeUnit) -> String? {
        guard direction == .last || direction == .next else { return nil }
        let (number, form) = numberAndForm(quantity)
        guard let pattern = pattern(RelativeDateFormatter.relativeFields[unit.rawValue], future: direction == .next, form) else { return nil }
        return adjusted(pattern.replacingFirstPlaceholder(with: number))
    }

    /// "yesterday", "next Tuesday", "this year", "now" (formatAbsoluteImpl). nil for `.now` with a direction that is
    /// not `.plain` (ICU4C's error); "" where the data has no text.
    public func format(_ direction: RelativeDirection, _ unit: AbsoluteUnit) -> String? {
        if unit == .now && direction != .plain { return nil }
        return adjusted(absolute(direction, unit))
    }

    /// RelativeDateTimeCacheData::getAbsoluteUnitString, as the sink of ICU4C fills it.
    func absolute(_ direction: RelativeDirection, _ unit: AbsoluteUnit) -> String {
        let field = RelativeDateFormatter.absoluteFields[unit.rawValue]
        if unit == .now { return text("second", RelativeDateFormatter.relativeZero) ?? "" }
        if direction == .plain {
            // The weekdays: the stand-alone names of the locale (loadWeekdayNames); the others: the display name.
            return text(field, unit.rawValue <= AbsoluteUnit.saturday.rawValue ? RelativeDateFormatter.weekdayName : RelativeDateFormatter.name) ?? ""
        }
        return text(field, RelativeDateFormatter.relativeZero + direction.rawValue - 2) ?? ""
    }

    /// "in 1 day", "1 day ago", never "tomorrow" (formatNumericImpl): the sign of the offset gives the direction.
    public func formatNumeric(_ offset: Double, _ unit: RelativeDateTimeUnit) -> String {
        adjusted(numeric(offset, unit))
    }

    func numeric(_ offset: Double, _ unit: RelativeDateTimeUnit) -> String {
        // std::signbit of ICU4C: -0.0 is the past.
        let future = offset.sign == .plus
        let (number, form) = numberAndForm(abs(offset))
        guard let pattern = pattern(RelativeDateFormatter.dateTimeFields[unit.rawValue], future: future, form) else { return "" }
        return pattern.replacingFirstPlaceholder(with: number)
    }

    /// A relative date and a time in one text: "yesterday, 3:50" (combineDateAndTime), with the pattern of the
    /// locale that joins a date and a time.
    public func combineDateAndTime(_ relativeDate: String, _ time: String) -> String {
        let pattern = table.find(from: start, key: RelativeDateFormatter.dateTime).map { table.string($0.reference) } ?? "{1} {0}"
        return icuSimpleFormat(pattern, [time, relativeDate])
    }

    /// "tomorrow" where the data has a text for the offset (-2 to 2), else as `formatNumeric` (formatRelativeImpl).
    public func format(offset: Double, _ unit: RelativeDateTimeUnit) -> String {
        var direction: RelativeDirection?
        if offset > -2.1 && offset < 2.1 {
            let hundredths = offset * 100
            switch Int(hundredths < 0 ? hundredths - 0.5 : hundredths + 0.5) {
            case -200: direction = .lastTwo
            case -100: direction = .last
            case 0: direction = .this
            case 100: direction = .next
            case 200: direction = .nextTwo
            default: break
            }
        }
        var absoluteUnit: AbsoluteUnit?
        switch unit {
        case .year: absoluteUnit = .year
        case .quarter: absoluteUnit = .quarter
        case .month: absoluteUnit = .month
        case .week: absoluteUnit = .week
        case .day: absoluteUnit = .day
        case .second:
            if direction == .this { (absoluteUnit, direction) = (.now, .plain) }
        case .sunday: absoluteUnit = .sunday
        case .monday: absoluteUnit = .monday
        case .tuesday: absoluteUnit = .tuesday
        case .wednesday: absoluteUnit = .wednesday
        case .thursday: absoluteUnit = .thursday
        case .friday: absoluteUnit = .friday
        case .saturday: absoluteUnit = .saturday
        case .hour: absoluteUnit = .hour
        case .minute: absoluteUnit = .minute
        }
        if let direction, let absoluteUnit {
            let text = absolute(direction, absoluteUnit)
            if !text.isEmpty { return adjusted(text) }
        }
        return adjusted(numeric(offset, unit))
    }
}

extension String {
    /// The text with the first "{0}" replaced (SimpleModifier::formatAsPrefixSuffix of a "{0}" pattern).
    func replacingFirstPlaceholder(with value: String) -> String {
        guard let (before, after) = splitAtFirstPlaceholder() else { return self }
        return before + value + after
    }

    /// The text before and after the first "{0}"; nil when there is none. The bytes of the UTF-8 are compared: an ASCII
    /// byte is never inside a character of more than one byte, so this is the match by code points (not by characters,
    /// where "{0}" followed by a combining mark would not match).
    func splitAtFirstPlaceholder() -> (before: String, after: String)? {
        let bytes = utf8
        var index = bytes.startIndex
        while index != bytes.endIndex {
            if bytes[index] == 0x7B {
                var next = bytes.index(after: index)
                if next != bytes.endIndex && bytes[next] == 0x30 {
                    bytes.formIndex(after: &next)
                    if next != bytes.endIndex && bytes[next] == 0x7D {
                        return (String(self[..<index]), String(self[bytes.index(after: next)...]))
                    }
                }
            }
            bytes.formIndex(after: &index)
        }
        return nil
    }
}

// Decision 109.
/// "in 3 days", "3 days ago", "yesterday": a number of one unit of time, before or after now (ICU4X's
/// RelativeTimeFormatter). The number is a DecimalNumber, written as it is: "in 1.50 days". Its sign gives the direction
/// (a negative number, also "-0", is in the past).
public struct RelativeTimeFormatter: Sendable {
    /// The unit of the formatter (ICU4X makes one formatter for each unit and width).
    public enum Unit: Sendable, Hashable, CaseIterable {
        /// Seconds.
        case second
        /// Minutes.
        case minute
        /// Hours.
        case hour
        /// Days: "in 3 days", or with `.auto` "tomorrow".
        case day
        /// Weeks.
        case week
        /// Months.
        case month
        /// Quarters.
        case quarter
        /// Years.
        case year

        var dateTimeUnit: RelativeDateTimeUnit {
            switch self {
            case .second: .second
            case .minute: .minute
            case .hour: .hour
            case .day: .day
            case .week: .week
            case .month: .month
            case .quarter: .quarter
            case .year: .year
            }
        }
    }

    /// Whether a word of the locale stands for a small number (ICU4X's Numeric): `.always` "in 1 day"; `.auto`
    /// "tomorrow" where the locale has a word for the number (a single digit, -2 to 2, with no fraction shown).
    public enum Numeric: Sendable, Hashable {
        /// Always the number: "in 1 day".
        case always
        /// The locale's word where it has one: "tomorrow", "yesterday".
        case auto
    }

    let base: RelativeDateFormatter
    /// The unit of the numbers that the formatter writes.
    public let unit: Unit
    /// Whether the locale's words for small numbers are used.
    public let numeric: Numeric

    /// Whether the data has all that the full data has for the locale.
    package var isComplete: Bool { base.isComplete }

    // One form of each initializer (decision 112; see Numbers/FormatterInitializers.swift).
    /// A formatter for one unit in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(unit: Unit, width: RelativeDateStyle = .long, numeric: Numeric = .always, locale: String) {
        self = RelativeDateFormat.tables.relativeTimeFormatter(unit: unit, width: width, numeric: numeric, inLocaleIdentifier: locale)
    }

    /// A formatter for one unit in a locale that the code names (`.de`): the data tool gives the app that locale's texts.
    @_alwaysEmitIntoClient
    public init(unit: Unit, width: RelativeDateStyle = .long, numeric: Numeric = .always, locale: LocaleIdentifier) {
        self = RelativeDateFormat.tables.relativeTimeFormatter(unit: unit, width: width, numeric: numeric, in: locale)
    }


    /// The unit's patterns and words, made once (S2, 2026-11-24: they were read from the data on every call).
    let texts: RelativeUnitTexts

    init(base: RelativeDateFormatter, unit: Unit, numeric: Numeric) {
        (self.base, self.unit, self.numeric) = (base, unit, numeric)
        texts = RelativeUnitTexts(base, unit.dateTimeUnit, words: numeric == .auto)
    }

    /// The text for a number of the unit: "in 3 days" for 3, "3 days ago" for -3 (a negative number, also -0, is in the
    /// past); with `.auto`, "tomorrow" for 1 where the locale has the word.
    public func format(_ value: DecimalNumber) -> String {
        let past = value.sign == .negative
        let magnitude = value.withSign(.none)
        // Not a number and the infinities have no digits: never a word ("today" was written for NaN before 2026-11-24).
        let finite = !value.quantity.isNaN && !value.quantity.isInfinite
        if numeric == .auto && finite && magnitude.shownMagnitudes == 0...0 && !(past && magnitude.isZero) {
            let digit = Int(magnitude.digit(at: 0)) * (past ? -1 : 1)
            if (-2...2).contains(digit), let word = texts.words[digit + 2] { return word }
        }
        let index = (past ? 6 : 0) + base.numbers.pluralCategory(of: magnitude).formIndex
        guard let before = texts.before[index] else { return "" }
        guard let after = texts.after[index] else { return base.adjusted(before) }
        return base.adjusted(before + texts.numberText(magnitude) + after)
    }
}

/// The texts of one unit of a RelativeTimeFormatter, made once from the data: the 12 patterns (the future, then the past;
/// the plural forms zero, one, two, few, many, other, each falling back to other as `pattern` does) split at the first
/// "{0}", and with `.auto` the locale's words for -2 to 2 (nil where the text is the numeric one).
final class RelativeUnitTexts: @unchecked Sendable {
    /// The text before the number; nil where the locale has no pattern.
    let before: [String?]
    /// The text after the number; nil where the pattern has no "{0}" (it is written as it is).
    let after: [String?]
    /// The words for -2 to 2 (index: the number + 2).
    let words: [String?]
    /// The number formatter that writes a DecimalNumber as it is, set once (S2, 2026-11-24: the large formatter was
    /// copied on every call to set it).
    private let numbers: NumberOptionsFormatter

    /// The number's text, by the formatter used in place in this method of the class.
    func numberText(_ number: DecimalNumber) -> String { numbers.format(number) }

    init(_ base: RelativeDateFormatter, _ unit: RelativeDateTimeUnit, words withWords: Bool) {
        var asIs = base.numbers
        asIs.writesAsIs = true
        numbers = asIs
        let field = RelativeDateFormatter.dateTimeFields[unit.rawValue]
        var before = [String?](repeating: nil, count: 12), after = [String?](repeating: nil, count: 12)
        // PluralCategory.allCases: zero, one, two, few, many, other (the order of `formIndex`).
        let forms = PluralCategory.allCases
        for index in 0..<12 {
            guard let pattern = base.pattern(field, future: index < 6, forms[index % 6]) else { continue }
            if let (head, tail) = pattern.splitAtFirstPlaceholder() {
                (before[index], after[index]) = (head, tail)
            } else {
                before[index] = pattern
            }
        }
        (self.before, self.after) = (before, after)
        // A word of the locale, not the numeric text.
        var words = [String?](repeating: nil, count: 5)
        if withWords {
            for digit in -2...2 {
                let text = base.format(offset: Double(digit), unit)
                if text != base.formatNumeric(Double(digit), unit) { words[digit + 2] = text }
            }
        }
        self.words = words
    }
}

extension RelativeDateFormat {
    /// A formatter of one unit of relative time in a locale that the code names.
    @usableFromInline
    package func relativeTimeFormatter(unit: RelativeTimeFormatter.Unit, width: RelativeDateStyle = .long, numeric: RelativeTimeFormatter.Numeric = .always,
                                      in locale: LocaleIdentifier) -> RelativeTimeFormatter {
        RelativeTimeFormatter(base: formatter(style: width, in: locale), unit: unit, numeric: numeric)
    }

    /// A formatter of one unit of relative time in a locale that is known only at run time.
    @usableFromInline
    package func relativeTimeFormatter(unit: RelativeTimeFormatter.Unit, width: RelativeDateStyle = .long, numeric: RelativeTimeFormatter.Numeric = .always,
                                      inLocaleIdentifier identifier: String) -> RelativeTimeFormatter {
        RelativeTimeFormatter(base: formatter(style: width, inLocaleIdentifier: identifier), unit: unit, numeric: numeric)
    }
}

// The Int and Double overloads (the user, 2026-11-24, question 24b: wrapping a number in DecimalNumber on a known
// formatter is "incredible user unfriendly"). They are emitted into the app that calls them: the library exports only
// the small function for a Double that is not a number or infinite.
extension RelativeTimeFormatter {
    /// The text of a whole number: 3 is "in 3 days", -1 "1 day ago" in English.
    @_alwaysEmitIntoClient
    public func format(_ value: Int) -> String { format(DecimalNumber(value)) }

    /// The text of a Double, with the fewest digits that give the same Double back: 1.5 is "in 1.5 days" in English.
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

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension RelativeDateFormatter {
    /// A formatter of relative dates in a locale that is known only at run time. `numberOptions`: how the number is
    /// written (as ICU4C's NumberFormat that a caller gives); by default the decimal format of the locale.
    @_alwaysEmitIntoClient
    public init(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none, numberOptions: NumberOptions? = nil, locale: String) {
        self = RelativeDateFormat.tables.formatter(style: style, capitalization: capitalization, numberOptions: numberOptions, inLocaleIdentifier: locale)
    }

    /// A formatter of relative dates in a locale that the code names.
    @_alwaysEmitIntoClient
    public init(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none, numberOptions: NumberOptions? = nil, locale: LocaleIdentifier) {
        self = RelativeDateFormat.tables.formatter(style: style, capitalization: capitalization, numberOptions: numberOptions, in: locale)
    }
}
