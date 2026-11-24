// M2: units, relative dates, lists: the app of ../Sources/DemoM2UnitsRelativeLists, against the shared library (Demos/build.py).
import DemoM2UnitsRelativeListsKit

let distances = [DecimalNumber("5.2")!, DecimalNumber("12")!, DecimalNumber("0.8")!].map { UnitsFormatter(unit: "kilometer", locale: .de).format($0) }
print(ListPatternFormatter(locale: .de).format(distances))
print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .de).format(DecimalNumber(1)))
print(UnitConversion.tables.convert(10, from: "kilometer", to: "mile")!)
