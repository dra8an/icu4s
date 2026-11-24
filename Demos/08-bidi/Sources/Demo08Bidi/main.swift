// Bidi: right-to-left text in display order (Demos/build.py; decision 180).
import Bidi

let text = "Order שלום 123 done"
let bidi = BidiResolver().resolve(text, direction: .leftToRight)
let line = text.startIndex..<text.endIndex
print(bidi.reordered(line))
print(bidi.runs(line).map { "\($0.isRightToLeft ? "RTL" : "LTR"): \(text[$0.range])" })
