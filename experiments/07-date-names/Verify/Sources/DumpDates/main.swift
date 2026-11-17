// Prints every date name of the locales on standard input, in the same form as oracle/icu_dates.cpp.
// Arguments: the calendars. Standard input: one locale on each line.
// Each line of the output: locale, calendar, set, then "item=name" for each name, with the separator U+001F.

import ICU4S

let types = ["months", "days", "quarters", "eras", "dayPeriods"]
let contexts = ["format", "stand-alone"]
let widths = ["wide", "abbreviated", "narrow", "short"]

while let locale = readLine() {
    var out = ""
    for calendar in CommandLine.arguments.dropFirst() {
        guard let names = ICUDateNames.table.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale) else {
            fatalError("the data has no calendar \(calendar)")
        }
        for (type, typeName) in types.enumerated() {
            for context in ICUNameContext.allCases where !(typeName == "eras" && context == .standalone) {
                for width in ICUNameWidth.allCases where !(width == .short && typeName != "days") {
                    out += "\(locale)\t\(calendar)\t\(typeName)/\(contexts[context.rawValue])/\(widths[width.rawValue])\t"
                    for (item, name) in names.names(type: type, context, width) where !name.isEmpty {
                        out += "\u{1F}\(item)=\(name)"
                    }
                    out += "\n"
                }
            }
        }
    }
    print(out, terminator: "")
}
