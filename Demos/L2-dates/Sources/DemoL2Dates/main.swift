// Growth ladder: numbers + dates (Demos/build.py; decision 180).
import Dates
import Numbers
import Core
import DateTimeFormats

print(DecimalFormatter(locale: .de).format(DecimalNumber("1234.5")!))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), locale: .de).format(ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())))
