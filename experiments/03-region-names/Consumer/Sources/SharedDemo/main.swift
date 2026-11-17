// The demo app of the shared library case. The same code as Sources/RegionsDemo.
// Its code names two locales, .de and .ja. Each argument is one more locale.

import ICU4S

let regions = ["DE", "JP", "US", "BR", "001"]

func show(_ names: LocalizedNames) {
    let text = regions.map { names[$0] ?? "(\($0))" }.joined(separator: ", ")
    let note = names.isExact ? "" : "   [not in the data, used: \(names.locale)]"
    print("\(names.requestedLocale): \(text)\(note)")
}

show(ICUDisplayNames.regions.names(in: .de))
show(ICUDisplayNames.regions.names(in: .ja))
for identifier in CommandLine.arguments.dropFirst() {
    show(ICUDisplayNames.regions.names(inLocaleIdentifier: identifier))
}
