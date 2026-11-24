// Prices: currencies, compact numbers, percent: the app of ../Sources/Demo02Prices, against the shared library (Demos/build.py).
import Demo02PricesKit

let price = DecimalNumber("1234.5")!.paddedEnd(-2)
print(CurrencyFormatter(currency: .eur, locale: .de).format(price))
print(CurrencyFormatter(currency: .usd, width: .long, locale: .en).format(price))
print(CompactDecimalFormatter(locale: .en).format(DecimalNumber("1234567")!))
print(CompactDecimalFormatter(locale: .de, long: true).format(DecimalNumber("2500000")!))
print(PercentFormatter(locale: .de).format(DecimalNumber("12.5")!))
