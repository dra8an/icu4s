// Tests of the module MessageFormats (decision 139): ICU4C's output for the cases of Verification/messageformat-cases.txt
// in 4 locales (Tests/Golden/messageformat-icu4c.txt, written by Scripts/verify-icu4c.sh messageformat), and the tests of
// ICU4C's tmsgfmt.cpp, each with ICU4C's name and expected values (the parts about ICU4C's object API left out). Every
// case of the golden file in every locale is compared with ICU4C by Scripts/verify-icu4c.sh messageformat.

import Foundation
import Testing
import Core
import MessageFormats
import TestSupport

private func run(_ fields: [String], _ locale: String) -> String {
    var positional: [MessageArgument] = [], named: [String: MessageArgument] = [:]
    for var token in fields.dropFirst() {
        var name: String? = nil
        if let eq = token.firstIndex(of: "="), let colon = token.firstIndex(of: ":"), eq < colon {
            name = String(token[..<eq])
            token = String(token[token.index(after: eq)...])
        }
        let value = String(token.dropFirst(2))
        let argument: MessageArgument
        switch token.first {
        case "s": argument = .string(value)
        case "d": argument = .double(Double(value)!)
        case "i": argument = .int(Int(value)!)
        default: argument = .date(secondsSince1970: Double(value)!)
        }
        if let name { named[name] = argument } else { positional.append(argument) }
    }
    do {
        let format = try full.messageFormatData.messageFormat(fields[0], inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0)
        return named.isEmpty ? try format.format(positional) : try format.format(named: named)
    } catch {
        return "ERROR"
    }
}

@Suite struct MessageFormatTest {
    @Test func goldenOfICU4C() throws {
        let cases = try String(contentsOfFile: LoadedData.checkout + "/Verification/messageformat-cases.txt", encoding: .utf8).split(separator: "\n")
            .filter { !$0.hasPrefix("#") }.map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        var same = 0, wrong: [String] = []
        for line in golden("messageformat-icu4c.txt") {
            let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            let ours = run(cases[Int(parts[1])! - 1], parts[0])
            if ours.unicodeScalars.elementsEqual(parts[2].unicodeScalars) { same += 1 } else { wrong.append("\(parts[0]) \(parts[1]): \(ours) / \(parts[2])") }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(same == 424)
    }

    /// Dates in a time zone with summer time (decision 157): ICU4C's results in America/Los_Angeles (Scripts/verify-icu4c.sh
    /// messageformat, the zone passes): 2023-11-14 22:13 UTC is 2:13 PM (UTC-8), 2023-07-22 04:26 UTC 9:26 PM of the day
    /// before (UTC-7). With only an offset, one of the 2 is wrong.
    @Test func timeZone() throws {
        let data = full.messageFormatData
        let zone = try #require(full.timeZones.zone(identifier: "America/Los_Angeles"))
        let format = try data.messageFormat("{0, time, short}", inLocaleIdentifier: "en", calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0, timeZone: zone)
        #expect(try format.format([.date(secondsSince1970: 1_700_000_000)]) == "2:13\u{202F}PM")
        #expect(try format.format([.date(secondsSince1970: 1_690_000_000)]) == "9:26\u{202F}PM")
        let both = try data.messageFormat("{0, date, short} {0, time, medium}", inLocaleIdentifier: "en", calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0, timeZone: zone)
        #expect(try both.format([.date(secondsSince1970: 1_690_000_000)]) == "7/21/23 9:26:40\u{202F}PM")
        // A fixed offset of -8 hours is right in winter only.
        let fixed = try data.messageFormat("{0, time, short}", inLocaleIdentifier: "en", calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: -8 * 3600, timeZone: nil)
        #expect(try fixed.format([.date(secondsSince1970: 1_690_000_000)]) == "8:26\u{202F}PM")
    }

    @Test func TestPattern() throws {
        let format = try full.messageFormatData.messageFormat("There {0,choice,0#are no files|1#is one file|1<are {0,number,integer} files}.", inLocaleIdentifier: "en",
                                                              calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0)
        #expect(try format.format([.double(0)]) == "There are no files.")
        #expect(try format.format([.double(1)]) == "There is one file.")
        #expect(try format.format([.double(1273)]) == "There are 1,273 files.")
        #expect(throws: MessageFormatError.self) { _ = try full.messageFormatData.messageFormat("{0, plural, one {a}}", inLocaleIdentifier: "en", calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0) }
    }
    // ---------------------------------------------------------------- tmsgfmt.cpp (fallback of the run, 2026-11-25)

    private func message(_ pattern: String, _ locale: String = "en") throws -> MessageFormat {
        try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0)
    }

