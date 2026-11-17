// Prints every region name of the locales on standard input, for the comparison with ICU4C.
// Line 1 of the input: the region codes. Each next line: one locale.

import ICU4S

let codes = (readLine() ?? "").split(separator: " ").map(String.init)
while let locale = readLine() {
    let names = ICUDisplayNames.regions.names(inLocaleIdentifier: locale)
    for code in codes {
        print("\(locale)\t\(code)\t\(names[code] ?? code)")
    }
}
