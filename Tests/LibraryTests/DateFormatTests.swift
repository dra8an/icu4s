// Date formatting: the calendar, the pattern engine, and the formatter against samples of ICU4C.

import Foundation
import Testing
@testable import Core
@testable import DatePatterns
import DataKit
import TestSupport
@testable import NumberingSystems

/// Seconds from 1 January 1970 UTC of a date of the Gregorian calendar, for any year.
func seconds(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Double {
    let y = month <= 2 ? year - 1 : year
    let era = (y >= 0 ? y : y - 399) / 400
    let yearOfEra = y - era * 400
    let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
    let days = era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear - 719_468
    return Double(days * 86_400 + hour * 3600 + minute * 60 + second)
}

@Suite struct GregorianCalendarTests {
    func fields(_ value: Double, offset: Int = 0) -> DateFields { GregorianCalendar.fields(secondsSince1970: value, offset: offset) }

    @Test func knownDates() {
        let epoch = fields(0)
        #expect(epoch.year == 1970 && epoch.month == 1 && epoch.day == 1 && epoch.weekday == 4 && epoch.dayOfYear == 1 && epoch.era == 1)
        let leap = fields(seconds(2024, 2, 29, 23, 59, 59))
        #expect(leap.month == 2 && leap.day == 29 && leap.dayOfYear == 60 && leap.hour == 23 && leap.minute == 59 && leap.second == 59)
        #expect(fields(seconds(2024, 12, 31)).dayOfYear == 366 && fields(seconds(2023, 12, 31)).dayOfYear == 365)
        #expect(fields(seconds(2024, 7, 14)).weekday == 0)   // a Sunday
        #expect(fields(seconds(1900, 3, 1)).dayOfYear == 60)  // 1900 is not a leap year
        #expect(fields(seconds(2000, 3, 1)).dayOfYear == 61)  // 2000 is
        #expect(fields(0.999).millisecond == 999 && fields(-0.001).year == 1969 && fields(-0.001).millisecond == 999)
    }

    @Test func offset() {
        let late = fields(seconds(2024, 12, 31, 23), offset: 2 * 3600)
        #expect(late.year == 2025 && late.month == 1 && late.day == 1 && late.hour == 1)
        let early = fields(seconds(2024, 1, 1, 2), offset: -5 * 3600)
        #expect(early.year == 2023 && early.month == 12 && early.day == 31 && early.hour == 21)
    }

    /// Before 15 October 1582 the calendar is the Julian calendar, as in ICU4C.
    @Test func theChangeOfCalendars() {
        let first = fields(seconds(1582, 10, 15))
        #expect(first.year == 1582 && first.month == 10 && first.day == 15 && first.weekday == 5)
        let before = fields(seconds(1582, 10, 15) - 1)
        #expect(before.year == 1582 && before.month == 10 && before.day == 4 && before.weekday == 4 && before.hour == 23)
        // The battle of Hastings: 14 October 1066 in the Julian calendar, a Saturday.
        let hastings = fields(seconds(1066, 10, 20))
        #expect(hastings.year == 1066 && hastings.month == 10 && hastings.day == 14 && hastings.weekday == 6)
        // The ides of March of 44 BC: the year 0 of astronomers is 1 BC.
        let ides = fields(seconds(-43, 3, 13))
        #expect(ides.era == 0 && ides.year == 44 && ides.extendedYear == -43 && ides.month == 3 && ides.day == 15)
        // The Julian year 1500 is a leap year.
        #expect(fields(seconds(1500, 3, 10)).month == 2 && fields(seconds(1500, 3, 10)).day == 29)
    }

    /// Every day of 800 years around the change: the day after the last day of a month is the first of the next.
    @Test func everyDayIsNext() {
        var previous = fields(seconds(1200, 1, 1))
        var day = seconds(1200, 1, 1) + 86_400
        while day < seconds(2000, 1, 1) {
            let now = fields(day)
            let jump = day == seconds(1582, 10, 15)
            if now.day != 1 { #expect(now.day == previous.day + (jump ? 11 : 1) && now.month == previous.month) }
            else { #expect(now.month == previous.month % 12 + 1 && previous.day >= 28) }
            #expect(now.weekday == (previous.weekday + 1) % 7)
            previous = now
            day += 86_400
        }
    }
}

// The library's PatternItem has no Equatable (overnight T22: a package type keeps its derived == in every date app).
extension PatternItem: Equatable {
    public static func == (a: PatternItem, b: PatternItem) -> Bool {
        switch (a, b) {
        case let (.literal(x), .literal(y)): return x == y
        case let (.field(x, m), .field(y, n)): return x == y && m == n
        default: return false
        }
    }
}

@Suite struct DatePatternTests {
    @Test func parts() {
        #expect(DatePattern.parse("EEEE, d. MMMM y") == [.field(69, 4), .literal(", "), .field(100, 1), .literal(". "), .field(77, 4), .literal(" "), .field(121, 1)])
        #expect(DatePattern.parse("h 'o''clock' a") == [.field(104, 1), .literal(" o'clock "), .field(97, 1)])
        #expect(DatePattern.parse("''yy") == [.literal("'"), .field(121, 2)])
        #expect(DatePattern.parse("'de' MMMM'de'") == [.literal("de "), .field(77, 4), .literal("de")])
        #expect(DatePattern.parse("") == [])
        #expect(DatePattern.parse("y年M月d日") == [.field(121, 1), .literal("年"), .field(77, 1), .literal("月"), .field(100, 1), .literal("日")])
    }

    @Test func dateAndTime() {
        #expect(DatePattern.combine(glue: "{1} 'um' {0}", date: "d. MMMM y", time: "HH:mm") == "d. MMMM y 'um' HH:mm")
        #expect(DatePattern.combine(glue: "{1}, {0}", date: "M/d/yy", time: "h:mm a") == "M/d/yy, h:mm a")
        #expect(DatePattern.combine(glue: "{0} {1}", date: "y", time: "H") == "H y")
        // As the simple formatter of ICU: the quoted braces come out with no quotes.
        #expect(DatePattern.combine(glue: "{1} '{'x'}' {0}", date: "y", time: "H") == "y {x} H")
    }

    @Test func localeKeywords() {
        let thai = LocaleKeywords("th-TH-u-ca-buddhist-nu-thai")
        #expect(thai.base == "th-TH" && thai["ca"] == "buddhist" && thai["nu"] == "thai")
        // ICU's form is not read (decision 214).
        let icu = LocaleKeywords("de_DE@calendar=gregorian;numbers=arab")
        #expect(icu["ca"] == nil && icu["nu"] == nil)
        #expect(LocaleKeywords("en-u-ca-gregory")["ca"] == "gregorian")
        let long = LocaleKeywords("en-u-ca-islamic-umalqura-hc-h23")
        #expect(long["ca"] == "islamic-umalqura" && long["hc"] == "h23")
        let privateUse = LocaleKeywords("ja-JP-x-private-u-nu-thai")
        #expect(privateUse.base == "ja-JP" && privateUse["nu"] == nil)
        let attribute = LocaleKeywords("en-US-POSIX-u-attr-nu-latn")
        #expect(attribute.base == "en-US-POSIX" && attribute["nu"] == "latn")
        #expect(canonicalLocale("th-th-u-ca-buddhist") == "th-TH" && canonicalLocale("en-u-hc-h23") == "en" && canonicalLocale("th_TH") != "th-TH")
    }

    /// The keyword fw: the first day of the week changes the week fields; the days of the first week stay
    /// (values of ICU4C 80, the comparison in Scripts/verify-icu4c.sh dates).
    @Test func firstDayKeyword() throws {
        func text(_ locale: String, _ seconds: Double) throws -> String {
            try #require(full.dateFormat.formatter(pattern: "Y w W e c F D u EEEE", calendarIdentifier: "gregorian", among: allCalendars,
                                                   inLocaleIdentifier: locale)).format(secondsSince1970: seconds)
        }
        #expect(try text("de-u-fw-sun", 1_608_897_600) == "2020 52 4 6 6 4 360 2020 Freitag")
        #expect(try text("de-u-fw-sun", 1_691_564_400) == "2023 32 2 4 4 2 221 2023 Mittwoch")
        #expect(try text("en-u-fw-mon", 1_451_044_800) == "2015 52 4 5 5 4 359 2015 Friday")
        #expect(try text("af-u-fw-mon", -12_244_046_400) == "1581 52 4 5 5 4 356 1581 Vrydag")
    }

    /// The week of an identifier with no region that the data does not have: that of its likely region, as ICU4C's
    /// addLikelySubtags gives it (overnight T5; values of ICU4C 80's SimpleDateFormat, 2024-01-05 09:07:03 UTC).
    @Test func weekOfTheLikelyRegion() throws {
        func fields(_ locale: String) throws -> String {
            try #require(full.dateFormat.formatter(pattern: "Y w W e c F D u", calendarIdentifier: "gregorian", among: allCalendars,
                                                   inLocaleIdentifier: locale)).format(secondsSince1970: 1_704_445_623)
        }
        let cases = ["dv": "2024 2 2 1 1 1 5 2024", "und-Thaa": "2024 2 2 1 1 1 5 2024", "und-Hira": "2024 1 1 6 6 1 5 2024",
                     "en-Shaw": "2024 1 1 5 5 1 5 2024", "und-Latn": "2024 1 1 6 6 1 5 2024",
                     // Root with a keyword: ICU4C reads it as an empty language, en-Latn-US. A language CLDR does not know: the world.
                     "und-u-rg-zzzzzz": "2024 1 1 6 6 1 5 2024", "zz": "2024 1 1 5 5 1 5 2024"]
        for (identifier, expected) in cases { #expect(try fields(identifier) == expected, "\(identifier)") }
    }

    /// The calendar that an identifier asks for (values of ICU4C 80; all identifiers in Scripts/verify-icu4c.sh dates).
    @Test func calendarOfLocale() {
        let cases = ["en-u-ca-xyz": "gregorian", "en-u-ca-ethioaa": "ethiopic-amete-alem", "fa": "persian", "fa-u-ca-japanese": "japanese",
                     "fa-AF": "persian", "lrc-IQ": "gregorian", "ps-PK": "gregorian", "shn-TH": "buddhist", "th": "buddhist",
                     "th-u-ca-gregory": "gregorian", "und": "gregorian", "uz-Arab": "persian",
                     // The keyword rg: the region's calendar; an invalid region changes nothing.
                     "de-u-rg-irzzzz": "persian", "en-u-rg-thzzzz": "buddhist", "fa-u-rg-uszzzz": "gregorian", "th-u-rg-zzzzzz": "buddhist"]
        for (identifier, calendar) in cases {
            #expect(full.dateFormat.calendarIdentifier(ofLocaleIdentifier: identifier) == calendar, "\(identifier)")
        }
    }

    @Test func digits() {
        #expect(Digits.latin.text(7, minimum: 2) == "07" && Digits.latin.text(2024) == "2024" && Digits.latin.text(0) == "0")
        // ICU4C's rules %roman-upper and %roman-lower (data/rbnf/root.txt).
        #expect(Digits.roman(1994) == "MCMXCIV" && Digits.roman(4) == "IV" && Digits.roman(0) == "N")
        #expect(Digits.roman(4000) == "M\u{2181}" && Digits.roman(5772) == "\u{2181}DCCLXXII" && Digits.roman(399_999) == "\u{2188}\u{2188}\u{2188}\u{2182}\u{2188}M\u{2182}CMXCIX")
        #expect(Digits.roman(400_000) == "400,000" && Digits.roman(4000, lower: true) == "mmmm" && Digits.roman(5000, lower: true) == "5,000")
        #expect(Digits(system: "romanlow", digits: nil).text(12) == "xii")
    }
}