    /// testBug1 checks ChoiceFormat alone, which icu4s does not have; the same limits in a choice argument.
    @Test func testBug1() throws {
        let format = try message("{0,choice,0.0#0.0<=Arg<1.0|1.0#1.0<=Arg<2.0|2.0#2.0<-Arg}")
        #expect(try format.format([.int(1)]) == "1.0<=Arg<2.0")
    }

    /// A plural chooses its case on the number as the "other" case's number argument formats it, scale included (found by
    /// the message monkey, 2026-11-25; ICU4C's results): 0.02 as a percentage is 2% ("two"), 1.5 is 150% ("other").
    @Test func pluralSelectionOnScaledNumber() throws {
        let format = try message("{0,selectordinal,two{T} other{{0,number,percent}}}")
        #expect(try format.format([.double(0.02)]) == "T")
        #expect(try format.format([.double(1.5)]) == "150%")
        #expect(try message("{0,plural,one{T} other{{0,number,percent}}}").format([.double(0.01)]) == "T")
    }

    /// A date skeleton takes the patterns of the calendar that ICU4C's pattern generator uses: the one the identifier
    /// names, else the default of the locale's data ("ps": Persian), else the Gregorian ones, while the region's
    /// calendar formats the date (found by the message monkey in every identifier, 2026-11-25; ICU4C's results).
    @Test func dateSkeletonInTheRegionsCalendar() throws {
        #expect(try message("{0,date,::yMMMd}|{0,date,medium}", "az-IR").format([.date(secondsSince1970: 541_665_755)]) == "1365 Esfand 11|AP 1365 Esfand 11")
        #expect(try message("{0,date,::yMMMd}|{0,date,medium}", "ps").format([.date(secondsSince1970: 541_665_755)]).unicodeScalars.elementsEqual("AP ۱۳۶۵ کب ۱۱|AP ۱۳۶۵ کب ۱۱".unicodeScalars))
        #expect(try message("{0,date,::yMMMd}|{0,date,medium}", "uz-AF").format([.date(secondsSince1970: 541_665_755)]).unicodeScalars.elementsEqual("۱۳۶۵ Esfand ۱۱|AP ۱۳۶۵ Esfand ۱۱".unicodeScalars))
    }

    @Test func sample() throws {
        #expect(try message("There are {0} files on {1}").format([.string("abc"), .string("def")]) == "There are abc files on def")
    }

    @Test func testSimpleFormat() throws {
        let format = try message("The disk \"{1}\" contains {0} file(s).")
        #expect(try format.format([.int(0), .string("MyDisk")]) == "The disk \"MyDisk\" contains 0 file(s).")
        #expect(try format.format([.int(1), .string("MyDisk")]) == "The disk \"MyDisk\" contains 1 file(s).")
        #expect(try format.format([.int(12), .string("MyDisk")]) == "The disk \"MyDisk\" contains 12 file(s).")
    }

    @Test func testApostropheInPluralAndSelect() throws {
        let format = try message("abc_{0,plural,other{#'#'#'{'#''}}_def_{1,select,other{sel'}'ect''}}_xyz")
        #expect(try format.format([.int(3), .string("x")]) == "abc_3#3{3'_def_sel}ect'_xyz")
    }

    @Test func TestTrimArgumentName() throws {
        #expect(try message("a { 0 , number , '#,#'#.0 } z").format([.int(2)]) == "a  #,#2.0  z")
        #expect(try message("x { _oOo_ , number , integer } y").format(named: ["_oOo_": .int(3)]) == "x 3 y")
    }

    @Test func TestSelectOrdinal() throws {
        let format = try message("{0,plural,one{1 file}other{# files}}, {0,selectordinal,one{#st file}two{#nd file}few{#rd file}other{#th file}}")
        #expect(try format.format([.int(21)]) == "21 files, 21st file")
        #expect(try format.format([.int(2)]) == "2 files, 2nd file")
        #expect(try format.format([.int(1)]) == "1 file, 1st file")
        #expect(try format.format([.int(3)]) == "3 files, 3rd file")
    }

