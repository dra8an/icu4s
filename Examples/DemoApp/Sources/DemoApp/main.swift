// The demo app. Its code names one locale, .de, one calendar, .gregorian, and one time zone,
// .europe_berlin. It is localized in English and Japanese. Each argument is one more locale,
// known only at run time.

import Core
import DatePatterns
import DisplayNames

/// 5 January 2024, 09:07:03 UTC.
let moment = 1_704_445_623.0

func show(_ names: RegionDisplayNames, _ locale: String) {
    let text = ["DE", "JP", "US"].map { names[$0] ?? $0 }.joined(separator: ", ")
    print("\(locale) regions: \(text)")
}

func show(_ names: CalendarNames, _ locale: String) {
    let months = names.months().prefix(3).joined(separator: ", ")
    let days = names.weekdays(.short).joined(separator: " ")
    let eras = names.eras().suffix(2).map(\.name).joined(separator: ", ")
    print("\(locale) \(names.calendar): \(months) | \(days) | \(eras)")
}

let berlin = TimeZoneRules(.europe_berlin)

func show(_ formatter: DatePatternFormatter, _ locale: String) {
    print("\(locale) date: \(formatter.format(secondsSince1970: moment, in: berlin))")
}

show(RegionDisplayNames(locale: .de), "de")
show(CalendarNames(for: .gregorian, locale: .de), "de")
show(DatePatternFormatter(date: .full, time: .full, calendar: .gregorian, locale: .de), "de")
for identifier in CommandLine.arguments.dropFirst() {
    show(RegionDisplayNames(locale: identifier), identifier)
    show(DatePatternFormatter(date: .full, time: .full, calendar: .gregorian, locale: identifier), identifier)
}
