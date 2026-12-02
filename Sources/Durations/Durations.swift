// Durations (overnight T10, decision 208): a duration as its fields, and its text in a locale, as ICU4C's MeasureFormat
// with the measures of a duration: formatMeasures in the widths wide, short and narrow (each field with its unit, joined
// by the list patterns of units), and the numeric width (CLDR's durationUnits: "1:05:47"). Built on the mixed measures
// of the module Units (UnitFormat.format(measures:) and formatNumeric(measures:)); no copied code.

import CData
import Core
import NumberSkeletons
import Units

/// A duration as its fields: plain numbers, each in its unit (ICU4X's Duration). A field of 0 is left out of the text.
public struct Duration: Sendable, Hashable {
    /// Years.
    public var years: Double
    /// Months.
    public var months: Double
    /// Weeks.
    public var weeks: Double
    /// Days.
    public var days: Double
    /// Hours.
    public var hours: Double
    /// Minutes.
    public var minutes: Double
    /// Seconds (with a fraction: 5.25).
    public var seconds: Double
    /// Milliseconds.
    public var milliseconds: Double
    /// Microseconds.
    public var microseconds: Double
    /// Nanoseconds.
    public var nanoseconds: Double

    /// A duration of these fields.
    public init(years: Double = 0, months: Double = 0, weeks: Double = 0, days: Double = 0, hours: Double = 0, minutes: Double = 0,
                seconds: Double = 0, milliseconds: Double = 0, microseconds: Double = 0, nanoseconds: Double = 0) {
        (self.years, self.months, self.weeks, self.days, self.hours) = (years, months, weeks, days, hours)
        (self.minutes, self.seconds, self.milliseconds, self.microseconds, self.nanoseconds) = (minutes, seconds, milliseconds, microseconds, nanoseconds)
    }

    /// The fields in order, from years to nanoseconds.
    var fields: [Double] { [years, months, weeks, days, hours, minutes, seconds, milliseconds, microseconds, nanoseconds] }
}

/// Formats durations in a locale ("1 hour, 5 minutes, 47 seconds", "1 hr, 5 min, 47 sec", "1h 5m 47s", "1:05:47"), as
/// ICU4C's MeasureFormat::formatMeasures with the fields of the duration that are not 0.
public struct DurationFormatter: Sendable {
    /// How the duration looks (ICU4C's UMeasureFormatWidth).
    public enum Style: Sendable, Hashable {
        /// The units in words: "1 hour, 5 minutes" (UMEASFMT_WIDTH_WIDE).
        case long
        /// The units abbreviated: "1 hr, 5 min" (UMEASFMT_WIDTH_SHORT).
        case short
        /// The units as short as can be: "1h 5m" (UMEASFMT_WIDTH_NARROW).
        case narrow
        /// Hours, minutes and seconds as a clock shows them: "1:05:47" (UMEASFMT_WIDTH_NUMERIC, CLDR's durationUnits);
        /// other fields as `narrow`.
        case digital
    }

    let state: DurationFormatterState

    @usableFromInline
    package init(units: UnitFormat, units names: [String], inLocaleIdentifier locale: String, style: Style) {
        state = DurationFormatterState(units: units, names: names, locale: locale, style: style)
    }

    /// The text of a duration; the fields that are 0 are left out ("0 seconds" when all are).
    public func format(_ duration: Duration) -> String {
        var measures: [(value: Double, unitIdentifier: String)] = []
        for (value, unit) in zip(duration.fields, state.names) where value != 0 { measures.append((value, unit)) }
        if measures.isEmpty { measures = [(0, state.names[6])] }
        var options = NumberOptions()
        switch state.style {
        case .long: options.currencyWidth = .fullName
        case .short: options.currencyWidth = .short
        case .narrow, .digital: options.currencyWidth = .narrow
        }
        let text = state.style == .digital
            ? state.units.formatNumeric(measures: measures, options, inLocaleIdentifier: state.locale)
            : state.units.format(measures: measures, options, inLocaleIdentifier: state.locale)
        return text ?? ""
    }
}

/// The read-only state of a duration formatter.
final class DurationFormatterState: @unchecked Sendable {
    let units: UnitFormat
    let names: [String]
    let locale: String
    let style: DurationFormatter.Style

    init(units: UnitFormat, names: [String], locale: String, style: DurationFormatter.Style) {
        (self.units, self.names, self.locale, self.style) = (units, names, locale, style)
    }
}

extension DurationFormatter {
    /// A formatter in a locale that the code names (`.de`): the data tool ships its data of the 10 units of a duration.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, style: Style = .short) {
        self.init(units: UnitFormat.tables, units: DurationFormatter.unitNames, inLocaleIdentifier: String(cString: locale.identifier), style: style)
    }

    /// A formatter in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String, style: Style = .short) {
        self.init(units: UnitFormat.tables, units: DurationFormatter.unitNames, inLocaleIdentifier: locale, style: style)
    }

    /// The units of the fields, by the values that name their data (so that the data tool ships exactly these units).
    @_alwaysEmitIntoClient
    static var unitNames: [String] {
        [UnitIdentifier.year, .month, .week, .day, .hour, .minute, .second, .millisecond, .microsecond, .nanosecond].map { String(cString: $0.identifier) }
    }
}