    @Test func TestDecimals() throws {
        let m = try message("{0,plural,one{one meter}other{# meters}}")
        #expect(try m.format([.int(1)]) == "one meter")
        #expect(try m.format([.double(1.5)]) == "1.5 meters")
        let m0 = try message("{0,plural,one{one meter}other{{0} meters}}")
        #expect(try m0.format([.int(1)]) == "one meter")
        #expect(try m0.format([.double(1.5)]) == "1.5 meters")
        let m1 = try message("{0,plural,offset:1 one{another meter}other{{0,number,00.#} meters}}")
        #expect(try m1.format([.int(1)]) == "01 meters")
        #expect(try m1.format([.int(2)]) == "another meter")
        #expect(try m1.format([.double(2.5)]) == "02.5 meters")
        let m2 = try message("{0,plural,offset:1 one{another meter}other{{0,number,0.0} meters}}")
        #expect(try m2.format([.int(1)]) == "1.0 meters")
        #expect(try m2.format([.int(2)]) == "2.0 meters")
        #expect(try m2.format([.double(2.5)]) == "2.5 meters")
    }

    @Test func TestArgIsPrefixOfAnother() throws {
        let mf1 = try message("{0,select,a{A}ab{AB}abc{ABC}other{?}}")
        #expect(try mf1.format([.string("a")]) == "A")
        #expect(try mf1.format([.string("ab")]) == "AB")
        #expect(try mf1.format([.string("abc")]) == "ABC")
        let named: [String: MessageArgument] = ["a": .string("A"), "aa": .string("AB"), "aaa": .string("ABC")]
        #expect(try message("{a} {aa} {aaa}").format(named: named) == "A AB ABC")
        #expect(try message("{aa} {aaa}").format(named: ["aa": .string("AB"), "aaa": .string("ABC")]) == "AB ABC")
    }

    @Test func testMsgFormatPlural() throws {
        let t1 = try message("{0, plural, one{C''est # fichier} other{Ce sont # fichiers}} dans la liste.", "fr")
        let t2 = try message("{argument, plural, one{C''est # fichier} other {Ce sont # fichiers}} dans la liste.", "fr")
        #expect(try t1.format([.int(0)]) == "C'est 0 fichier dans la liste.")
        #expect(try t2.format(named: ["argument": .int(0)]) == "C'est 0 fichier dans la liste.")
        let t3 = try message("There {0, plural, one{is # zavod}few{are {0, number,###.0} zavoda} other{are # zavodov}} in the directory.", "uk")
        let t4 = try message("There {argument, plural, one{is # zavod}few{are {argument, number,###.0} zavoda} other{are #zavodov}} in the directory.", "uk")
        #expect(try t3.format([.int(4)]) == "There are 4,0 zavoda in the directory.")
        #expect(try t4.format(named: ["argument": .int(4)]) == "There are 4,0 zavoda in the directory.")
        // Nested formats.
        let t5 = try message("{0, plural, one {{0, number,C''est #,##0.0# fichier}} other {Ce sont # fichiers}} dans la liste.", "fr")
        #expect(try t5.format([.int(0)]) == "C'est 0,0 fichier dans la liste.")
    }

