// Relative dates and times: the app of ../Sources/Demo03Relative, against the shared library (Demos/build.py).
import Demo03RelativeKit

print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .en).format(DecimalNumber(-1)))
print(RelativeTimeFormatter(unit: .day, locale: .de).format(DecimalNumber(3)))
print(RelativeTimeFormatter(unit: .hour, width: .short, locale: .de).format(DecimalNumber(-2)))
