// The demo app. Its code names one locale, .de. It is localized in English and
// Japanese. Each argument is one more locale, known only at run time.

import ICU4S

let regions = ["DE", "JP", "US", "001"]

func show(_ names: LocalizedNames) {
    let text = regions.map { names[$0] ?? "(\($0))" }.joined(separator: ", ")
    let note = names.isComplete ? "" : "   [the data is not complete for this locale, used: \(names.locale)]"
    print("\(names.requestedLocale): \(text)\(note)")
}

show(ICUDisplayNames.regions.names(in: .de))
for identifier in CommandLine.arguments.dropFirst() {
    show(ICUDisplayNames.regions.names(inLocaleIdentifier: identifier))
}
