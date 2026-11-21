// The demo app. Its code names one locale, .de, one calendar, .gregorian, and one time zone,
// .europe_berlin. It is localized in English and Japanese. Each argument is one more locale,
// known only at run time.

import Core
import DatePatterns

/// 5 January 2024, 09:07:03 UTC.
let moment = 1_704_445_623.0

func note(_ complete: Bool, _ used: String) -> String {
    complete ? "" : "   [the data is not complete for this locale, used: \(used)]"
}

func show(_ names: LocalizedNames) {
    let text = ["DE", "JP", "US"].map { names[$0] ?? "(\($0))" }.joined(separator: ", ")
    print("\(names.requestedLocale) regions: \(text)\(note(names.isComplete, names.locale))")
}

func show(_ names: CalendarNames) {
    let months = names.months().prefix(3).joined(separator: ", ")
    let days = names.weekdays(.short).joined(separator: " ")
    let eras = names.eras().suffix(2).map(\.name).joined(separator: ", ")
    print("\(names.requestedLocale) \(names.calendar): \(months) | \(days) | \(eras)\(note(names.isComplete, names.locale))")
}

let berlin = TimeZones.table.zone(.europe_berlin)

func show(_ formatter: DatePatternFormatter) {
    print("\(formatter.requestedLocale) date: \(formatter.format(secondsSince1970: moment, in: berlin))\(formatter.isComplete ? "" : "   [the data is not complete for this locale]")")
}

show(RegionNames.regions.names(in: .de))
show(DateNames.table.names(for: .gregorian, in: .de))
show(DateFormat.tables.formatter(date: .full, time: .full, calendar: .gregorian, in: .de))
for identifier in CommandLine.arguments.dropFirst() {
    show(RegionNames.regions.names(inLocaleIdentifier: identifier))
    show(DateFormat.tables.formatter(date: .full, time: .full, calendar: .gregorian, inLocaleIdentifier: identifier))
}