@Suite struct DateFormatterTests {
    func formatter(_ date: DateStyle?, _ time: DateStyle?, _ locale: String) throws -> DatePatternFormatter {
        try #require(full.dateFormat.formatter(date: date, time: time, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
    }

    @Test func someDates() throws {
        let when = seconds(2024, 1, 5, 9, 7, 3)
        #expect(try formatter(.full, nil, "de").format(secondsSince1970: when) == "Freitag, 5. Januar 2024")
        #expect(try formatter(.short, .short, "de").format(secondsSince1970: when) == "05.01.24, 09:07")
        #expect(try formatter(.long, .medium, "de").pattern == "d. MMMM y 'um' HH:mm:ss")
        #expect(try formatter(.medium, nil, "en").format(secondsSince1970: when) == "Jan 5, 2024")
        #expect(try formatter(nil, .short, "en").format(secondsSince1970: when) == "9:07\u{202F}AM")
        #expect(try formatter(.full, nil, "ja").format(secondsSince1970: when) == "2024年1月5日金曜日")
        // The digits of the locale.
        let arabic = try formatter(.short, nil, "ar-EG")
        #expect(arabic.numberingSystem == "arab" && arabic.format(secondsSince1970: when) == "٥\u{200F}/١\u{200F}/٢٠٢٤")
        // The month of a short Hawaiian date is in roman numerals.
        #expect(try formatter(.short, nil, "haw").format(secondsSince1970: when) == "5/i/24")
        // The offset from UTC.
        #expect(try formatter(.short, .short, "de").format(secondsSince1970: seconds(2024, 12, 31, 23, 30), offsetFromUTC: 3600) == "01.01.25, 00:30")
    }

