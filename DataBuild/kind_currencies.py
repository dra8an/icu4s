"""The kind currencies: the symbols and the names of currencies in each locale, and how each currency is rounded.

From common/main of CLDR (numbers/currencies, and the unit patterns of numbers/currencyFormats) and from
common/supplemental/supplementalData.xml (currencyData/fractions).

A key is 32 bits: currency (16 bits), set (8 bits), item (8 bits).

    currency    0 for what belongs to no currency; else 1 + the 3 letters of the code as a number in base 26
                ("AAA" is 1, "USD" is 1 + 20 * 676 + 18 * 26 + 3)
    set 0       the symbol of the currency: item 0 the symbol ("$", "US$"), 1 the narrow symbol, 2 the formal
                symbol, 3 the variant symbol
    set 1       the name of the currency ("US Dollar")
    set 2       the name of the currency with a number: the item is the plural form (0 zero, 1 one, 2 two,
                3 few, 4 many, 5 other): "US dollar", "US dollars"
    set 3       what a few currencies have of their own in a locale: item 0 the number pattern, 1 the decimal
                separator, 2 the group separator (the Portuguese escudo is written "1$50"). An empty text
                says "nothing of its own": see below.
    set 4, currency 0   the pattern that joins a number and the name of a currency ("{0} {1}"), by plural form
    In root only:
    set 5       how the currency is rounded: "digits,rounding,cashDigits,cashRounding" ("2,0,2,0": 2 digits after
                the decimal point; "2,5,..." rounds to 0.05). Only the currencies that are not "2,0,2,0".
                The currency 0 has the value for the currencies that are not named.
    sets 6 to 8, currency 0     the currency of a region ("EUR" for DE): the first currency of the region in
                currencyData/region, as ICU4C takes it. The region is a number, 26 * first letter + second letter;
                the set is 6 + number / 256, the item is number % 256. A cut by locales keeps the regions of
                the locales that are asked for.

The set 3 follows the data of ICU4C, where a currency of a locale is one list: the symbol, the name, and
sometimes a third part with the pattern and the 2 separators.
- A locale with a pattern for a currency and no separators for it has its own separators for numbers in the
  third part. English of Europe has a pattern for the euro; so the euro has "." and "," also in English of
  Belgium, where a number has "," and ".".
- A locale with a symbol or a name for a currency, and no third part, hides the third part of its parents.
  Portuguese of Cape Verde has a symbol for the escudo; so it does not have the "$" of Portuguese of Portugal.
  The table has an empty text there.

The set 4 is from the patterns of the default numbering system of the locale, as in the data of ICU4C.
(Burmese has "{1} {0}" for the system "latn", but its default system is "mymr": it has the pattern of root.)

No section.
"""
import os
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

SYMBOLS = {None: 0, "narrow": 1, "formal": 2, "variant": 3}
PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5}
OWN = {"pattern": 0, "decimal": 1, "group": 2}


code_of = tables.currency_code


def key(currency, a_set, item=0):
    return (code_of(currency) if currency else 0) << 16 | a_set << 8 | item


