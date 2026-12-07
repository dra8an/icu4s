# ``CurrencyParsing``

Amounts of money read back as `CurrencyFormatter` writes them: `CurrencyParser`.

## Overview

`CurrencyParser(currency:locale:)` reads an amount and its currency, strictly, as ICU4C's `DecimalFormat` with
`setLenient(false)` and `parseCurrency`: where the pattern has its currency, the formatter's currency by its symbol or
its ISO code, or any currency of the locale's data by its symbol, its ISO code or its name ("12,50 US-Dollar"). The
result is the number and the currency's ISO code. A product of its own: an app that only formats amounts carries none of
it.

```swift
import Numbers
import Currencies
import CurrencyParsing

let parser = CurrencyParser(currency: "EUR", locale: "de")
print(parser.parse("1.234,50\u{A0}€")!.amount)   // 1234.5
print(parser.parse("12,00\u{A0}$")!.currency)   // USD
```

### Data

The number and currency data of the locale: the currencies that the app's data has, with their symbols and names.
