// Tests of the module MessageFormats (decision 139): ICU4C's output for the cases of Verification/messageformat-cases.txt
// in 4 locales (Tests/Golden/messageformat-icu4c.txt, written by Scripts/verify-icu4c.sh messageformat), and cases in the
// manner of ICU4C's tmsgfmt.cpp (TestPattern, TestSimpleFormat in part). Every case in every locale is compared with
// ICU4C by Scripts/verify-icu4c.sh messageformat.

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
}
