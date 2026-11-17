// The fields of a point in time in each calendar that this version has.
//
// ICU4C builds the Buddhist, ROC, Japanese and ISO 8601 calendars on its Gregorian calendar
// (with the Julian calendar before 1582), and so does this file. The other calendars come
// from the calendar modules (Sources/Calendars); this file gives their fields the meaning
// that ICU4C and the names of CLDR have: the number of the era, the year, the name of the month.

import CalendarAstronomical
import CalendarComplex
import CalendarCore

enum CalendarSystem {
    /// The calendars with fields in this version.
    static let supported: Set<String> = [
        "gregorian", "iso8601", "buddhist", "roc", "japanese",
        "coptic", "ethiopic", "ethiopic-amete-alem", "hebrew", "indian", "persian",
        "islamic-civil", "islamic-tbla", "islamic-umalqura",
    ]
    // Not yet: "islamic" and "islamic-rgsa" (ICU4C finds the start of a month from the age of the moon;
    // the astronomical calendar of the calendar modules gives other days), "chinese" and "dangi"
    // (they need the cyclic names and the leap month patterns in the data).

    /// The eras of the Japanese calendar that CLDR 49 has: the number of the era and its first day.
    /// Before the first one, the Japanese calendar has the eras of the Gregorian calendar (0 and 1).
    static let japaneseEras: [(era: Int, year: Int, month: Int, day: Int)] = [
        (232, 1868, 10, 23), (233, 1912, 7, 30), (234, 1926, 12, 25), (235, 1989, 1, 8), (236, 2019, 5, 1),
    ]

    static func fields(calendar: String, secondsSince1970: Double, offset: Int) -> ICUDateFields {
        var fields = GregorianCalendar.fields(secondsSince1970: secondsSince1970, offset: offset)
        let year = fields.extendedYear
        let local = (secondsSince1970 * 1000).rounded(.down) + Double(offset) * 1000
        let day = RataDie.fromUnixEpochDays(Int64((local / 86_400_000).rounded(.down)))
        switch calendar {
        case "buddhist":
            // One era, which starts 543 years before the year 1.
            fields.era = 0
            fields.year = year + 543
        case "roc":
            // The era 1 starts in 1912. Before it, the years count back from 1.
            fields.era = year > 1911 ? 1 : 0
            fields.year = year > 1911 ? year - 1911 : 1912 - year
        case "japanese":
            for start in japaneseEras.reversed() where (year, fields.month, fields.day) >= (start.year, start.month, start.day) {
                fields.era = start.era
                fields.year = year - start.year + 1
                break
            }
        case "coptic":
            // The era 1 is from the year 1. Before it, the years count back from 1.
            set(&fields, Date.fromRataDie(day, calendar: Coptic()), related: 284)
            fields.era = fields.extendedYear > 0 ? 1 : 0
            fields.year = fields.extendedYear > 0 ? fields.extendedYear : 1 - fields.extendedYear
        case "ethiopic":
            // The era 1 (of the incarnation) is from the year 1. Before it, the era 0 counts 5500 years more.
            set(&fields, Date.fromRataDie(day, calendar: Ethiopian()), related: 8)
            fields.era = fields.extendedYear > 0 ? 1 : 0
            fields.year = fields.extendedYear > 0 ? fields.extendedYear : fields.extendedYear + 5500
        case "ethiopic-amete-alem":
            // One era, 5500 years before the era of the incarnation.
            set(&fields, Date.fromRataDie(day, calendar: Ethiopian()), related: 8)
            fields.era = 0
            fields.year = fields.extendedYear + 5500
        case "indian":
            set(&fields, Date.fromRataDie(day, calendar: Indian()), related: 79)
        case "persian":
            set(&fields, Date.fromRataDie(day, calendar: Persian()), related: 622)
        case "hebrew":
            let date = Date.fromRataDie(day, calendar: Hebrew())
            set(&fields, date, related: -3760)
            // The names of CLDR: 1 to 5, then Adar I (a leap month, item 5), Adar (item 6), and Nisan to Elul (items 7 to 12).
            // In a leap year Adar has the name Adar II (item 13). The number of a month is its place in the year.
            let month = date.month
            if month.isLeap {
                fields.monthName = 5
            } else if month.number <= 5 {
                fields.monthName = Int(month.number) - 1
            } else {
                fields.monthName = Int(month.number)
            }
            if month.number == 6 && !month.isLeap && date.isInLeapYear { fields.monthName = 13 }
        case "islamic-civil":
            set(&fields, Date.fromRataDie(day, calendar: IslamicCivil()), related: 0)
            fields.relatedYear = gregorianYear(ofIslamic: fields.extendedYear)
        case "islamic-tbla":
            set(&fields, Date.fromRataDie(day, calendar: IslamicTabular(epoch: .thursday)), related: 0)
            fields.relatedYear = gregorianYear(ofIslamic: fields.extendedYear)
        case "islamic-umalqura":
            set(&fields, Date.fromRataDie(day, calendar: IslamicUmmAlQura()), related: 0)
            fields.relatedYear = gregorianYear(ofIslamic: fields.extendedYear)
        default:
            break
        }
        return fields
    }

    /// The date fields of a calendar of the calendar modules: one era (0), the year with no era.
    /// `related` is what to add to the year for the year of the Gregorian calendar in which it starts.
    private static func set<C: CalendarProtocol>(_ fields: inout ICUDateFields, _ date: Date<C>, related: Int) {
        let year = Int(date.extendedYear)
        fields.era = 0
        fields.year = year
        fields.extendedYear = year
        fields.month = Int(date.month.ordinal)
        fields.monthName = nil
        fields.day = Int(date.dayOfMonth)
        fields.dayOfYear = Int(date.dayOfYear)
        fields.relatedYear = year + related
    }

    /// The Gregorian year in which an Islamic year starts, as ICU4C estimates it.
    static func gregorianYear(ofIslamic year: Int) -> Int {
        var shift = 0
        if year >= 1397 {
            let cycle = (year - 1397) / 67, offset = (year - 1397) % 67
            shift = 2 * cycle + (offset >= 33 ? 1 : 0)
        } else {
            let cycle = (year - 1396) / 67 - 1, offset = -(year - 1396) % 67
            shift = 2 * cycle + (offset <= 33 ? 1 : 0)
        }
        return year + 579 - shift
    }
}
