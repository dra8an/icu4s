// Relative dates and times (Demos/build.py; decision 180).
import Numbers
import RelativeDates

print(RelativeTimeFormatter(unit: .day, numeric: .auto, locale: .en).format(DecimalNumber(-1)))
print(RelativeTimeFormatter(unit: .day, locale: .de).format(DecimalNumber(3)))
print(RelativeTimeFormatter(unit: .hour, width: .short, locale: .de).format(DecimalNumber(-2)))
