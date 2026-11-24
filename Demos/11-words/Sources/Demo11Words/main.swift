// Segmentation and case mapping (Demos/build.py; decision 180).
import Segmentation
import CaseMapping

let text = "the quick ĳsselmeer fox. it jumps!"
let words = WordSegmenter(locale: .nl)
print(words.segments(text).filter { $0.type != .none }.map { String(text[$0.range]) })
print(CaseMapper().uppercase("Straße und Fluss", locale: "de"))
print(TitlecaseMapper().titlecase(text, boundaries: words.segment(text), locale: "nl"))
print(LineSegmenter(locale: .en).segment(text).count, "line break opportunities")
