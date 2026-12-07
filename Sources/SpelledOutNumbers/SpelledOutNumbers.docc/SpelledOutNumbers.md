# ``SpelledOutNumbers``

Numbers in words: "one thousand two hundred thirty-four", "einundzwanzigste", "twenty-first", "nineteen ninety-nine".

## Overview

`SpelledOutNumberFormatter` writes a number in words with the spell-out rules of CLDR, as ICU4C's
`RuleBasedNumberFormat` (the bar, compared in every locale by `Scripts/verify-icu4c.sh spellout`). A style says what
the number is written as: a cardinal number, an ordinal number, a year, a number as it is counted, or an ordinal
number in digits ("21st"). Where the locale's rules have them, a grammatical gender and case choose the form
("una" for a feminine one in Spanish); a locale without that form takes the plain one. The initializer gives nil for a
style the locale has no rules for.

```swift
import SpelledOutNumbers

print(SpelledOutNumberFormatter(locale: .en)!.format(1234))   // one thousand two hundred thirty-four
print(SpelledOutNumberFormatter(.ordinal, locale: .en)!.format(21))   // twenty-first
print(SpelledOutNumberFormatter(.year, locale: .en)!.format(1999))   // nineteen ninety-nine
print(SpelledOutNumberFormatter(.digitsOrdinal, locale: .en)!.format(123))   // 123rd
print(SpelledOutNumberFormatter(.cardinal, gender: .feminine, locale: .es)!.format(1))   // una
print(SpelledOutNumberFormatter(capitalization: .beginningOfSentence, locale: .fr)!.format(71))   // Soixante-et-onze
```

A number with a fraction is written as the rules write it ("one point five"). A `DecimalNumber` goes in through the
product SpelledOutDecimalNumbers, which writes a whole number beyond 64 bits with the locale's decimal format, as ICU4C;
this product does not depend on Numbers.

The caller's own rules, in ICU4C's syntax of `RuleBasedNumberFormat`, are read by the same reader:
`SpelledOutNumberFormatter(rules:set:capitalization:locale:)` throws `SpelledOutNumberFormatter.RuleError` (naming the
rule) for rules it cannot read, and a number takes at most 20,000 rules, so that rules that call each other without
end cannot hang the app.

```swift
import SpelledOutNumbers

let rules = "%spellout: -x: minus >>; 0: zero; 1: one; 2: two; 3: three; 10: ten[ and >>]; 100: << hundred[ >>];"
print(try! SpelledOutNumberFormatter(rules: rules, locale: "en").format(213))   // two hundred ten and three
```

### Data

The spell-out and ordinal rules of the locale (the kind numbers/spellout: 99 locales of CLDR have rules; all the sets
of a locale ship together, 1.2 KB for ja, 8.4 KB for de, 69 KB for ru), its plural rules and number symbols. A German
app that spells out numbers: 15,268 bytes of data. Other locales take the rules of their parents, as CLDR's
inheritance; root's rules write the number in digits.