class Currencies:
    kind = "currencies"

    def __init__(self, cldr_folder, numbers):
        self.numbers = numbers          # the kind numbers: the default numbering systems and the separators
        self.unit_patterns = {}         # locale -> numbering system -> {plural form: pattern}
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0, "bad code": 0}
        self.root = {}
        supplemental = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "supplementalData.xml")).getroot()
        for info in supplemental.findall("./currencyData/fractions/info"):
            digits, rounding = info.get("digits"), info.get("rounding")
            value = "%s,%s,%s,%s" % (digits, rounding, info.get("cashDigits", digits), info.get("cashRounding", rounding))
            if info.get("iso4217") == "DEFAULT":
                self.root[key(None, 5)] = value
            else:
                self.root[key(info.get("iso4217"), 5)] = value
        for region in supplemental.findall("./currencyData/region"):
            first = region.find("currency")
            region_key = tables.currency_region_key(region.get("iso3166"))
            if first is not None and region_key is not None:
                self.root[region_key] = first.get("iso4217")
        if key(None, 5) not in self.root:
            sys.exit("the currency data has no default for the digits of a currency")

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})
        if locale != "und" and root.find("./numbers/currencyFormats/currencySpacing") is not None:
            sys.exit("%s has rules of its own for the space between a currency and a number: the library has those of root in its code" % locale)
        for formats in root.findall("./numbers/currencyFormats"):
            for element in formats.findall("unitPattern"):
                if cldr.usable(element, self.skipped):
                    self.unit_patterns.setdefault(locale, {}).setdefault(formats.get("numberSystem"), {})[PLURALS[element.get("count")]] = element.text or ""
        for currency in root.findall("./numbers/currencies/currency"):
            name = currency.get("type")
            if code_of(name) is None:
                self.skipped["bad code"] += 1
                continue
            for element in currency:
                if element.tag == "symbol":
                    if element.get("alt") in SYMBOLS and cldr.usable(element, self.skipped, alt_is_part_of_the_name=True):
                        entries[key(name, 0, SYMBOLS[element.get("alt")])] = element.text or ""
                elif element.tag == "displayName":
                    if element.get("count") and element.text == cldr.INHERIT and element.get("draft") not in cldr.SKIPPED_DRAFTS:
                        # A name for a plural form with the "inherit" mark: see finish.
                        entries[key(name, 2, PLURALS[element.get("count")])] = cldr.INHERIT
                        continue
                    if not cldr.usable(element, self.skipped):
                        continue
                    if element.get("count"):
                        entries[key(name, 2, PLURALS[element.get("count")])] = element.text or ""
                    else:
                        entries[key(name, 1)] = element.text or ""
                elif element.tag in OWN:
                    if cldr.usable(element, self.skipped):
                        entries[key(name, 3, OWN[element.tag])] = element.text or ""

    def number_value(self, locales, locale, a_key):
        """A value of the kind numbers for a locale: of the locale, or of its parents."""
        for step in locales.chain(locale):
            if a_key in self.numbers.own.get(step, {}):
                return self.numbers.own[step][a_key]
        return None

    def resolve_name(self, locales, origin, currency, plural, first):
        """What CLDR gives for the name of a currency with a number: the locales from `first` up; then the name
        for "other", from `origin` up; then the name with no number, from `origin` up."""
        for a_key, start in ((currency << 16 | 2 << 8 | plural, first), (currency << 16 | 2 << 8 | 5, origin), (currency << 16 | 1 << 8, origin)):
            for step in locales.chain(start):
                value = self.own.get(step, {}).get(a_key)
                if value is not None and value != cldr.INHERIT:
                    return value
        return None

    def finish(self, locales):
        self.own["und"].update(self.root)
        # A name for a plural form with the "inherit" mark is not the same as no name: the mark of Norwegian for
        # "other" stands for the Norwegian name with no number, also in Nynorsk, which has another name with no
        # number. The table has the name that the mark stands for, as the data of ICU4C has it.
        resolved = {}
        for locale, entries in self.own.items():
            if locale not in locales.parents:
                continue
            # Only for a currency that has a name of its own for another plural form in this locale: the data of
            # ICU4C has no entry for a currency with nothing but marks.
            explicit = {a_key >> 16 for a_key, value in entries.items() if a_key >> 8 & 0xFF == 2 and value != cldr.INHERIT}
            for a_key, value in entries.items():
                if value == cldr.INHERIT:
                    parent = locales.parents[locale]
                    use = parent and a_key >> 16 in explicit
                    resolved[(locale, a_key)] = self.resolve_name(locales, locale, a_key >> 16, a_key & 0xFF, parent) if use else None
        for (locale, a_key), value in resolved.items():
            if value is None:
                del self.own[locale][a_key]
            else:
                self.own[locale][a_key] = value
        for locale in list(self.own):
            if locale not in locales.parents:
                continue
            entries = self.own[locale]
            system = self.number_value(locales, locale, tables.number_key(None, 0, 0)) or "latn"
            # The patterns that join a number and a name: those of the default numbering system.
            for plural, pattern in self.unit_patterns.get(locale, {}).get(system, {}).items():
                entries[key(None, 4, plural)] = pattern
            # A currency with a pattern or a separator of its own: the 3 parts, with the separators of the locale.
            separators = [self.number_value(locales, locale, tables.number_key(system, 2, item))
                          or self.number_value(locales, locale, tables.number_key("latn", 2, item)) for item in (0, 1)]
            currencies = {a_key >> 16 for a_key in entries if a_key >> 16 and a_key >> 8 & 0xFF in (0, 1, 3)}
            for currency in currencies:
                has_own = [currency << 16 | 3 << 8 | item in entries for item in range(3)]
                if any(has_own):
                    for item, separator in ((1, separators[0]), (2, separators[1])):
                        entries.setdefault(currency << 16 | 3 << 8 | item, separator)
                elif (currency << 16 | 0) in entries or (currency << 16 | 1 << 8) in entries:
                    # A symbol or a name, and nothing else: this hides what the parents have of their own.
                    for item in range(3):
                        if any(currency << 16 | 3 << 8 | item in self.own.get(step, {}) for step in list(locales.chain(locale))[1:]):
                            entries[currency << 16 | 3 << 8 | item] = ""
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("currencies: %d values read, skipped: %s" % (sum(len(v) for v in self.own.values()), self.skipped))
        return table
