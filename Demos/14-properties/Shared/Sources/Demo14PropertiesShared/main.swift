// Unicode properties and sets: the app of ../Sources/Demo14Properties, against the shared library (Demos/build.py).
import Demo14PropertiesKit

let greekCapitals = try! UnicodeSet(pattern: "[[:Greek:]&[:Lu:]]")
print(greekCapitals.count, greekCapitals.contains("Ω"))
print(EnumeratedProperty.script.value("α") == .greek, BinaryProperty.alphabetic.contains("7"))
print(try! UnicodeSet(pattern: "[[:L:]-[:Latin:]&[\\u0000-\\u00FF]]").pattern)
