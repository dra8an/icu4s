// The Hebrew year without its 5000 (the code review of 2026-11-29). ICU4C 80 drops the 5000 of a year of the current
// thousand only when the whole date pattern is in Hebrew letters (SimpleDateFormat's fDateOverride), for y and Y alike;
// "y=hebr" and the locale's keyword nu=hebr keep it. The expected texts are ICU4C's, for he@calendar=hebrew at
// 2025-11-29 UTC (Hebrew year 5786).

import Testing
import DatePatterns
import TestSupport

@Suite struct HebrewYearTests {
    let seconds = 1_764_374_400.0

    func text(_ pattern: String, _ numbering: String?, _ locale: String = "he") throws -> String {
        let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "hebrew", among: allCalendars,
                                                               inLocaleIdentifier: locale, numbering: numbering))
        return formatter.format(secondsSince1970: seconds, offsetFromUTC: 0)
    }

    @Test func wholePattern() throws {
        for pattern in ["y", "Y", "yy", "YY"] { #expect(try text(pattern, "hebr") == "תשפ״ו") }
        #expect(try text("d MMMM y", "hebr") == "ט׳ כסלו תשפ״ו")
    }

    @Test func oneField() throws {
        #expect(try text("y", "y=hebr") == "ה׳תשפ״ו")
        #expect(try text("yy", "y=hebr") == "ה׳תשפ״ו")
        #expect(try text("Y", "Y=hebr") == "ה׳תשפ״ו")
        #expect(try text("Y", "y=hebr") == "5786")
        #expect(try text("d MMMM y", "y=hebr") == "9 כסלו ה׳תשפ״ו")
        #expect(try text("d MMMM y", "d=hebr;y=hebr") == "ט׳ כסלו ה׳תשפ״ו")
    }

    @Test func localeKeyword() throws {
        for pattern in ["y", "Y", "yy", "YYYY"] { #expect(try text(pattern, nil, "he-u-nu-hebr") == "ה׳תשפ״ו") }
    }
}