    @Test func testMsgFormatSelect() throws {
        func check(_ pattern: String, _ locale: String, _ cases: [([MessageArgument], String)]) throws {
            let format = try message(pattern, locale)
            for (arguments, expected) in cases {
                let made = try format.format(arguments)
                #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(pattern): \(made)")
            }
        }
        func s(_ text: String) -> MessageArgument { .string(text) }
        try check("{0} est {1, select, female {all\u{E9}e} other {all\u{E9}}} \u{E0} Paris.", "fr", [
            ([s("Kirti"), s("female")], "Kirti est all\u{E9}e \u{E0} Paris."),
            ([s("Victor"), s("other")], "Victor est all\u{E9} \u{E0} Paris."),
            ([s("Ash"), s("unknown")], "Ash est all\u{E9} \u{E0} Paris.")])
        try check("{0} est {1, select, female {all\u{E9}e c''est} other {all\u{E9} c''est}} \u{E0} Paris.", "fr", [
            ([s("Kirti"), s("female")], "Kirti est all\u{E9}e c'est \u{E0} Paris."),
            ([s("Victor"), s("other")], "Victor est all\u{E9} c'est \u{E0} Paris."),
            ([s("Ash"), s("male")], "Ash est all\u{E9} c'est \u{E0} Paris.")])
        try check("{0, select , male {MALE FR company} female {FEMALE FR company} other {FR otherValue}} published new books.", "en", [
            ([s("female")], "FEMALE FR company published new books."),
            ([s("other")], "FR otherValue published new books."),
            ([s("male")], "MALE FR company published new books.")])
        try check("{0} est {1, select, female {{2,number,integer} all\u{E9}e} other {all\u{E9}}} \u{E0} Paris.", "fr", [
            ([s("Kirti"), s("female"), .int(6)], "Kirti est 6 all\u{E9}e \u{E0} Paris."),
            ([s("Kirti"), s("female"), .double(100.100)], "Kirti est 100 all\u{E9}e \u{E0} Paris."),
            ([s("Kirti"), s("other"), .int(6)], "Kirti est all\u{E9} \u{E0} Paris.")])
        try check("{0} {1, plural, one {est {2, select, female {all\u{E9}e} other {all\u{E9}}}} other {sont {2, select, female {all\u{E9}es} other {all\u{E9}s}}}} \u{E0} Paris.", "fr", [
            ([s("Kirti"), .int(6), s("female")], "Kirti sont all\u{E9}es \u{E0} Paris."),
            ([s("Kirti"), .int(1), s("female")], "Kirti est all\u{E9}e \u{E0} Paris."),
            ([s("Ash"), .int(1), s("other")], "Ash est all\u{E9} \u{E0} Paris."),
            ([s("Ash"), .int(5), s("other")], "Ash sont all\u{E9}s \u{E0} Paris.")])
        let t6 = "{0} und {1, select, female {{2, plural, one {{3, select, female {ihre Freundin} other {ihr Freund}} } other {ihre {2, number, integer} {3, select, female {Freundinnen} other {Freunde}} } }} other{{2, plural, one {{3, select, female {seine Freundin} other {sein Freund}}} other {seine {2, number, integer} {3, select, female {Freundinnen} other {Freunde}}}}} } gingen nach Paris."
        let t6Cases: [(String, Int, String, String)] = [
            ("other", 1, "other", "Kirti und sein Freund gingen nach Paris."),
            ("other", 6, "other", "Kirti und seine 6 Freunde gingen nach Paris."),
            ("other", 1, "female", "Kirti und seine Freundin gingen nach Paris."),
            ("other", 3, "female", "Kirti und seine 3 Freundinnen gingen nach Paris."),
            ("female", 1, "female", "Kirti und ihre Freundin  gingen nach Paris."),
            ("female", 5, "female", "Kirti und ihre 5 Freundinnen  gingen nach Paris."),
            ("female", 1, "other", "Kirti und ihr Freund  gingen nach Paris."),
            ("female", 5, "other", "Kirti und ihre 5 Freunde  gingen nach Paris."),
            ("mixed", 1, "mixed", "Kirti und sein Freund gingen nach Paris."),
            ("mixed", 1, "other", "Kirti und sein Freund gingen nach Paris."),
            ("female", 1, "mixed", "Kirti und ihr Freund  gingen nach Paris."),
            ("mixed", 5, "mixed", "Kirti und seine 5 Freunde gingen nach Paris."),
            ("mixed", 5, "other", "Kirti und seine 5 Freunde gingen nach Paris."),
            ("female", 5, "mixed", "Kirti und ihre 5 Freunde  gingen nach Paris.")]
        try check(t6, "de", t6Cases.map { ([s("Kirti"), s($0.0), .int($0.1), s($0.2)], $0.3) })
    }

    @Test func TestMessageFormatNumberSkeleton() throws {
        let cases: [(String, String, Double, String)] = [
            ("{0,number,::percent}", "en", 50, "50%"),
            ("{0,number,::percent scale/100}", "en", 0.5, "50%"),
            ("{0,number,   ::   percent   scale/100   }", "en", 0.5, "50%"),
            ("{0,number,::currency/USD}", "en", 23, "$23.00"),
            ("{0,number,::precision-integer}", "en", 514.23, "514"),
            ("{0,number,::.000}", "en", 514.23, "514.230"),
            ("{0,number,::.}", "en", 514.23, "514"),
            ("{0,number,::}", "fr", 514.23, "514,23"),
            ("Cost: {0,number,::currency/EUR}.", "en", 4.3, "Cost: \u{20AC}4.30."),
            ("{0,number,'::'0.00}", "en", 50, "::50.00")]   // a pattern literal
        for (pattern, locale, value, expected) in cases {
            let made = try message(pattern, locale).format([.double(value)])
            #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(pattern): \(made)")
        }
    }

