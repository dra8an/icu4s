// The other formatters: units, lists, display names, the alphabetic index, list genders, messages, and more dates (a
// skeleton, intervals, relative times, other calendars) (Verification/benchmarks/benchmark-plan.md).

import Core
import Numbers
import Units
import NumberSkeletons
import Lists
import LocaleNames
import AlphabeticIndexes
import Genders
import MessageFormats
import DatePatterns
import Dates
import DateTimeFormats
import DateIntervals
import RelativeDates
import Calendars

func unitRows() {
    let values = benchNumbers.map { DecimalNumber($0)! }
    for locale in ["en", "de", "ar", "ja"] {
        for (name, width) in [("short", UnitsFormatter.Width.short), ("long", .long)] {
            let formatter = UnitsFormatter(unit: "meter", width: width, locale: locale)
            measure("units.meter.\(name).\(locale)", items: values.count) {
                var hash = OutputHash()
                for value in values { hash.add(formatter.format(value)) }
                return hash.value
            }
        }
    }
    // Meters for the usage "road" (the units of the region and their conversion, MeasureUnits; ICU4C's usage()).
    for locale in ["en-US", "en-GB", "de"] {
        let formatter = NumberOptionsFormatter(unitIdentifier: "meter", usage: "road", locale: locale)
        measure("units.road.\(locale)", items: benchNumbers.count) {
            var hash = OutputHash()
            for text in benchNumbers { hash.add(formatter.format(decimal: text) ?? "") }
            return hash.value
        }
    }
}

func listRows(_ folder: String) {
    for locale in ["en", "de", "ar", "ja"] {
        let words = corpus(folder, locale)
        for size in [3, 5] {
            let lists = stride(from: 0, to: words.count - size, by: size).map { Array(words[$0..<($0 + size)]) }
            let formatter = ListPatternFormatter(.and, locale: locale)
            measure("list.and\(size).\(locale)", items: lists.count) {
                var hash = OutputHash()
                for list in lists { hash.add(formatter.format(list)) }
                return hash.value
            }
        }
    }
}

/// The identifiers whose names are written: languages with and without a script and a region. BCP 47 ("-"), as the
/// library takes them (decision 214); the ICU4C side writes the same ones with "_".
let nameIdentifiers: [String] = {
    var out: [String] = []
    for language in ["en", "de", "fr", "zh-Hant", "ja", "ar", "sr-Latn", "pt", "es", "hi"] {
        for region in ["", "-US", "-AT", "-TW", "-BR", "-419"] { out.append(language + region) }
    }
    return out
}()

func displayNameRows() {
    for locale in ["en", "de", "ja", "ar"] {
        let names = LocaleNamesFormatter(locale: locale)
        measure("names.locale.\(locale)", items: nameIdentifiers.count) {
            var hash = OutputHash()
            for identifier in nameIdentifiers { hash.add(names.localeDisplayName(identifier) ?? "") }
            return hash.value
        }
    }
}

func alphabeticIndexRows(_ folder: String) {
    for locale in ["en", "de", "ru", "ja", "zh"] {
        let index = AlphabeticIndex(locale: locale)
        let names = corpus(folder, locale)
        measure("alphaindex.bucket.\(locale)", items: names.count) {
            var hash = OutputHash()
            for name in names { hash.add(index.label(of: name)) }
            return hash.value
        }
    }
}

func genderRows() {
    let lists: [[Gender]] = [[.male], [.female], [.other], [.male, .male], [.female, .female], [.male, .female],
                             [.female, .other], [.male, .male, .female], [.female, .female, .female]]
    // The word of each gender from a table, as the ICU4C side does ("\(gender)" goes through reflection: the time of the
    // benchmark, not of the library).
    let words = ["male", "female", "other"]
    for locale in ["en", "fr", "ar", "he"] {
        let listGender = ListGender(locale: locale)
        measure("gender.list.\(locale)", items: lists.count) {
            var hash = OutputHash()
            for list in lists { hash.add(words[listGender.gender(of: list).rawValue]) }
            return hash.value
        }
    }
}

func messageRows() {
    for locale in ["en", "de", "ru", "ar"] {
        let message = try! MessageFormat("{count, plural, one {# file} other {# files}} in {folder}", locale: locale)
        measure("message.plural.\(locale)", items: 1_000) {
            var hash = OutputHash()
            for count in 0..<1_000 { hash.add(try! message.format(named: ["count": .int(count), "folder": .string("Pictures")])) }
            return hash.value
        }
    }
}

