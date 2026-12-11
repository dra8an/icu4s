// The library on the full data and on cuts: against the model of DataKit, which reads the
// same bytes with other code, and against samples of what ICU4C gives (Tests/Golden).

import Foundation
import Testing
import Core
import DatePatterns
import DisplayNames
import DataKit
import TestSupport

/// The names of regions in a locale, with no name (nil) for a code that has none: `RegionDisplayNames` with
/// `substitute` off. (Core's `LocalizedNames`, which these tests read until 2026-12-10, was deleted: the user.)
func regionNames(_ data: LoadedData, _ locale: String) -> RegionDisplayNames {
    var options = DisplayNameOptions()
    options.substitute = false
    return data.regions.regionNames(options, inLocaleIdentifier: locale)
}

/// The locale of the data that the names of regions of a locale start from ("und" when the data has nothing for it).
func regionSource(_ data: LoadedData, _ locale: String) -> String {
    let table = TableReader(table: data.regions.table, locales: data.regions.locales, kind: 1, name: "names/regions")
    return LocaleStart(table: table, kind: "names/regions", identifier: locale).source
}

/// The locale that the name of a region comes from (in de-AT, "Deutschland" comes from de).
func regionNameSource(_ data: LoadedData, _ locale: String, _ code: String) -> String? {
    let table = TableReader(table: data.regions.table, locales: data.regions.locales, kind: 1, name: "names/regions")
    let start = LocaleStart(table: table, kind: "names/regions", identifier: locale).start
    return CodeNameLookup.regionKey(code).flatMap { table.find(from: start, key: $0) }.map { table.locales.name($0.locale) }
}

@Suite struct RegionNameTests {
    @Test func someNames() {
        let german = regionNames(full, "de")
        #expect(german["DE"] == "Deutschland" && german["001"] == "Welt")
        // As ICU4C: a code in small letters has no name.
        #expect(german["jp"] == nil)
        #expect(german.isComplete && regionSource(full, "de") == "de" && german.requestedLocale == "de")
        #expect(german["XX"] == nil && german["D"] == nil && german["1234"] == nil)
        #expect(regionNames(full, "de-at").requestedLocale == "de-AT")
        #expect(regionNames(full, "de-AT")["DE"] == "Deutschland" && regionNameSource(full, "de-AT", "DE") == "de")
        // A locale that CLDR does not have: the names of the language, and "not complete".
        let unknown = regionNames(full, "de-XX")
        #expect(unknown["DE"] == "Deutschland" && !unknown.isComplete && regionSource(full, "de-XX") == "de")
        let nothing = regionNames(full, "xx")
        #expect(nothing["DE"] == nil && !nothing.isComplete && regionSource(full, "xx") == "und")
    }

    /// Every name of every locale: the library gives what the model gives.
    @Test func everyNameAgainstTheModel() {
        let table = full.data.tables["names/regions"]!
        // The plain names: a key below 2048. (Above it: the short and the variant forms of a name.)
        let keys = Set(table.entries.values.flatMap(\.keys)).filter { $0 < 2048 }.sorted()
        var compared = 0, wrong = 0
        for locale in full.data.locales.locales {
            let names = regionNames(full, locale)
            if !names.isComplete { wrong += 1 }
            for key in keys {
                let expected = table.lookup(full.data.locales, locale, key).map { String(decoding: $0.text, as: UTF8.self) }
                compared += 1
                if names[regionText(key)] != expected { wrong += 1 }
            }
        }
        #expect(compared == 1000 * 295 && wrong == 0, "\(compared) \(wrong)")
    }

    /// The names that ICU4C 80 gives for the sample locales.
    @Test func againstICU4C() {
        var compared = 0, different: [String] = []
        var names: RegionDisplayNames?
        for line in golden("regions-icu4c.tsv") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            if names?.requestedLocale != String(fields[0]) { names = regionNames(full, String(fields[0])) }
            compared += 1
            // ICU4C gives the code when it has no name.
            if (names![String(fields[1])] ?? String(fields[1])) != fields[2] { different.append(String(line)) }
        }
        #expect(compared > 8000)
        #expect(different.isEmpty, "\(different.prefix(5))")
    }
}

