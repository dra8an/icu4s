// Relative dates and times: "yesterday", "in 3 days", "last Monday", "2 hours ago". A port of ICU4C's
// RelativeDateTimeFormatter (icu4c/source/i18n/reldatefmt.cpp), with the texts of the kind dates/relative
// (DataBuild/kind_relative_dates.py), the number formatting and the plural rules of Numbers.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import CData
import ICU4S
import Numbers

/// The width of the texts (UDateRelativeDateTimeFormatterStyle): "in 3 days", "in 3 days" (short: "in 3 days" in English,
/// "in 3 Tagen" / "in 3 Tg." in German), "in 3d".
public enum RelativeDateStyle: Int, Sendable, CaseIterable {
    case long = 0, short, narrow
}

/// UDateDirection: which one of a unit: the one before the last, the last, this one, the next, the one after the next;
/// or "plain", the unit alone ("Sunday", "day").
public enum RelativeDirection: Int, Sendable, CaseIterable {
    case lastTwo = 0, last, this, next, nextTwo, plain
}

/// UDateRelativeUnit: a unit counted with a number, for `format(_:_:_:)` ("in 3 days").
public enum RelativeUnit: Int, Sendable, CaseIterable {
    case seconds = 0, minutes, hours, days, weeks, months, years
}

/// UDateAbsoluteUnit: a unit with a direction and no number, for `format(_:_:)` ("next Tuesday", "this year", "now").
public enum AbsoluteUnit: Int, Sendable, CaseIterable {
    case sunday = 0, monday, tuesday, wednesday, thursday, friday, saturday, day, week, month, year, now, quarter, hour, minute
}

/// URelativeDateTimeUnit: the unit of `format(offset:_:)` and `formatNumeric(_:_:)`.
public enum RelativeDateTimeUnit: Int, Sendable, CaseIterable {
    case year = 0, quarter, month, week, day, hour, minute, second, sunday, monday, tuesday, wednesday, thursday, friday, saturday
}

/// How the text starts (UDisplayContext): as it is, or with a capital letter at the start of a sentence.
public enum RelativeCapitalization: Sendable {
    case none, beginningOfSentence
}

extension RelativeDateFormat {
    /// A formatter of relative dates in a locale that is known only at run time. `numberOptions`: how the number is
    /// written (as ICU4C's NumberFormat that a caller gives); by default the decimal format of the locale.
    public func formatter(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none,
                          numberOptions: NumberOptions? = nil, inLocaleIdentifier identifier: String) -> RelativeDateFormatter {
        RelativeDateFormatter(tables: self, style: style, capitalization: capitalization, numberOptions: numberOptions, locale: identifier)
    }

    /// A formatter of relative dates in a locale that the code names.
    public func formatter(style: RelativeDateStyle = .long, capitalization: RelativeCapitalization = .none,
                          numberOptions: NumberOptions? = nil, in locale: ICULocale) -> RelativeDateFormatter {
        RelativeDateFormatter(tables: self, style: style, capitalization: capitalization, numberOptions: numberOptions,
                                 locale: String(cString: locale.identifier))
    }
}

