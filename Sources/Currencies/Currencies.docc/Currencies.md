# ``Currencies``

Amounts of money: the symbols, the names and the digits of a currency in a locale (`CurrencyFormatter`).

## Overview

Amounts of money, as ICU4X's CurrencyFormatter: the currency's symbol, narrow symbol or name in the locale,
with the locale's pattern and the plural form of the name. The number is rounded to the currency's digits (2 for
the euro, none for the yen) and padded with zeros, as ICU4C and ICU4X do.

```swift
import Numbers
import Currencies

print(CurrencyFormatter(currency: .eur, locale: .de).format(DecimalNumber("1234.5")!))   // 1.234,50 €
print(CurrencyFormatter(currency: .usd, width: .long, locale: .en).format(DecimalNumber("3.00")!))   // 3.00 US dollars
```

### Data

The numbers of the locale, the currencies that the code names (currencies, with the key currency), and the plural
rules. A currency known only at run time ships those of the regions of the app's locales, unless `icu-data.json`
lists them: `{"keys": {"currency": ["EUR", "USD"]}}`.
