// Relative dates against ICU4C 80: Tests/Golden/relative-icu4c.txt is the output of Verification/oracle/icu_relative.cpp
// for en, ar and pl (all four functions, 3 styles and the capital at the start of a sentence). The comparison of all
// identifiers is in Scripts/verify-icu4c.sh dates.

import Testing
import ICU4SRelativeDates
import ICU4STestSupport

@Suite struct RelativeDateTests {
    @Test func againstICU4C() throws {
        let styles: [String: (ICURelativeDateStyle, ICURelativeCapitalization)] = ["long": (.long, .none), "short": (.short, .none),
                                                                                    "narrow": (.narrow, .none), "cap": (.long, .beginningOfSentence)]
        var formatters: [String: ICURelativeDateFormatter] = [:]
        var wrong: [String] = [], count = 0
        for line in golden("relative-icu4c.txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let key = f[0] + " " + f[1]
            if formatters[key] == nil {
                let (style, capitalization) = styles[f[1]]!
                formatters[key] = LoadedData.full.relativeDateFormat.formatter(style: style, capitalization: capitalization, inLocaleIdentifier: f[0])
            }
            let formatter = formatters[key]!
            let what = f[2].split(separator: " ").map(String.init)
            let text: String
            switch what[0] {
            case "q": text = formatter.format(Double(what[1])!, ICURelativeDirection(rawValue: Int(what[2])!)!, ICURelativeUnit(rawValue: Int(what[3])!)!) ?? "!"
            case "a": text = formatter.format(ICURelativeDirection(rawValue: Int(what[1])!)!, ICUAbsoluteUnit(rawValue: Int(what[2])!)!) ?? "!"
            case "n": text = formatter.formatNumeric(Double(what[1])!, ICURelativeDateTimeUnit(rawValue: Int(what[2])!)!)
            default: text = formatter.format(offset: Double(what[1])!, ICURelativeDateTimeUnit(rawValue: Int(what[2])!)!)
            }
            if text != f[3] { wrong.append("\(key) \(f[2]): \(text) | ICU4C \(f[3])") }
            count += 1
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(count == 5136)
    }

    @Test func someTexts() {
        let english = LoadedData.full.relativeDateFormat.formatter(inLocaleIdentifier: "en")
        #expect(english.format(3, .next, .days) == "in 3 days")
        #expect(english.format(.last, .monday) == "last Monday")
        #expect(english.format(offset: -1, .day) == "yesterday")
        #expect(english.formatNumeric(-1, .day) == "1 day ago")
        #expect(english.format(.plain, .now) == "now")
        let german = LoadedData.full.relativeDateFormat.formatter(style: .short, inLocaleIdentifier: "de")
        #expect(german.format(offset: 2, .day) == "übermorgen")
    }
}