    /// LocaleTest::date(2021, November, 23, 16:42:55) in the zone of the test; here at the offset 0.
    private static let skeletonDate = MessageArgument.date(secondsSince1970: 1_637_685_775)

    private func dateTimeSkeletons(_ kind: String) throws {
        let cases: [(String, String, String)] = [
            ("{0,\(kind),::MMMMd}", "en", "November 23"),
            ("{0,\(kind),::yMMMMdjm}", "en", "November 23, 2021 at 4:42\u{202F}PM"),
            ("{0,\(kind),   ::   yMMMMd   }", "en", "November 23, 2021"),
            ("{0,\(kind),::yMMMMd}", "fr", "23 novembre 2021"),
            ("Expiration: {0,\(kind),::yMMM}!", "en", "Expiration: Nov 2021!"),
            ("{0,\(kind),'::'yMMMMd}", "en", "::2021November23")]   // a pattern literal
        for (pattern, locale, expected) in cases {
            let made = try message(pattern, locale).format([MessageFormatTest.skeletonDate])
            #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(pattern): \(made)")
        }
    }

    @Test func TestMessageFormatDateSkeleton() throws { try dateTimeSkeletons("date") }

    @Test func TestMessageFormatTimeSkeleton() throws { try dateTimeSkeletons("time") }