    @Test func aPattern() throws {
        let english = try #require(full.dateFormat.formatter(pattern: "G yy yyyy MMMMM LLL d dd D E EEEE EEEEE EEEEEE ccc Q QQQ QQQQ a aaaaa h hh H K k m s SSS SSSSS A 'at' ''", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(english.format(secondsSince1970: seconds(2024, 2, 9, 0, 5, 7) + 0.25) == "AD 24 2024 F Feb 9 09 40 Fri Friday F Fr Fri 1 Q1 1st quarter AM a 12 12 0 0 24 5 7 250 25000 307250 at '")
        #expect(english.unsupportedFields.isEmpty)
        // The name of a year in a cycle: a calendar with no such names has the year, as ICU4C does.
        let cyclic = try #require(full.dateFormat.formatter(pattern: "H U", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(cyclic.unsupportedFields.isEmpty && cyclic.format(secondsSince1970: 0) == "0 1970")
        // A letter with no code: it writes nothing, and the formatter says so (ICU4C writes nothing too).
        let other = try #require(full.dateFormat.formatter(pattern: "H J", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(other.unsupportedFields == ["J"] && other.format(secondsSince1970: 0) == "0 ")
        // Found by the date monkey (2026-11-25), each as ICU4C writes it: g is the Julian day; 6 letters and more of
        // G and a are abbreviated, of M the number with that many digits (in the Hebrew calendar ICU4C's index of the
        // month: Adar in a common year is 7); the dangi calendar has the Gregorian names of the days ("2nd").
        let julian = try #require(full.dateFormat.formatter(pattern: "g gggggggg GGGGGG aaaaaa MMMMMM", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(julian.unsupportedFields.isEmpty && julian.format(secondsSince1970: 1_700_000_000) == "2460263 02460263 AD PM 000011")
        let hebrew = try #require(full.dateFormat.formatter(pattern: "MMMMMM", calendarIdentifier: "hebrew", among: allCalendars, inLocaleIdentifier: "de"))
        #expect(hebrew.format(secondsSince1970: -12_900_171_379) == "000007")
        let dangi = try #require(full.dateFormat.formatter(pattern: "ddd", calendarIdentifier: "dangi", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(dangi.format(secondsSince1970: 1_700_000_000) == "2nd")
        // A Chinese cycle before the first has the minus sign of the locale (ICU4C 80: "\u{200E}-451" in Arabic).
        let cycle = try #require(full.dateFormat.formatter(pattern: "G", calendarIdentifier: "chinese", among: allCalendars, inLocaleIdentifier: "ar"))
        #expect(cycle.format(secondsSince1970: -1e12).unicodeScalars.elementsEqual("\u{200E}-451".unicodeScalars))
        // "YY" of a year of the week below 0 keeps its sign, as "yy" does (ICU4C: -1 is "-01").
        let weekYear = try #require(full.dateFormat.formatter(pattern: "YY|yy", calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(weekYear.format(secondsSince1970: -62_198_755_200) == "-01|02" && weekYear.format(secondsSince1970: -64_000_000_000) == "-59|60")
    }