@Suite struct DateNameTests {
    @Test func someNames() throws {
        let german = try #require(full.dateNames.names(forCalendarIdentifier: "gregorian", inLocaleIdentifier: "de"))
        #expect(german.months() == ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"])
        #expect(german.months(.abbreviated, context: .standalone).prefix(3) == ["Jan", "Feb", "Mär"])
        #expect(german.weekdays(.short) == ["So.", "Mo.", "Di.", "Mi.", "Do.", "Fr.", "Sa."])
        #expect(german.quarters(.abbreviated) == ["Q1", "Q2", "Q3", "Q4"])
        #expect(german.eras().map(\.name) == ["v. Chr.", "n. Chr."] && german.eras().map(\.era) == [0, 1])
        #expect(german.dayPeriods() == ["AM", "PM"])
        #expect(german.isComplete && german.calendar == "gregorian")
        // The Austrian January, also in a calendar that takes its months from the Gregorian calendar.
        let austrian = try #require(full.dateNames.names(forCalendarIdentifier: "buddhist", inLocaleIdentifier: "de-AT"))
        #expect(austrian.months().first == "Jänner")
        let hebrew = try #require(full.dateNames.names(forCalendarIdentifier: "hebrew", inLocaleIdentifier: "en"))
        #expect(hebrew.months().count == 14 && hebrew.months()[13] == "Adar II")
        let japanese = try #require(full.dateNames.names(forCalendarIdentifier: "japanese", inLocaleIdentifier: "ja"))
        // The Japanese calendar inherits the 2 eras of the Gregorian calendar, for the time before its own eras.
        #expect(japanese.eras().map(\.era) == [0, 1, 232, 233, 234, 235, 236] && japanese.eras().last?.name == "令和" && japanese.eras().first?.name == "紀元前")
        #expect(full.dateNames.names(forCalendarIdentifier: "martian", inLocaleIdentifier: "de") == nil)
        #expect(full.dateNames.names(forCalendarIdentifier: "Gregorian", inLocaleIdentifier: "de") != nil)
    }

    /// Every set of every calendar: the library gives what the model gives. All locales for 7 calendars
    /// that cover each kind of fallback, and every seventh locale for all calendars.
    @Test func everyNameAgainstTheModel() throws {
        let table = full.data.tables["dates/names"]!
        let main = ["gregorian", "japanese", "hebrew", "islamic-umalqura", "chinese", "dangi", "ethiopic-amete-alem"]
        var compared = 0, wrong = 0
        for (index, locale) in full.data.locales.locales.enumerated() {
            for calendar in index % 7 == 0 ? Registry.calendars.keys.sorted() : main {
                let names = try #require(full.dateNames.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale))
                for set in DateNameSets.all {
                    let group = DateNameSets.group(calendar: Registry.calendars[calendar]!, type: set.type, context: set.context, width: set.width)
                    let expected = table.items(group).compactMap { item in
                        table.lookup(full.data.locales, locale, group << 16 | item).map { (item, String(decoding: $0.text, as: UTF8.self)) }
                    }
                    let got = names.names(type: set.type, set.context, set.width)
                    compared += expected.count
                    if got.map(\.item) != expected.map(\.0) || got.map(\.name) != expected.map(\.1) { wrong += 1 }
                }
            }
        }
        #expect(compared > 1_000_000 && wrong == 0, "\(compared) names, \(wrong) sets wrong")
    }

    /// The names that ICU4C 80 gives for the sample locales, 18 calendars, 26 sets.
    /// The known differences are in README of Verification: ICU4C does not follow the lookup rule of CLDR
    /// item by item in these locales, and its calendar code adds eras that CLDR does not have.
    @Test func againstICU4C() throws {
        var same = 0, different: [String: Int] = [:], onlyICU: [String: Int] = [:], onlyTable: [String: Int] = [:]
        var names: CalendarNames?
        for line in golden("date-names-icu4c.txt") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            let locale = String(fields[0]), calendar = String(fields[1])
            if names?.requestedLocale != locale || names?.calendar != calendar {
                names = try #require(full.dateNames.names(forCalendarIdentifier: calendar, inLocaleIdentifier: locale))
            }
            let set = try #require(DateNameSets.all.first { $0.name == fields[2] })
            var icu: [Int: String] = [:]
            for item in fields[3].split(separator: "\u{1F}") {
                let parts = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                icu[Int(parts[0])!] = String(parts[1])
            }
            var mine: [Int: String] = [:]
            for (item, name) in names!.names(type: set.type, set.context, set.width) where !name.isEmpty { mine[item] = name }
            for item in Set(icu.keys).union(mine.keys) {
                let type = fields[2].split(separator: "/")[0]
                if mine[item] == nil { onlyICU["\(calendar) \(type) \(item)", default: 0] += 1 }
                else if icu[item] == nil { onlyTable["\(calendar) \(type) \(item)", default: 0] += 1 }
                else if mine[item] == icu[item] { same += 1 }
                else { different[locale, default: 0] += 1 }
            }
        }
        #expect(same > 85_000)
        // ckb-IR and es-PY are the same since the data build reads CLDR's production form (decision 197).
        #expect(different == ["cs": 24, "id": 5])
        #expect(Set(onlyICU.keys) == ["chinese eras 0", "dangi eras 0"])
        #expect(Set(onlyTable.keys) == ["ethiopic-amete-alem eras 1"])
    }
}