func moreDateRows() {
    let berlin = TimeZoneRules(.europe_berlin)
    let dayStarts = benchMoments.map { ($0 / 86_400).rounded(.down) * 86_400 }
    let gmt = TimeZoneRules(.gmt)
    for locale in ["en", "de", "ar", "ja"] {
        let skeleton = DatePatternFormatter(skeleton: "yMMMd", calendar: .gregorian, locale: locale)
        measure("date.skeleton.yMMMd.\(locale)", items: benchMoments.count) {
            var hash = OutputHash()
            for moment in benchMoments { hash.add(skeleton.format(secondsSince1970: moment, in: berlin)) }
            return hash.value
        }
        // The skeleton formatter of intervals (the ICU4C-style layer) with ICU4C's skeleton: DateRangeFormatter's
        // field sets take the locale's lengths (as ICU4X), which are not one skeleton in every locale.
        let range = DateIntervalSkeletonFormatter(skeleton: "yMMMd", among: [.gregorian], locale: locale)!
        measure("date.interval.yMMMd.\(locale)", items: dayStarts.count - 1) {
            var hash = OutputHash()
            for i in 0..<(dayStarts.count - 1) { hash.add(range.format(fromSecondsSince1970: dayStarts[i], toSecondsSince1970: dayStarts[i + 1], in: gmt)) }
            return hash.value
        }
        let relative = RelativeTimeFormatter(unit: .day, numeric: .auto, locale: locale)
        measure("relative.day.auto.\(locale)", items: 101) {
            var hash = OutputHash()
            for offset in -50...50 { hash.add(relative.format(offset)) }
            return hash.value
        }
    }
    for (calendar, name) in [(CalendarIdentifier.hebrew, "hebrew"), (.japanese, "japanese"), (.chinese, "chinese")] {
        for locale in ["en", "ja"] {
            let formatter = DatePatternFormatter(date: .long, calendar: calendar, locale: locale)
            measure("date.calendar.\(name).\(locale)", items: benchMoments.count) {
                var hash = OutputHash()
                for moment in benchMoments { hash.add(formatter.format(secondsSince1970: moment, in: berlin)) }
                return hash.value
            }
        }
    }
}

// The Hebrew calendar's conversions (overnight T33): 10,000 days of modern years (every 37th day from R.D. 700,000) and
// 10,000 days of the whole valid range (a fixed random sequence), the same days on the ICU4C side (bench.cpp). The hash
// adds year × 10,000 + month × 100 + day, the month as ICU4C's UCAL_MONTH + 1 (Adar I 6, Adar or Adar II 7).
func hebrewDays(far: Bool) -> [Int64] {
    if !far { return (0..<10_000).map { 700_000 + Int64($0) * 37 } }
    var x: UInt64 = 241
    return (0..<10_000).map { _ in
        x = x &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int64(x >> 33) % 730_000_001 - 365_000_000
    }
}

func hebrewValue(_ date: PlainDate<Hebrew>) -> UInt64 {
    let month = date.month
    let slot = month.isLeap ? 6 : month.number <= 5 ? Int64(month.number) : Int64(month.number) + 1
    return UInt64(bitPattern: Int64(date.extendedYear) * 10_000 + slot * 100 + Int64(date.day))
}

func hebrewRows() {
    for (name, far) in [("", false), ("far.", true)] {
        let days = hebrewDays(far: far)
        measure("calendar.hebrew.\(name)fromRataDie", items: days.count) {
            var hash: UInt64 = 0
            for day in days { hash &+= hebrewValue(PlainDate.fromRataDie(RataDie(day), calendar: Hebrew())) }
            return hash
        }
        let fields = days.map { day -> (Int32, Month, UInt8) in
            let date = PlainDate.fromRataDie(RataDie(day), calendar: Hebrew())
            return (date.extendedYear, date.month.month, date.day)
        }
        measure("calendar.hebrew.\(name)toRataDie", items: fields.count) {
            var hash: UInt64 = 0
            for (year, month, day) in fields {
                hash &+= UInt64(bitPattern: (try! PlainDate(year: .extended(year), month: month, day: day, calendar: Hebrew())).rataDie.dayNumber)
            }
            return hash
        }
    }
}

// The Gregorian engine of PlainDate (overnight T33, step 5): the same days as the Hebrew rows, through Foundation's
// arithmetic (the Julian calendar before 15 October 1582, as ICU4C). The hash adds year × 10,000 + month × 100 + day.
func gregorianRows() {
    let days = hebrewDays(far: false)
    measure("calendar.gregorian.fromRataDie", items: days.count) {
        var hash: UInt64 = 0
        for day in days {
            let date = PlainDate.fromRataDie(RataDie(day), calendar: Gregorian())
            hash &+= UInt64(bitPattern: Int64(date.extendedYear) * 10_000 + Int64(date.month.number) * 100 + Int64(date.day))
        }
        return hash
    }
    let fields = days.map { day -> (Int32, UInt8, UInt8) in
        let date = PlainDate.fromRataDie(RataDie(day), calendar: Gregorian())
        return (date.extendedYear, date.month.number, date.day)
    }
    measure("calendar.gregorian.toRataDie", items: fields.count) {
        var hash: UInt64 = 0
        for (year, month, day) in fields {
            hash &+= UInt64(bitPattern: (try! PlainDate(year: .extended(year), month: .new(month), day: day, calendar: Gregorian())).rataDie.dayNumber)
        }
        return hash
    }
}