    /// The pattern letters b (noon) and B (the day period of the hour, by the rule of the locale).
    @Test func dayPeriods() {
        func text(_ pattern: String, _ locale: String, _ hour: Int, _ minute: Int = 0) -> String {
            full.dateFormat.formatter(pattern: pattern, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale)!.format(secondsSince1970: seconds(2024, 1, 5, hour, minute))
        }
        #expect(text("h:mm b", "en", 12) == "12:00 noon" && text("h:mm b", "en", 12, 30) == "12:30 PM" && text("h:mm b", "en", 0) == "12:00 AM")
        // With no minutes in the pattern, 12:30 is shown as 12, so it is "noon".
        #expect(text("h b", "en", 12, 30) == "12 noon")
        // English: morning to 12, afternoon to 18, evening to 21, then night. "Midnight" is not written, as in ICU4C.
        #expect(text("h:mm B", "en", 3) == "3:00 in the morning" && text("h:mm B", "en", 9) == "9:00 in the morning" && text("h:mm B", "en", 12) == "12:00 noon")
        #expect(text("h:mm B", "en", 15) == "3:00 in the afternoon" && text("h:mm B", "en", 19) == "7:00 in the evening" && text("h:mm B", "en", 0) == "12:00 in the morning")
        #expect(text("h:mm B", "en", 22) == "10:00 at night" && text("h:mm B", "en", 12, 1) == "12:01 in the afternoon")
        #expect(text("Bh:mm", "zh-Hant", 3) == "凌晨3:00" && text("Bh:mm", "zh-Hant", 14) == "下午2:00")
        // A locale with no rule: am and pm.
        #expect(text("h B", "haw", 15) == "3 PM")
    }

