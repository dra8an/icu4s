// Growth ladder: numbers + dates: the app of ../Sources/DemoL2Dates, against the shared library (Demos/build.py).
import DemoL2DatesKit

print(DecimalFormatter(locale: .de).format(DecimalNumber("1234.5")!))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), locale: .de).format(ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())))
