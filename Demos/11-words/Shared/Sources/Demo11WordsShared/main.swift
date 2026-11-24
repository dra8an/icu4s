// Segmentation and case mapping: the app of ../Sources/Demo11Words, against the shared library (Demos/build.py).
import Demo11WordsKit

let text = "the quick ĳsselmeer fox. it jumps!"
let words = WordSegmenter(locale: .nl)
print(words.segments(text).filter { $0.type != .none }.map { String(text[$0.range]) })
print(CaseMapper().uppercase("Straße und Fluss", locale: "de"))
print(TitlecaseMapper().titlecase(text, boundaries: words.segment(text), locale: "nl"))
print(LineSegmenter(locale: .en).segment(text).count, "line break opportunities")