    @Test func aCalendarThatIsNotThere() {
        #expect(full.dateFormat.formatter(date: .full, calendarIdentifier: "martian", among: allCalendars, inLocaleIdentifier: "ja") == nil)
    }

    /// The calendars that ICU4C builds on its Gregorian calendar.
    @Test func gregorianBasedCalendars() throws {
        func text(_ calendar: String, _ locale: String, _ style: DateStyle, _ when: Double) throws -> String {
            try #require(full.dateFormat.formatter(date: style, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)).format(secondsSince1970: when)
        }
        let day = seconds(2024, 1, 5)
        #expect(try text("buddhist", "th", .long, day) == "5 มกราคม 2567")
        #expect(try text("buddhist", "en", .medium, day) == "Jan 5, 2567 BE")
        #expect(try text("roc", "zh-Hant", .long, day) == "民國113年1月5日")
        #expect(try text("roc", "en", .medium, seconds(1911, 12, 31)) == "Dec 31, 1 B.R.O.C.")
        #expect(try text("iso8601", "en", .short, day) == "2024-01-05")
        // The Japanese calendar: the first year of an era is written with the sign for "origin" in Japanese.
        #expect(try text("japanese", "ja", .long, seconds(2019, 5, 1)) == "令和元年5月1日")
        #expect(try text("japanese", "ja", .long, seconds(2019, 4, 30)) == "平成31年4月30日")
        #expect(try text("japanese", "ja", .short, day) == "R6/1/5")
        #expect(try text("japanese", "en", .medium, seconds(1989, 1, 7)) == "Jan 7, 64 Shōwa")
        // Before the era Meiji, the Japanese calendar has the eras of the Gregorian calendar.
        #expect(try text("japanese", "en", .medium, seconds(1868, 1, 1)) == "Jan 1, 1868 AD")
        let japanese = allCalendars.first { String(cString: $0.identifier) == "japanese" }!
        #expect(japanese.fields(secondsSince1970: seconds(1868, 10, 23), offset: 0)?.era == 232)
        #expect(japanese.fields(secondsSince1970: seconds(1868, 10, 22), offset: 0)?.era == 1)
    }

    /// The calendars of the calendar modules.
    @Test func otherCalendars() throws {
        func text(_ calendar: String, _ locale: String, _ style: DateStyle, _ when: Double) throws -> String {
            try #require(full.dateFormat.formatter(date: style, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)).format(secondsSince1970: when)
        }
        // The expected texts are what ICU4C 80 gives.
        let day = seconds(2024, 1, 5)
        #expect(try text("hebrew", "en", .long, day) == "24 Tevet 5784")
        // In Hebrew the day and the year are in Hebrew letters, and the year is without its 5000.
        #expect(try text("hebrew", "he", .long, day) == "כ״ד בטבת תשפ״ד")
        // 5784 is a leap year: it has Adar I, and its Adar is "Adar II". 5783 is not: its Adar is "Adar".
        #expect(try text("hebrew", "en", .long, seconds(2024, 2, 15)) == "6 Adar I 5784")
        #expect(try text("hebrew", "en", .long, seconds(2024, 3, 15)) == "5 Adar II 5784")
        #expect(try text("hebrew", "he", .long, seconds(2024, 3, 15)) == "ה׳ באדר ב׳ תשפ״ד")
        #expect(try text("hebrew", "en", .long, seconds(2023, 3, 1)) == "8 Adar 5783")
        #expect(try text("islamic-civil", "en", .long, day) == "Jumada II 23, 1445 AH")
        #expect(try text("islamic-umalqura", "ar", .long, seconds(2023, 3, 1)) == "9 شعبان 1444 هـ")
        #expect(try text("persian", "fa", .long, day) == "۱۵ دی ۱۴۰۲")
        #expect(try text("coptic", "en", .long, day) == "Kiahk 26, 1740 AM")
        #expect(try text("ethiopic", "am", .long, day) == "26 ታኅሣሥ 2016 AM")
        #expect(try text("ethiopic-amete-alem", "en", .medium, day) == "Tahsas 26, 7516 AA")
        #expect(try text("indian", "en", .long, day) == "Pausa 15, 1945 Śaka")
        #expect(Digits.hebrew(15) == "ט״ו" && Digits.hebrew(16) == "ט״ז" && Digits.hebrew(5) == "ה׳" && Digits.hebrew(784) == "תשפ״ד")
        // The last of more letters has its final form. The thousands come first, with a geresh.
        #expect(Digits.hebrew(780) == "תש״ף" && Digits.hebrew(20) == "כ׳" && Digits.hebrew(4827) == "ד׳תתכ״ז" && Digits.hebrew(13760) == "י״ג׳תש״ס")
        // A year below 1 has the minus sign of the locale; in Arabic that sign has a mark for the direction.
        #expect(try text("persian", "ar", .long, seconds(-43, 3, 13)) == "22 اسفندار \u{200E}-665 ه\u{200D}.ش")
        #expect(try text("indian", "de", .short, seconds(-43, 3, 13)) == "22.12.-22 Śaka")
    }

