// M4: numbers, currencies, messages, a non-Gregorian calendar: the app of ../Sources/DemoM4MoneyMessagesHebrew, against the shared library (Demos/build.py).
import DemoM4MoneyMessagesHebrewKit

let total = CurrencyFormatter(currency: .ils, locale: .he).format(DecimalNumber("249.90")!)
let message = try! MessageFormat("{items, plural, one {פריט אחד} other {# פריטים}}: {total}", locale: .he)
print(try! message.format(named: ["items": .int(3), "total": .string(total)]))
let day = ZonedDateTime(secondsSince1970: 1_763_904_800, zone: "Asia/Jerusalem", calendar: Hebrew())
print(DateTimeFormatter(DateFieldSet.yearMonthDay(.long), calendar: .hebrew, locale: .he).format(day))
