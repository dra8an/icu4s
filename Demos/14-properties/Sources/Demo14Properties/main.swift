// Unicode properties and sets (Demos/build.py; decision 180).
import UnicodeProperties
import UnicodeSets

let greekCapitals = try! UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]")
print(greekCapitals.count, greekCapitals.contains("Ω"))
print(EnumeratedProperty.script.value("α") == .greek, BinaryProperty.alphabetic.contains("7"))
print(try! UnicodeSet(pattern: "[[:L:]-[:Latin:]&[\\u0000-\\u00FF]]").pattern)
