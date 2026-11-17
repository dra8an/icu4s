// The demo app. Its code names one locale, .de, and one calendar, .gregorian. It is
// localized in English and Japanese. Each argument is one more locale, known only at run time.

import ICU4S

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

show(ICUDisplayNames.regions.names(in: .de))
show(ICUDateNames.table.names(for: .gregorian, in: .de))
for identifier in CommandLine.arguments.dropFirst() {
    show(ICUDisplayNames.regions.names(inLocaleIdentifier: identifier))
    show(ICUDateNames.table.names(for: .gregorian, inLocaleIdentifier: identifier))
}
