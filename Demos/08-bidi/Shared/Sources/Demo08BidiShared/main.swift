// Bidi: right-to-left text in display order: the app of ../Sources/Demo08Bidi, against the shared library (Demos/build.py).
import Demo08BidiKit

let text = "Order שלום 123 done"
let bidi = BidiResolver().resolve(text, direction: .leftToRight)
let line = text.startIndex..<text.endIndex
print(bidi.reordered(line))
print(bidi.runs(line).map { "\($0.isRightToLeft ? "RTL" : "LTR"): \(text[$0.range])" })