    /// The week fields, as ICU4C 80 gives them: the pattern "Y w W e c F D u" at the starts and ends of 12 years,
    /// in the Gregorian calendar (the week rule of the locale) and the ISO 8601 calendar (Monday, 4 days).
    @Test func weeksAgainstICU4C() throws {
        var same = 0, different: [String] = []
        var cache: [String: DatePatternFormatter] = [:]
        for line in golden("weeks-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let key = "\(fields[0]) \(fields[1])"
            if cache[key] == nil {
                cache[key] = try #require(full.dateFormat.formatter(pattern: String(fields[2]), calendarIdentifier: String(fields[1]), among: allCalendars, inLocaleIdentifier: String(fields[0])))
            }
            if cache[key]!.format(secondsSince1970: Double(fields[3])!) == fields[4] { same += 1 } else { different.append(String(line)) }
        }
        #expect(same > 5000)
        #expect(different.isEmpty, "\(different.prefix(3))")
    }

    @Test func weeks() throws {
        func text(_ locale: String, _ calendar: String, _ when: Double) throws -> String {
            try #require(full.dateFormat.formatter(pattern: "Y-'W'ww-e", calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)).format(secondsSince1970: when)
        }
        // 29 December 2024 is a Sunday. In the United States the week starts on Sunday and the first week of a year
        // can have 1 day: it is the first day of week 1 of 2025. In Germany (Monday, 4 days) it is the last day of week 52.
        #expect(try text("en", "gregorian", seconds(2024, 12, 29)) == "2025-W01-1")
        #expect(try text("de", "gregorian", seconds(2024, 12, 29)) == "2024-W52-7")
        // 1 January 2021 is a Friday: in Germany it is in week 53 of 2020.
        #expect(try text("de", "gregorian", seconds(2021, 1, 1)) == "2020-W53-5")
        // The ISO 8601 calendar has its own rule in every locale.
        #expect(try text("en", "iso8601", seconds(2024, 12, 29)) == "2024-W52-7")
    }

    /// The date styles of the other calendars, as ICU4C 80 formats them for the sample locales.
    @Test func otherCalendarsAgainstICU4C() throws {
        var same = 0, different: [String: Int] = [:]
        var cache: [String: DatePatternFormatter] = [:]
        for line in golden("format-calendars-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let key = "\(fields[0]) \(fields[1]) \(fields[2])"
            if cache[key] == nil {
                let style = DateStyle(rawValue: Int(fields[2].dropFirst())!)!
                cache[key] = try #require(full.dateFormat.formatter(date: style, calendarIdentifier: String(fields[1]), among: allCalendars, inLocaleIdentifier: String(fields[0])))
            }
            if cache[key]!.format(secondsSince1970: Double(fields[3])!) == fields[4] { same += 1 } else { different["\(fields[0]) \(fields[1])", default: 0] += 1 }
        }
        #expect(same > 20_000)
        #expect(different.isEmpty, "\(different)")
    }

