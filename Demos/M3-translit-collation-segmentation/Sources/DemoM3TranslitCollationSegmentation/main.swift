// M3: transliteration, collation, segmentation (Demos/build.py; decision 180).
import Transliteration
import Collation
import Segmentation

let cities = ["Москва", "Санкт-Петербург", "Новосибирск", "Казань"]
let latin = try! Transliterator(.cyrillicLatin)
let sorted = cities.sorted(by: Collator(locale: .ru).areInIncreasingOrder)
print(sorted.map { latin.transliterate($0) })
let text = sorted.joined(separator: " ")
print(WordSegmenter(locale: .ru).segment(text).count, "word boundaries")
