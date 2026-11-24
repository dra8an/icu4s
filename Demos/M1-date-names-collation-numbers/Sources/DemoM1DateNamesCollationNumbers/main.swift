// M1: a date, display names, collation, numbers (Demos/build.py; decision 180).
import Core
import Dates
import DateTimeFormats
import DisplayNames
import Collation
import Numbers
import Currencies

let now = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long).withTime(), locale: .de).format(now))
let countries = RegionNames.regions.names(inLocaleIdentifier: "de")
let names = ["FR", "AT", "JP", "DE", "CH"].map { countries[$0] ?? $0 }
print(names.sorted(by: Collator(locale: .de).areInIncreasingOrder))
print(LanguageNames.table.names(in: .de).name(for: "fr") ?? "?")
print(DecimalFormatter(locale: .de).format(DecimalNumber("1234567.891")!), CurrencyFormatter(currency: .chf, locale: .de).format(DecimalNumber("19.90")!))
