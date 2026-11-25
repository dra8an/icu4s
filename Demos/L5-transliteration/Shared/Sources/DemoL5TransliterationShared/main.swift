// Growth ladder: numbers + dates + display-names + collation + transliteration: the app of ../Sources/DemoL5Transliteration, against the shared library (Demos/build.py).
import DemoL5TransliterationKit

print(DecimalFormatter(locale: .de).format(DecimalNumber("1234.5")!))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), locale: .de).format(ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())))
print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: "fr") ?? "?")
print(["Öl", "Ofen"].sorted(by: Collator(locale: .de).areInIncreasingOrder))
print(try! Transliterator(.greekLatin).transliterate("Αθήνα"))