@Suite struct CutDataTests {
    /// The library on cut data: it reports "complete" for the locales that the model says, and a complete
    /// locale gives every name of the full data.
    @Test func theLibraryOnACut() throws {
        let five = ["de", "en", "ja", "sv", "es-MX"]
        let cutSet = full.data.cut(["names/regions": CutRequest(locales: five), "dates/names": CutRequest(locales: five, calendars: ["gregorian"])]).data
        let cut = try LoadedData(cutSet)
        let keys = Set(full.data.tables["names/regions"]!.entries.values.flatMap(\.keys)).filter { $0 < 2048 }.sorted().map(regionText)
        var complete = 0, wrong = 0
        for locale in full.data.locales.locales {
            let names = regionNames(cut, locale), all = regionNames(full, locale)
            if names.isComplete != cutSet.isComplete("names/regions", locale) { wrong += 1 }
            let dates = try #require(cut.dateNames.names(forCalendarIdentifier: "gregorian", inLocaleIdentifier: locale))
            if dates.isComplete != cutSet.isComplete("dates/names", locale) { wrong += 1 }
            if names.isComplete {
                complete += 1
                for key in keys where names[key] != all[key] { wrong += 1 }
            }
            if dates.isComplete {
                let whole = try #require(full.dateNames.names(forCalendarIdentifier: "gregorian", inLocaleIdentifier: locale))
                for set in DateNameSets.all where dates.names(type: set.type, set.context, set.width).map(\.name) != whole.names(type: set.type, set.context, set.width).map(\.name) {
                    wrong += 1
                }
            }
        }
        #expect(complete == 40 && wrong == 0, "\(complete) \(wrong)")
        // What a cut says about a locale that it does not have.
        let french = regionNames(cut, "fr")
        #expect(!french.isComplete && regionSource(cut, "fr") == "und" && french["DE"] == nil)
        let austrian = regionNames(cut, "de-AT")
        #expect(!austrian.isComplete && regionSource(cut, "de-AT") == "de" && austrian["DE"] == "Deutschland")
        #expect(!regionNames(cut, "es-AR").isComplete && regionSource(cut, "es-AR") == "es-419")
        // A calendar that the cut does not have.
        #expect(cut.dateNames.names(forCalendarIdentifier: "japanese", inLocaleIdentifier: "ja") == nil)
    }
}

@Suite struct AliasLocaleTests {
    /// ICU has 53 locales that are another name for a locale: "zh-TW" is "zh-Hant-TW", "iw" is "he", "sr-CS" is "sr-Cyrl-RS".
    @Test func anAliasHasTheDataOfItsLocale() throws {
        for (alias, locale) in [("zh-TW", "zh-Hant-TW"), ("iw", "he"), ("sr-ME", "sr-Latn-ME"), ("sr-CS", "sr-Cyrl-RS"), ("no-NO-NY", "nn-NO"), ("pa-PK", "pa-Arab-PK")] {
            let one = try #require(full.dateFormat.formatter(date: .full, time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: alias))
            let other = try #require(full.dateFormat.formatter(date: .full, time: .short, calendarIdentifier: "gregorian", among: allCalendars, inLocaleIdentifier: locale))
            #expect(one.format(secondsSince1970: 1_704_445_623) == other.format(secondsSince1970: 1_704_445_623), "\(alias)")
            #expect(one.isComplete)
            #expect(regionNames(full, alias)["DE"] == regionNames(full, locale)["DE"])
        }
        // Without the alias, "zh-TW" would be "zh": Chinese in simplified script.
        #expect(regionNames(full, "zh-TW")["US"] == "美國" && regionNames(full, "zh")["US"] == "美国")
    }

    /// A cut keeps the alias of a locale that it keeps, and no other alias.
    @Test func aCutKeepsTheAliasesOfItsLocales() throws {
        let cutSet = full.data.cut(["names/regions": CutRequest(locales: ["zh-Hant-TW", "de"])]).data
        #expect(cutSet.locales.locales.contains("zh-TW") && !cutSet.locales.locales.contains("zh-CN") && !cutSet.locales.locales.contains("iw"))
        let cut = try LoadedData(cutSet)
        #expect(regionNames(cut, "zh-TW")["US"] == "美國")
        // An app can also name the alias.
        let other = full.data.cut(["names/regions": CutRequest(locales: ["zh-TW"])]).data
        #expect(try regionNames(LoadedData(other), "zh-Hant-TW")["US"] == "美國")
    }
}