    /// What ICU4C 80 formats for the sample locales: 4 date styles, medium and short time, and each pair,
    /// 16 points in time from 44 BC to the year 10000, in UTC.
    @Test func againstICU4C() throws {
        var same = 0, different: [String: Int] = [:]
        var cache: [String: DatePatternFormatter] = [:]
        for line in golden("format-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let locale = String(fields[0]), styles = String(fields[2])
            let key = locale + " " + styles
            if cache[key] == nil {
                let numbers = styles.split(whereSeparator: { $0 == "d" || $0 == "t" }).map { DateStyle(rawValue: Int($0)!)! }
                let date = styles.hasPrefix("d") ? numbers.first : nil
                let time = styles.contains("t") ? numbers.last : nil
                cache[key] = try formatter(date, time, locale)
            }
            if cache[key]!.format(secondsSince1970: Double(fields[3])!) == fields[4] { same += 1 } else { different[locale, default: 0] += 1 }
        }
        #expect(same > 6000)
        // fr-ML was a known difference until decision 96 (the joining pattern of a short date and a time).
        #expect(different == [:])
    }

    /// The keywords nu and hc (Tests/Golden/format-keywords-icu4c.txt: the identifiers of Verification/keyword-identifiers.txt,
    /// the styles of againstICU4C, 2 points in time, UTC): the digits of the keyword, and the numbering of single
    /// fields that the pattern names stays; the time styles of a locale with hc come from the pattern generator.
    @Test func keywordsAgainstICU4C() throws {
        var count = 0, different: [String] = []
        for line in golden("format-keywords-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let numbers = fields[2].split(whereSeparator: { $0 == "d" || $0 == "t" }).map { DateStyle(rawValue: Int($0)!)! }
            let formatter = try formatter(fields[2].hasPrefix("d") ? numbers.first : nil, fields[2].contains("t") ? numbers.last : nil, LocaleForm.bcp47(fields[0]))
            if formatter.format(secondsSince1970: Double(fields[3])!) != fields[4] { different.append("\(fields[0]) \(fields[2]) \(fields[3])") }
            count += 1
        }
        #expect(different.isEmpty, "\(different.prefix(5))")
        #expect(count == 448)
    }
}

@Suite struct IslamicByMoonTests {
    /// The calendars "islamic" and "islamic-rgsa": ICU4C 80 for 3,199 days from the year 601 to 3010
    /// (the era, the year, the month, the day, the day of the year, the related year, the weeks).
    @Test func againstICU4C() throws {
        let pattern = "G y-M-d D r Y w W"
        for calendar in ["islamic", "islamic-rgsa"] {
            let formatter = try #require(full.dateFormat.formatter(pattern: pattern, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: "en"))
            #expect(formatter.unsupportedFields.isEmpty)
            var same = 0, different = 0
            for line in golden("islamic-days-icu4c.txt") {
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
                if formatter.format(secondsSince1970: Double(fields[3])!) == fields[4] { same += 1 } else { different += 1 }
            }
            #expect(same == 3199 && different == 0, "\(calendar)")
        }
    }

    @Test func someDates() throws {
        let formatter = try #require(full.dateFormat.formatter(date: .long, calendarIdentifier: "islamic", among: allCalendars, inLocaleIdentifier: "en"))
        // The values are those of ICU4C 80.
        #expect(formatter.format(secondsSince1970: seconds(2024, 1, 5)) == "Jumada II 24, 1445 AH")
        #expect(formatter.format(secondsSince1970: seconds(2024, 3, 11)) == "Ramadan 1, 1445 AH")
    }
}

@Suite struct ChineseCalendarTests {
    /// The calendars "chinese" and "dangi": ICU4C 80 for each 30th day from the year 601 to 3010 and for 150 days in
    /// leap months (the cycle, the year, the month with the leap pattern, the day, the name of the year, the weeks).
    @Test func againstICU4C() throws {
        for calendar in ["chinese", "dangi"] {
            var formatter: DatePatternFormatter?
            var same = 0, different = 0
            for line in golden("\(calendar)-days-icu4c.txt") {
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
                if formatter == nil {
                    formatter = try #require(full.dateFormat.formatter(pattern: String(fields[2]), calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: "en"))
                }
                if formatter!.format(secondsSince1970: Double(fields[3])!) == fields[4] { same += 1 } else { different += 1 }
            }
            #expect(formatter?.unsupportedFields.isEmpty == true)
            #expect(same > 3300 && different == 0, "\(calendar): \(same) the same, \(different) different")
        }
    }

