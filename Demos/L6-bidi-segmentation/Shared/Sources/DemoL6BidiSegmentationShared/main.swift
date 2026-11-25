// Growth ladder: numbers + dates + display-names + collation + transliteration + bidi-segmentation: the app of ../Sources/DemoL6BidiSegmentation, against the shared library (Demos/build.py).
import DemoL6BidiSegmentationKit

print(DecimalFormatter(locale: .de).format(DecimalNumber("1234.5")!))
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), locale: .de).format(ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Europe/Berlin", calendar: Gregorian())))
print(CodeNames(languages: DisplayNameOptions(), locale: .de).name(for: "fr") ?? "?")
print(["Öl", "Ofen"].sorted(by: Collator(locale: .de).areInIncreasingOrder))
print(try! Transliterator(.greekLatin).transliterate("Αθήνα"))
print(BidiResolver().resolve("abc שלום").paragraphs.count, WordSegmenter(locale: .de).segment("Guten Tag").count)
