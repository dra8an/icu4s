// The fields of a point in time in each calendar that this version has.
// ICU4C builds the Buddhist, ROC, Japanese and ISO 8601 calendars on its Gregorian calendar
// (with the Julian calendar before 1582), and so does this file.

enum CalendarSystem {
    /// The calendars with fields in this version.
    static let supported: Set<String> = ["gregorian", "iso8601", "buddhist", "roc", "japanese"]

    /// The eras of the Japanese calendar that CLDR 49 has: the number of the era and its first day.
    /// Before the first one, the Japanese calendar has the eras of the Gregorian calendar (0 and 1).
    static let japaneseEras: [(era: Int, year: Int, month: Int, day: Int)] = [
        (232, 1868, 10, 23), (233, 1912, 7, 30), (234, 1926, 12, 25), (235, 1989, 1, 8), (236, 2019, 5, 1),
    ]

    static func fields(calendar: String, secondsSince1970: Double, offset: Int) -> ICUDateFields {
        var fields = GregorianCalendar.fields(secondsSince1970: secondsSince1970, offset: offset)
        let year = fields.extendedYear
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
        default:
            break
        }
        return fields
    }
}