    /// The values are those of ICU4C 80.
    @Test func someDates() throws {
        func text(_ calendar: String, _ locale: String, _ style: DateStyle, _ when: Double) throws -> String {
            try #require(full.dateFormat.formatter(date: style, calendarIdentifier: calendar, among: allCalendars, inLocaleIdentifier: locale)).format(secondsSince1970: when)
        }
        let winter = 1_704_412_800.0, summer = 1_721_000_000.0, leap = 1_680_000_000.0
        // The related year, the name of the year, the name of the month, the day in Chinese numerals.
        #expect(try text("chinese", "zh", .full, winter) == "2023癸卯年十一月廿四星期五")
        #expect(try text("chinese", "zh", .long, summer) == "2024甲辰年六月初九")
        #expect(try text("chinese", "zh", .short, winter) == "2023/11/24")
        #expect(try text("chinese", "zh-Hant", .long, winter) == "2023癸卯年冬月廿四")
        // A leap month: the second month of 2023 came twice.
        #expect(try text("chinese", "zh", .long, leap) == "2023癸卯年闰二月初七")
        #expect(try text("chinese", "en", .full, winter) == "Friday, Eleventh Month 24, 2023(gui-mao)")
        #expect(try text("chinese", "en", .medium, summer) == "Mo6 9, 2024")
        #expect(try text("chinese", "ja", .full, winter) == "癸卯年十一月二四日金曜日")
        // The year of the cycle of 60 years.
        #expect(try text("chinese", "ko", .medium, summer) == "41. 6. 9.")
        #expect(try text("dangi", "ko", .full, winter) == "계묘년 11월 24일 금요일")
    }

    @Test func theDaysOfAMonthInChinese() {
        #expect([1, 10, 11, 20, 21, 29, 30, 31].map { Digits.chineseDay($0)! } == ["初一", "初十", "十一", "二十", "廿一", "廿九", "三十", "卅一"])
        #expect(Digits.chineseDay(0) == "〇" && Digits.chineseDay(45) == "卌五" && Digits.chineseDay(57) == "五十七" && Digits.chineseDay(100) == nil)
    }
}

/// Found by a calendar monkey (2026-11-25: 10,000 random days from 1600 to 2400 in 18 calendars against ICU4C): the
/// Hebrew calendar began 106 of the years 1 to 20,000 a day late (the engine from swift-foundation let Lo ADU's
/// postponement chain into Betutakpat). The last and first days of 5806/5807 (2046) and 5461/5462 (1701), ICU4C 80's text.
@Suite struct HebrewYearStarts {
    @Test func yearsThatBeganADayLate() throws {
        let f = try #require(full.dateFormat.formatter(pattern: "y-MM-dd D", calendarIdentifier: "hebrew", among: allCalendars, inLocaleIdentifier: "en"))
        #expect(f.format(secondsSince1970: 2_421_921_600) == "5806-13-29 384")
        #expect(f.format(secondsSince1970: 2_422_008_000) == "5807-01-01 1")
        #expect(f.format(secondsSince1970: -8_465_083_200) == "5461-13-29 384")
        #expect(f.format(secondsSince1970: -8_464_996_800) == "5462-01-01 1")
    }
}

/// Found by the date monkey with another seed (2026-11-25): a number field has at most 10 digits, as ICU4C's
/// SimpleDateFormat (its maxIntCount), also the zeros after the milliseconds. ICU4C 80's texts.
@Suite struct DateNumberFieldWidth {
    @Test func tenDigitsAtMost() throws {
        let f = try #require(full.dateFormat.formatter(pattern: "AAAAAAAAAAAAAAA|SSSSSSSSSSSSSSS|yyyyyyyyyyyyyyyy|MMMMMMMMMMMM", calendarIdentifier: "gregorian",
                                                       among: allCalendars, inLocaleIdentifier: "en"))
        #expect(f.format(secondsSince1970: 1_700_000_000) == "0080000000|0000000000000|0000002023|0000000011")
    }

    /// A leap month of the Chinese calendar with 6 letters M or more is a number with the locale's pattern for a number
    /// ("{0}bis"), not its narrow one ("{0}b"): found with MONKEY_SEED=10. ICU4C 80's texts.
    @Test func leapMonthAsANumber() throws {
        let f = try #require(full.dateFormat.formatter(pattern: "MMMMMMM|LLLLLL|MM|MMMMM", calendarIdentifier: "chinese",
                                                       among: allCalendars, inLocaleIdentifier: "en"))
        #expect(f.format(secondsSince1970: -9_893_067_529) == "0000005bis|000005bis|05bis|5b")
    }
}