    /// The test's default zone is America/Los_Angeles: in January 1970, 8 hours behind UTC.
    @Test func PatternTest() throws {
        let arguments: [MessageArgument] = [.double(1), .double(3456), .string("Disk"), .date(secondsSince1970: 1_000_000)]
        let cases: [(String, String)] = [
            ("Quotes '', '{', 'a' {0} '{0}'", "Quotes ', {, 'a' 1 {0}"),
            ("Quotes '', '{', 'a' {0,number} '{0}'", "Quotes ', {, 'a' 1 {0}"),
            ("'{'1,number,'#',##} {1,number,'#',##}", "{1,number,'#',##} #34,56"),
            ("There are {1} files on {2} at {3}.", "There are 3,456 files on Disk at 1/12/70, 5:46\u{202F}AM."),
            ("On {2}, there are {1} files, with {0,number,currency}.", "On Disk, there are 3,456 files, with $1.00."),
            ("'{1,number,percent}', {1,number,percent},", "{1,number,percent}, 345,600%,"),
            ("'{1,date,full}', {1,date,full},", "{1,date,full}, Wednesday, December 31, 1969,"),
            ("'{3,date,full}', {3,date,full},", "{3,date,full}, Monday, January 12, 1970,"),
            ("'{1,number,#,##}' {1,number,#,##}", "{1,number,#,##} 34,56")]
        for (pattern, expected) in cases {
            let format = try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: "en-US", calendars: allCalendars, fallback: allCalendars[0],
                                                                  offsetFromUTC: -8 * 3600)
            let made = try format.format(arguments)
            #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(pattern): \(made)")
        }
    }

    /// A message in the test's default zone, America/Los_Angeles.
    private func messageInLosAngeles(_ pattern: String, _ locale: String) throws -> MessageFormat {
        let zone = try #require(full.timeZones.zone(identifier: "America/Los_Angeles"))
        return try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0],
                                                        offsetFromUTC: 0, timeZone: zone)
    }

    /// The static MessageFormat::format in the default locale en_US.
    @Test func testStaticFormat() throws {
        let format = try messageInLosAngeles("At {1,time} on {1,date}, there was {2} on planet {0,number,integer}.", "en-US")
        let made = try format.format([.int(7), .date(secondsSince1970: 8.71068e8), .string("a disturbance in the Force")])
        #expect(made.unicodeScalars.elementsEqual("At 12:20:00\u{202F}PM on Aug 8, 1997, there was a disturbance in the Force on planet 7.".unicodeScalars), "\(made)")
    }

    @Test func TestUnlimitedArgsAndSubformats() throws {
        let format = try messageInLosAngeles("On {0,date} (aka {0,date,short}, aka {0,date,long}) "
            + "at {0,time} (aka {0,time,short}, aka {0,time,long}) "
            + "there were {1,number} werjes "
            + "(a {3,number,percent} increase over {2,number}) "
            + "despite the {4}''s efforts "
            + "and to delight of {5}, {6}, {7}, {8}, {9}, and {10} {11}.", "en-US")
        let arguments: [MessageArgument] = [.date(secondsSince1970: 1e10), .int(1303), .int(1202), .double(1303.0 / 1202 - 1), .string("Glimmung"),
                                            .string("the printers"), .string("Nick"), .string("his father"), .string("his mother"),
                                            .string("the spiddles"), .string("of course"), .string("Horace")]
        let expected = "On Nov 20, 2286 (aka 11/20/86, aka November 20, 2286) "
            + "at 9:46:40\u{202F}AM (aka 9:46\u{202F}AM, aka 9:46:40\u{202F}AM PST) "
            + "there were 1,303 werjes "
            + "(a 8% increase over 1,202) "
            + "despite the Glimmung's efforts "
            + "and to delight of the printers, Nick, his father, "
            + "his mother, the spiddles, and of course Horace."
        let made = try format.format(arguments)
        #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(made)")
    }

    /// The keywords in upper case, in the default locale tr (where "I" is not the capital of "i").
    @Test func TestTurkishCasing() throws {
        let format = try messageInLosAngeles("At {1,TIME} on {1,DATE,SHORT}, there was {2} on planet {0,NUMBER,INTEGER}.", "tr")
        let made = try format.format([.int(7), .date(secondsSince1970: 8.71068e8), .string("a disturbance in the Force")])
        #expect(made == "At 12:20:00 on 8.08.1997, there was a disturbance in the Force on planet 7.")
    }

    /// ICU4C sets a ChoiceFormat as the second format of the pattern (the one of {0}) with setFormat, an object API
    /// (decision 101); here the same choice in the argument.
    @Test func testMsgFormatChoice() throws {
        let format = try message("The disk \"{1}\" contains {0,choice,0#no files|1#one file|2#{0,number} files}.")
        #expect(try format.format([.int(0), .string("MyDisk")]) == "The disk \"MyDisk\" contains no files.")
        #expect(try format.format([.int(1), .string("MyDisk")]) == "The disk \"MyDisk\" contains one file.")
        #expect(try format.format([.int(1273), .string("MyDisk")]) == "The disk \"MyDisk\" contains 1,273 files.")
    }

    /// The results of testSetLocale in English and German (the locale is set on an object there, decision 101): a
    /// language without a region writes the unknown currency, "¤" and "XXX".
    @Test func testSetLocale() throws {
        let pattern = "At <time> on {1,date}, you made a {2} of {0,number,currency}."
        let arguments: [MessageArgument] = [.double(456.83), .date(secondsSince1970: 8.71068e8), .string("deposit")]
        #expect(try message(pattern, "en").format(arguments) == "At <time> on Aug 8, 1997, you made a deposit of \u{A4}456.83.")
        #expect(try message(pattern, "de").format(arguments) == "At <time> on 08.08.1997, you made a deposit of 456,83\u{A0}XXX.")
    }

    /// testFormat: the format of an array of arguments (a single argument that is not an array is an error of ICU4C's
    /// object API, decision 101).
    @Test func testFormat() throws {
        #expect(try message("On {0,date}, it began.").format([.date(secondsSince1970: 8.71068e8)]) == "On Aug 8, 1997, it began.")
    }

    /// U_PATTERN_SYNTAX_ERROR in ICU4C: an argument number that is too large.
    @Test func TestNumberOverflow() throws {
        #expect(throws: MessageFormatError.self) { _ = try message("{90000000000}") }
    }
}

