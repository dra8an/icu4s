// Prints what the library gives with the full data, in the form of the ICU4C programs of Verification/oracle.
//
//     icu4s-verify dates <calendar>...     standard input: one locale on each line
//     icu4s-verify regions                 standard input: line 1 the region codes, then one locale on each line

import ICU4S
import ICU4STestSupport

let arguments = Array(CommandLine.arguments.dropFirst())
let data = LoadedData.full

switch arguments.first {
case "dates":
    while let locale = readLine() {
        var out = ""
        for calendar in arguments.dropFirst() {
            guard let names = data.dateNames.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale) else {
                fatalError("the data has no calendar \(calendar)")
            }
            for set in DateNameSets.all { out += dateNamesLine(names, locale: locale, set: set) + "\n" }
        }
        print(out, terminator: "")
    }
case "regions":
    let codes = (readLine() ?? "").split(separator: " ").map(String.init)
    while let locale = readLine() {
        let names = data.regions.names(inLocaleIdentifier: locale)
        var out = ""
        for code in codes { out += "\(locale)\t\(code)\t\(names[code] ?? code)\n" }
        print(out, terminator: "")
    }
default:
    print("usage: icu4s-verify dates <calendar>... | regions")
}
