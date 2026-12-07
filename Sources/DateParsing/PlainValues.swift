// The plain values from their machine forms, as ICU4X's `Date::try_from_str`, `DateTime::try_from_str` and
// `Time::try_from_str` (overnight T20, decision 227).

import CalendarCore

extension PlainDate {
    /// The date of a text in ISO 8601 as RFC 9557 extends it ("2025-01-05", "20250105", "+002025-01-05",
    /// "2025-01-05T10:07:03+01:00[Europe/Berlin][u-ca=hebrew]"), in `calendar`; nil if the text is not in the form, or
    /// if its calendar annotation ("[u-ca=hebrew]") names another calendar than `calendar` (by its identifier of BCP 47:
    /// "gregory", "hebrew"). The date in the text is ISO's; a time, an offset and a zone in it are read and not used.
    public init?(iso8601 text: String, calendar: C) {
        guard let date = ISOText(text, time: false)?.date(calendar: calendar) else { return nil }
        self = date
    }
}

extension PlainTime {
    /// The time of a text in ISO 8601 ("10:07:03.5", "T10:07", "100703", "10:07:03+01:00[Europe/Berlin]"); nil if the
    /// text is not in the form, if it could be a month and day or a year and month too ("1214", "2021-12": Temporal's
    /// rule), or if its fraction of a second has more than 9 digits. A leap second (":60") is 59. An offset and a zone in
    /// the text are read and not used.
    public init?(iso8601 text: String) {
        guard let time = ISOText(text, time: true)?.time else { return nil }
        self = time
    }
}

extension PlainDateTime {
    /// The date and time of a text in ISO 8601 as RFC 9557 extends it ("2025-01-05T10:07:03.5", "2025-01-05 10:07",
    /// "20250105T100703[u-ca=hebrew]"), in `calendar`; nil if the text is not in the form, has no time, has more than 9
    /// digits of a second's fraction, or names another calendar than `calendar`. An offset and a zone in the text are
    /// read and not used.
    public init?(iso8601 text: String, calendar: C) {
        guard let read = ISOText(text, time: false), let date = read.date(calendar: calendar), let time = read.time else { return nil }
        self.init(date: date, time: time)
    }
}