/// The tests of ICU4C's msfmrgts.cpp (MessageFormat regressions), with ICU4C's names and expected values; ChoiceFormat
/// alone is a choice argument here, and the parts about parsing (not built, decision 139) are left out.
@Suite struct MessageFormatRegressionTest {
    private func message(_ pattern: String, _ locale: String = "en-US") throws -> MessageFormat {
        try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0)
    }

    @Test func Test4074764() throws {
        let arguments: [MessageArgument] = [.string("BUG"), .date(secondsSince1970: 0)]
        #expect(try message("Message with param:{0}").format(arguments) == "Message with param:BUG")
        #expect(try message("Message without param").format([]) == "Message without param")
        #expect(try message("Message without param").format(arguments) == "Message without param")
    }

    @Test func Test4031438() throws {
        #expect(try message("Impossible {1} has occurred -- status code is {0} and message is {2}.").format([.int(7)])
                == "Impossible {1} has occurred -- status code is 7 and message is {2}.")
        #expect(try message("Double '' Quotes {0} test and quoted '{1}' test plus 'other {2} stuff'.").format([.int(7)])
                == "Double ' Quotes 7 test and quoted {1} test plus 'other {2} stuff'.")
    }

    /// Limits out of order (3, 1, 2): 5 is "Two", the last that the number reaches.
    @Test func Test4106660() throws {
        #expect(try message("{0,choice,3#Three|1#One|2#Two}").format([.double(5)]) == "Two")
    }

    @Test func Test4114743() throws {
        #expect(throws: MessageFormatError.self) { _ = try message("ab { '}' de") }
    }

    @Test func Test4113018() throws {
        #expect(throws: MessageFormatError.self) { _ = try message("format: {0, xxxYYY}") }
    }

    /// ICU4C only checks that these numbers format without an error.
    @Test func Test4106661() throws {
        let format = try message("{0,choice,-1#are negative| 0#are no or fraction | 1#is one |1.0<is 1+ |2#are two |2<are more than 2.}")
        for value in [-Double.infinity, -1, 0, 0.9, 1, 1.5, 2, 2.1, Double.nan, Double.infinity] { _ = try format.format([.double(value)]) }
    }

    /// The infinity sign in a choice's limits is accepted (ICU4C formats ±∞, NaN and other numbers without an error).
    @Test func Test4094906() throws {
        let format = try message("{0,choice,-\u{221E}<are negative|0<are no or fraction|1#is one|1<is 1+|\u{221E}<are many.}")
        for value in [-Double.infinity, -1, 0, 0.9, 1, 1.5, 2, 2.1, Double.nan, Double.infinity] { _ = try format.format([.double(value)]) }
        #expect(try format.format([.double(1)]) == "is one")
    }

    @Test func Test4118594() throws {
        #expect(try message("{0,number,#.##}, {0,number,#.#}").format([.double(3.1415)]) == "3.14, 3.1")
    }

    @Test func Test4142938() throws {
        let format = try message("''Vous'' {0,choice,0#n''|1#}avez s\u{E9}lectionn\u{E9} {0,choice,0#aucun|1#{0}} client{0,choice,0#s|1#|2#s} personnel{0,choice,0#s|1#|2#s}.")
        #expect(try format.format([.int(0)]) == "'Vous' n'avez s\u{E9}lectionn\u{E9} aucun clients personnels.")
        let one = try format.format([.int(1)]), two = try format.format([.int(2)])
        #expect(one.hasPrefix("'Vous' avez s\u{E9}lectionn\u{E9} ") && one.hasSuffix(" client personnel."), "\(one)")
        #expect(two.hasPrefix("'Vous' avez s\u{E9}lectionn\u{E9} ") && two.hasSuffix(" clients personnels."), "\(two)")
    }

    /// 30,000 nested choice arguments: an error, not a crash (U_INDEX_OUTOFBOUNDS_ERROR in ICU4C; the parser stops past
    /// 255 levels, as ICU4C's). Also the deepest pattern that is allowed, 255 levels, parses and formats. Run on a thread
    /// with the main thread's stack (8 MB), as ICU4C's tests run: in a debug build each level takes about 2.6 KB of stack,
    /// more than a 512 KB thread of the test runner has for 200 levels (a finding in QUESTIONS.md).
    @Test func TestICU22798() throws {
        @Sendable func nested(_ levels: Int) -> String {
            String(repeating: "A{0,choice,0#", count: levels) + "text" + String(repeating: "}a", count: levels)
        }
        nonisolated(unsafe) var tooDeepThrows = false, deepestText: String?
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            tooDeepThrows = (try? self.message(nested(30_000))) == nil
            deepestText = try? self.message(nested(255)).format([.int(0)])
            done.signal()
        }
        thread.stackSize = 8 << 20
        thread.start()
        done.wait()
        #expect(tooDeepThrows)
        #expect(deepestText == String(repeating: "A", count: 255) + "text" + String(repeating: "a", count: 255))
    }
}