public struct RelativeDateFormatter: Sendable {
    let table: TableReader
    let start: Int?
    let style: RelativeDateStyle
    let capitalization: RelativeCapitalization
    let numbers: ICUNumberFormatter
    /// The language of the locale, for the rules of title case.
    let language: String
    /// True when the texts are those that the full data gives for the locale.
    public let isComplete: Bool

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
        numbers = ICUNumberFormatter(numbers: NumbersTable(table: TableReader(table: tables.numbers, locales: tables.locales, kind: 3, name: "numbers")),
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
        return adjusted(pattern.replacingFirst("{0}", with: number))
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
        return pattern.replacingFirst("{0}", with: number)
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
    /// The text with the first place holder replaced (SimpleModifier::formatAsPrefixSuffix of a "{0}" pattern).
    func replacingFirst(_ placeholder: String, with value: String) -> String {
        let text = Array(unicodeScalars), wanted = Array(placeholder.unicodeScalars)
        guard text.count >= wanted.count else { return self }
        for start in 0...(text.count - wanted.count) where Array(text[start..<(start + wanted.count)]) == wanted {
            var result = String.UnicodeScalarView()
            result.append(contentsOf: text[..<start])
            result.append(contentsOf: value.unicodeScalars)
            result.append(contentsOf: text[(start + wanted.count)...])
            return String(result)
        }
        return self
    }
}

/// "in 3 days", "3 days ago", "yesterday": a number of one unit of time, before or after now (decision 109; ICU4X's
/// RelativeTimeFormatter). The number is a DecimalNumber, written as it is: "in 1.50 days". Its sign gives the direction
/// (a negative number, also "-0", is in the past).
public struct RelativeTimeFormatter: Sendable {
    /// The unit of the formatter (ICU4X makes one formatter for each unit and width).
    public enum Unit: Sendable, Hashable, CaseIterable {
        case second, minute, hour, day, week, month, quarter, year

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
        case always, auto
    }

    let base: RelativeDateFormatter
    public let unit: Unit
    public let numeric: Numeric

    /// Whether the data has all that the full data has for the locale.
    public var isComplete: Bool { base.isComplete }

    // One form of each initializer (decision 112; see Numbers/FormatterInitializers.swift).
    @_alwaysEmitIntoClient
    public init(unit: Unit, width: RelativeDateStyle = .long, numeric: Numeric = .always, locale: String) {
        self = RelativeDateFormat.tables.relativeTimeFormatter(unit: unit, width: width, numeric: numeric, inLocaleIdentifier: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: Unit, width: RelativeDateStyle = .long, numeric: Numeric = .always, locale: ICULocale) {
        self = RelativeDateFormat.tables.relativeTimeFormatter(unit: unit, width: width, numeric: numeric, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(unit: Unit, width: RelativeDateStyle = .long, numeric: Numeric = .always, locale: Locale) {
        self.init(unit: unit, width: width, numeric: numeric, locale: locale.identifier(.bcp47))
    }

    init(base: RelativeDateFormatter, unit: Unit, numeric: Numeric) {
        (self.base, self.unit, self.numeric) = (base, unit, numeric)
    }

    public func format(_ value: DecimalNumber) -> String {
        let past = value.sign == .negative
        let magnitude = value.withSign(.none)
        if numeric == .auto && magnitude.shownMagnitudes == 0...0 && !(past && magnitude.isZero) {
            let digit = Int(magnitude.digit(at: 0)) * (past ? -1 : 1)
            if (-2...2).contains(digit) {
                let text = base.format(offset: Double(digit), unit.dateTimeUnit)
                // A word of the locale, not the numeric text.
                if text != base.formatNumeric(Double(digit), unit.dateTimeUnit) { return text }
            }
        }
        let field = RelativeDateFormatter.dateTimeFields[unit.dateTimeUnit.rawValue]
        guard let pattern = base.pattern(field, future: !past, base.numbers.pluralCategory(of: magnitude)) else { return "" }
        return base.adjusted(pattern.replacingFirst("{0}", with: base.numbers.format(magnitude)))
    }
}

extension RelativeDateFormat {
    /// A formatter of one unit of relative time in a locale that the code names.
    public func relativeTimeFormatter(unit: RelativeTimeFormatter.Unit, width: RelativeDateStyle = .long, numeric: RelativeTimeFormatter.Numeric = .always,
                                      in locale: ICULocale) -> RelativeTimeFormatter {
        RelativeTimeFormatter(base: formatter(style: width, in: locale), unit: unit, numeric: numeric)
    }

    /// A formatter of one unit of relative time in a locale that is known only at run time.
    public func relativeTimeFormatter(unit: RelativeTimeFormatter.Unit, width: RelativeDateStyle = .long, numeric: RelativeTimeFormatter.Numeric = .always,
                                      inLocaleIdentifier identifier: String) -> RelativeTimeFormatter {
        RelativeTimeFormatter(base: formatter(style: width, inLocaleIdentifier: identifier), unit: unit, numeric: numeric)
    }
}