/// The tests of ICU4C's cmsgtst.c (the C API of MessageFormat: u_formatMessage, umsg_format), with ICU4C's names and
/// expected values; the zone is America/Los_Angeles, as ctest_setTimeZone sets it. The parse halves of the round trips
/// are not built (decision 139).
@Suite struct CMessageFormatTest {
    private func message(_ pattern: String, _ locale: String = "en-US") throws -> MessageFormat {
        let zone = try #require(full.timeZones.zone(identifier: "America/Los_Angeles"))
        return try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: locale, calendars: allCalendars, fallback: allCalendars[0],
                                                        offsetFromUTC: 0, timeZone: zone)
    }

    private func check(_ made: String, _ expected: String) {
        #expect(made.unicodeScalars.elementsEqual(expected.unicodeScalars), "\(made)")
    }

    @Test func MessageFormatTest() throws {
        let arguments: [MessageArgument] = [.int(1), .double(3456), .date(secondsSince1970: 1_000_000)]
        let cases: [(String, String)] = [
            ("Quotes '', '{', a {0,number,integer} '{'0}", "Quotes ', {, a 1 {0}"),
            ("You deposited {0,number,integer} times an amount of {1,number,currency} on {2,date,short}",
             "You deposited 1 times an amount of $3,456.00 on 1/12/70"),
            ("'{'2,time,full}, for {1, number }, {0,number,integer} is {2,time,full} and full date is {2,date,full}",
             "{2,time,full}, for 3,456, 1 is 5:46:40\u{202F}AM Pacific Standard Time and full date is Monday, January 12, 1970"),
            ("'{'1,number,percent} for {0,number,integer} is {1,number,percent}", "{1,number,percent} for 1 is 345,600%")]
        for (pattern, expected) in cases { check(try message(pattern).format(arguments), expected) }
    }

    @Test func TestSampleMessageFormat() throws {
        check(try message("There are {0} files on {1,date}").format([.string("abc"), .date(secondsSince1970: 837_039_928.046)]),
              "There are abc files on Jul 10, 1996")
        check(try message("The disk \"{0}\" contains {1,number,integer} file(s)").format([.string("MyDisk"), .int(23)]),
              "The disk \"MyDisk\" contains 23 file(s)")
        check(try message("You made a {0} of {1,number,currency}").format([.string("deposit"), .double(500)]), "You made a deposit of $500.00")
    }

    /// 1999-03-18 at midnight in Los Angeles (UTC-8).
    private func formatThePlanet() throws {
        let made = try message("On {0, date, long}, there was a {1} on planet {2,number,integer}")
            .format([.date(secondsSince1970: 921_744_000), .string("disturbance in force"), .int(7)])
        check(made, "On March 18, 1999, there was a disturbance in force on planet 7")
    }

    @Test func TestSampleFormatAndParse() throws { try formatThePlanet() }

    @Test func TestSampleFormatAndParseWithError() throws { try formatThePlanet() }

    @Test func TestNewFormatAndParseAPI() throws { try formatThePlanet() }

    @Test func TestMsgFormatChoice() throws {
        let format = try message("The disk {1} contains {0,choice,0#no files|1#one file|1<{0,number} files}")
        check(try format.format([.double(100), .string("MyDisk")]), "The disk MyDisk contains 100 files")
        check(try format.format([.double(0), .string("MyDisk")]), "The disk MyDisk contains no files")
        check(try format.format([.double(1), .string("MyDisk")]), "The disk MyDisk contains one file")
    }

    /// The date 12:34:56.789 after the epoch: "12:mm:ss.SSS" writes it the same in any zone of whole hours.
    @Test func TestJ904() throws {
        let made = try message("Number {1,number,#0.000}, String {0}, Date {2,date,12:mm:ss.SSS}", "nl")
            .format([.string("foo"), .double(1 / 7.0), .date(secondsSince1970: (789.0 + 1000 * (56 + 60 * (34 + 60 * 12))) / 1000)])
        check(made, "Number 0,143, String foo, Date 12:34:56.789")
    }

    @Test func TestMessageWithUnusedArgNumber() throws {
        check(try message("abc {1} def", "en").format([.string("x"), .string("y")]), "abc y def")
    }

    @Test func TestMsgFormatSelect() throws {
        check(try message("{0} est {1, select, female {all\u{E9}e} other {all\u{E9}}} \u{E0} Paris.", "fr").format([.string("Kirti"), .string("female")]),
              "Kirti est all\u{E9}e \u{E0} Paris.")
        check(try message("{0} est {1, select, female {{2,number,integer} all\u{E9}e} other {all\u{E9}}} \u{E0} Paris.", "fr")
                .format([.string("Noname"), .string("other"), .int(6)]), "Noname est all\u{E9} \u{E0} Paris.")
    }
}
