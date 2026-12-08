"""The data set: one list of locales, shared by a table for each kind.

A data set is what one app, or one shared library, ships: the list of its locales and one
table for each kind. A pack file holds a data set. In an app, the list and each table are
one C symbol each.

Format 3. All numbers are little-endian.

The list of locales (symbol icu4s_locales_v1):

    offset  size  field
    0       4     magic "I4SL"
    4       2     format version (3)
    6       2     reserved (0)
    8       4     length of the list in bytes
    12      4     number of locales
    16      4     stamp: the CRC-32 of the records and the identifiers
    20      4     offset of the records
    24      4     offset of the identifiers
    28      4     length of the identifiers

    records, sorted by the bytes of the locale identifier, 4 bytes each:
        2  offset of the identifier (BCP 47, root is "und")
        2  index of the parent locale (0xFFFF for none)
    identifiers: each is a length of 8 bits and UTF-8 bytes

    A locale is in the list when a table has entries for it, or when it is a helper record: a
    locale with no entries in any table, kept so that a lookup of its identifier starts at the
    right parent, or can say that its data is complete.

A table (one symbol for each kind, for example icu4s_dates_names_v1):

    offset  size  field
    0       4     magic "I4SK"
    4       2     format version (3)
    6       2     kind code (1 = names/regions, 2 = dates/names, 3 = numbers, 4 = dates/patterns, 5 = zones/rules,
                  6 = zones/names, 7 = plurals, 8 = numbers/compact, 9 = currencies, 10 = units,
                  11 = units/conversion, 12 = names/languages, 13 = names/scripts, 14 = names/locales, 15 = converters, 16 = converters/names,
                  17 = dates/relative, 18 = dates/intervals, 19 = regions/preferences)
    8       4     length of the table in bytes
    12      4     stamp of the list of locales that the table belongs to
    16      4     number of locales that have entries in this table
    20      4     number of entries
    24      4     offset of the locale indexes
    28      4     offset of the first entries
    32      4     offset of the keys
    36      4     offset of the text references
    40      4     offset of the text pool
    44      4     length of the text pool
    48      4     size of one key in bytes (2 or 4)
    52      4     offset of the section of the kind (0 when the kind has none)
    56      4     length of the section of the kind
    60      4     offset of the "not complete" bits (0 when the table has the full data)

    locale indexes: for each locale with entries, its index in the list (16 bits), sorted
    first entries: for each of those locales, the index of its first entry (32 bits),
        and one more number at the end: the number of entries
    keys: one key for each entry, sorted inside each locale
    text references: one 32 bit offset into the text pool for each entry
    text pool: each text is a 16 bit length and UTF-8 bytes. Equal texts are stored once.
        In the kinds of LARGE_VALUE_KINDS (converters), the length has 32 bits.
    "not complete" bits: one bit for each locale of the list. The bit is set when a cut
        removed a part of the data that this locale has in this kind.

A locale holds only the entries that differ from what its parent gives for the same key.
A lookup tries the locale, then its parent, and so on. The parents are in the list.

What a kind adds: the meaning of a key, and its section.

names/regions: a key is 16 bits.
        2 letters: (first - 'A') * 26 + (second - 'A')        "DE" -> 82
        3 digits:  676 + the number                           "001" -> 677
    No section.

dates/names: a key is 32 bits: calendar (8 bits), set (8 bits), item (16 bits).
        calendar  the code of the calendar, see CALENDARS
        set       type * 8 + context * 4 + width
                  type: 0 months, 1 days, 2 quarters, 3 eras, 4 day periods
                  context: 0 format, 1 stand-alone
                  width: 0 wide, 1 abbreviated, 2 narrow, 3 short
        item      months: 0 to 12 for the months 1 to 13, 13 for the month 7 of a leap year (Hebrew)
                  days: 0 Sunday to 6 Saturday. quarters: 0 to 3. eras: the number of the era.
                  day periods: 0 am, 1 pm, 2 midnight, 3 noon, 4 morning1, 5 afternoon1, 6 evening1,
                  7 night1, 8 morning2, 9 afternoon2, 10 evening2, 11 night2
        calendar 0 is for what belongs to no calendar. Its set 0, item 0 is the rule that says
        which day period an hour is in: 26 letters. Letter 1 is M when the locale has "midnight",
        letter 2 is N when it has "noon", else "-". Then one letter for each hour from 0 to 23:
        "a" + the item of its day period. The text is empty when the locale has no rule.
        Its set 0, item 1 is the week rule of the locale: 2 digits. The first day of the week
        (0 Sunday to 6 Saturday), and how many days of a year its first week must have (1 to 7).
        Its set 0, item 2 is the hour cycle of the locale, for skeletons: the preferred hour letter
        and the allowed forms, "H|H h hB".
        Its set 0, item 3 is the plural rules for ordinal numbers of the locale, as in the kind plurals, for
        the day of a month as a name ("1st"). Only the locales with such names have it.
        Its set 0, item 4 is the calendars that the region of the locale prefers, in order ("persian gregorian
        islamic islamic-civil islamic-tbla" for "fa", whose likely region is IR). The first is the calendar of the
        locale when the identifier names none.
        Its set 0, item 5 is how names start in a list or menu and alone (CLDR's contextTransforms), for a
        locale that has such a table; the others inherit the table of the nearest locale, as in ICU4C. One digit
        for each usage type of CAPITALIZATION_USAGES: 1 a capital in a list or menu, 2 alone, 3 both, 0 neither.
        Its set 0, item 6 is the same digit for the usage "relative" (the relative date styles: "today"), for a
        locale whose table has it; the others inherit it item by item, as ICU4C reads it by its path.
        Its set 0, item 7 is "1" in an alias record (ICU's "iw", and the identifiers that ICU4C sends at run time
        to another locale, "zh-US" to "zh-Hant"): the record is another name of its parent. Only the record's own
        entry counts, not an inherited one.
        Its set 1 is the names of the fields of a date ("year", "month"), for a skeleton with a field
        that no pattern of the locale has. The item is the number of the field in ICU: 0 era, 1 year,
        2 quarter, 3 month, 4 week of year, 5 week of month, 6 weekday, 7 day of year, 8 weekday of
        month, 9 day, 10 day period, 11 hour, 12 minute, 13 second, 15 zone.
    Section:
        4  the calendars that the table has in full: bit n is set for the calendar with the code n
        4  number of fallbacks
        fallbacks, sorted, 4 bytes each: 2 bytes "calendar * 256 + set" from, 2 bytes to
    A lookup of (calendar, set, item) in a locale tries the locale and its parents. When none has
    the key, and the set has a fallback, the lookup starts again at the same locale with the
    set of the fallback. This is the rule of CLDR for an alias.
    A fallback whose "from" has the bit 128 of the set is an inheritance: when the lookup of the
    set (the same number without the bit) found nothing, also through its fallbacks, the lookup
    starts again with the target. The Japanese calendar inherits the eras of the Gregorian
    calendar in this way: the era 1 of the Japanese calendar is the era 1 of the Gregorian calendar.

dates/patterns: a key is 32 bits: calendar (8 bits), set (8 bits), item (16 bits), as in dates/names.
        set       0 date formats, 1 time formats, 2 date-time formats, 3 date-time formats "at time",
                  4 date-time formats "relative", 5 skeleton patterns, 6 append items
        item      sets 0 to 4: 0 full, 1 long, 2 medium, 3 short
                  set 5: the index of the skeleton in the list of strings of the section
                  set 6: the index of the request, see APPEND_ITEMS
        text      the pattern. When CLDR gives numbering systems for it (numbers="hebr"), the
                  pattern, then U+001F, then that text.
    Section: as in dates/names, and then the list of strings:
        4  number of strings
        2 for each string: its offset from the start of the offsets
        the strings: each is a length of 8 bits and UTF-8 bytes
    A string of this kind is the identifier of a skeleton, for example "yMMMd". A skeleton
    with a plural form is "MMMMW|one".

zones/names: see DataBuild/kind_zone_names.py. The section is the list of strings: the zones and the metazones.

plurals: see DataBuild/kind_plurals.py. No section.

numbers/compact: see DataBuild/kind_compact.py. No section.

currencies: see DataBuild/kind_currencies.py. No section.
units: see DataBuild/kind_units.py. No section.
units/conversion: see DataBuild/kind_unit_conversion.py. No section.

regions/preferences: see DataBuild/kind_region_preferences.py. No section.
names/languages, names/scripts, names/locales: see DataBuild/kind_display_names.py. No section.

zones/rules: see DataBuild/kind_zone_rules.py. The values are bytes, not text. The section is the list of
    strings (as in dates/patterns, with nothing before it): the identifiers of the zones.

numbers: a key is 32 bits: numbering system (8 bits), set (8 bits), item (16 bits).
        numbering system   0 for what belongs to the locale and to no system; else see NUMBERING_SYSTEMS
        set 0, system 0    item 0: the default numbering system of the locale, for example "latn"
                           item 1 native, 2 traditional, 3 finance: the other numbering systems
                           item 4: the minimum grouping digits ("2": 1000 has no group separator, 10,000 has)
        set 1, in root     item 0: the 10 digits of the system (only for systems with digits)
        set 2              the symbols of the locale for the system: item 0 decimal, 1 group, 2 list, 3 percent sign,
                           4 plus sign, 5 minus sign, 6 approximately sign, 7 exponential, 8 superscripting exponent,
                           9 per mille, 10 infinity, 11 not a number, 12 time separator, 13 currency decimal,
                           14 currency group
                           When no locale of the chain has a symbol for the system, the symbol is the one for
                           "latn": root says so for each system that has no symbols of its own.
        set 3              the number patterns of the locale for the system: item 0 decimal, 1 percent, 2 scientific,
                           3 currency, 4 currency for accounting; 5 and 6: the same 2 with no currency sign;
                           7 and 8: the same 2 for a currency sign that is letters
        set 4, in root     where to look when no locale of the chain has a pattern (set 3) for the system:
                           "latn/3" is the item 3 of the system "latn". These are the "same as" rules of root.
        set 5              item 0: the pattern of a range of numbers ("{0}–{1}", CLDR's miscPatterns). A system
                           with none in the locale and its parents has the one of "latn", as for the symbols.
        set 6, in root     item 0: the rules of a numbering system that is written by rules ("hant", "armn"), in
                           the syntax of ICU's rule-based number format: the rule set that CLDR names for the
                           system, then the rule sets that it calls, each "%name:" and its rules ("10: ժ[>>];").
                           Only the systems that the library does not write by hand (DataBuild/kind_numbers.py).
    No section.
"""
import re
import os
import struct
import zlib

MAGIC_LIST = b"I4SL"
MAGIC_TABLE = b"I4SK"
MAGIC_PACK = b"I4SP"
FORMAT = 3
LIST_HEADER = 32
HEADER = 64
NO_PARENT = 0xFFFF

# The collation types of ICU4C (ucol_getKeywordValues), keys 0 to 13 of collation/types, in this order (the manifest's
# key "type" of collation/types; DataKit's Registry.collationTypes, the module Collation's CollationType).
COLLATION_TYPES = ["standard", "compat", "search", "traditional", "phonebook", "emoji", "eor", "unihan", "searchjl", "phonetic",
                   "dictionary", "pinyin", "stroke", "zhuyin"]

KIND_CODES = {"names/regions": 1, "dates/names": 2, "numbers": 3, "dates/patterns": 4, "zones/rules": 5, "zones/names": 6, "plurals": 7,
              "numbers/compact": 8, "currencies": 9, "units": 10, "units/conversion": 11, "names/languages": 12, "names/scripts": 13, "names/locales": 14,
              "converters": 15, "converters/names": 16, "dates/relative": 17, "dates/intervals": 18,
              "regions/preferences": 19, "lists": 20,
              "normalization": 21, "normalization/compat": 22,
              "segmentation/grapheme": 23, "segmentation/word": 24, "segmentation/sentence": 25,
              "casemap": 26, "casemap/title": 27,
              "segmentation/line": 28, "segmentation/line/styles": 29,
              "collation": 30, "collation/types": 31, "bidi": 32, "idna": 33, "spoof": 34, "alphaindex": 35, "charsetdetection": 36, "gender": 37,
              "stringprep/rfc3491": 38, "stringprep/rfc3530cs": 39, "stringprep/rfc3530csci": 40, "stringprep/rfc3530mixp": 41, "stringprep/rfc3722": 42, "stringprep/rfc3920node": 43, "stringprep/rfc3920res": 44, "stringprep/rfc4011": 45, "stringprep/rfc4013": 46, "stringprep/rfc4505": 47, "stringprep/rfc4518": 48, "stringprep/rfc4518ci": 49, "stringprep/unicode32": 50, "transliteration": 51, "unicodeset/patterns": 52, "alphaindex/english": 53, "collation/implicithan": 54,
              "segmentation/dictionaries": 55,
              "segmentation/sentence/abbreviations": 56,
              "names/person": 57,
              "locales/transforms": 58,
              "numbers/spellout": 59}
# The kinds of the Unicode properties (decision 132), one for each property: DataBuild/properties.tsv.
PROPERTY_KINDS = [line.split("\t")[1] for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "properties.tsv"), encoding="utf-8")
                  if not line.startswith("#")]
KIND_CODES.update({line.split("\t")[1]: int(line.split("\t")[0]) for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "properties.tsv"), encoding="utf-8")
                   if not line.startswith("#")})
KIND_NAMES = {code: name for name, code in KIND_CODES.items()}
KEY_SIZES = {"numbers/spellout": 2, "names/regions": 2, "dates/names": 4, "numbers": 4, "dates/patterns": 4, "zones/rules": 4, "zones/names": 4, "plurals": 2, "numbers/compact": 4, "currencies": 4, "units": 4, "units/conversion": 4, "names/languages": 4, "names/scripts": 4, "names/locales": 4, "converters": 4, "converters/names": 4, "dates/relative": 4, "dates/intervals": 4, "regions/preferences": 2, "lists": 2, "normalization": 2, "normalization/compat": 2, "segmentation/grapheme": 2, "segmentation/word": 2, "segmentation/sentence": 2, "casemap": 2, "casemap/title": 2, "segmentation/line": 2, "segmentation/line/styles": 2, "collation": 2, "collation/implicithan": 2, "collation/types": 2, "bidi": 2, "idna": 2, "spoof": 2, "alphaindex": 2, "alphaindex/english": 2, "charsetdetection": 2, "gender": 2, "stringprep/rfc3491": 2, "stringprep/rfc3530cs": 2, "stringprep/rfc3530csci": 2, "stringprep/rfc3530mixp": 2, "stringprep/rfc3722": 2, "stringprep/rfc3920node": 2, "stringprep/rfc3920res": 2, "stringprep/rfc4011": 2, "stringprep/rfc4013": 2, "stringprep/rfc4505": 2, "stringprep/rfc4518": 2, "stringprep/rfc4518ci": 2, "stringprep/unicode32": 2, "transliteration": 4, "unicodeset/patterns": 4, "segmentation/dictionaries": 2, "segmentation/sentence/abbreviations": 2, "names/person": 2, "locales/transforms": 2}
# The styles of lists (kind_lists.py), as CLDR names them. The place of a style is a part of a key: new ones go to the end.
LIST_STYLES = ["standard", "standard-short", "standard-narrow", "or", "or-short", "or-narrow", "unit", "unit-short", "unit-narrow"]

# The kinds that a cut can limit to some regions.
REGION_KINDS = {"regions/preferences"}
# The kinds that a cut can limit to some currencies.
CURRENCY_KINDS = {"currencies"}
# The kinds that a cut can limit to some units of measure.
UNIT_KINDS = {"units"}
# The prefixes of a unit, as CLDR names their patterns: 10 or 1024 to a power ("10p3" is kilo). Their place is a part of a key.
UNIT_PREFIXES = ["10p-30", "10p-27", "10p-24", "10p-21", "10p-18", "10p-15", "10p-12", "10p-9", "10p-6", "10p-3", "10p-2", "10p-1",
                 "10p1", "10p2", "10p3", "10p6", "10p9", "10p12", "10p15", "10p18", "10p21", "10p24", "10p27", "10p30",
                 "1024p1", "1024p2", "1024p3", "1024p4", "1024p5", "1024p6", "1024p7", "1024p8"]
# The grammatical cases and genders of unit patterns. Their place is a part of a key: new ones go to the end.
UNIT_CASES = ["ablative", "accusative", "dative", "elative", "ergative", "genitive", "illative", "instrumental", "locative", "oblique",
              "partitive", "prepositional", "sociative", "terminative", "translative", "vocative"]
UNIT_GENDERS = ["animate", "common", "feminine", "inanimate", "masculine", "neuter", "personal"]
UNIT_CASES_INDEX = {name: index for index, name in enumerate(UNIT_CASES)}
UNIT_GENDERS_INDEX = {name: index for index, name in enumerate(UNIT_GENDERS)}


def fnv1a(name):
    """The FNV-1a hash (32 bits) of the name's UTF-8: the numbers of names in keys fold it, each in its own way
    (TableReader.fnv1a of the module Core)."""
    value = 0x811C9DC5
    for byte in name.encode("utf-8"):
        value = ((value ^ byte) * 0x01000193) & 0xFFFFFFFF
    return value


def unit_number(name):
    """The number of a unit in a key, from its letters without the category ("meter", "kilometer-per-hour"):
    64 and up. (FNV-1a over the bytes, folded to 16 bits.) The data build stops if 2 units of CLDR get one number."""
    value = fnv1a(name)
    return 64 + ((value ^ (value >> 16)) & 0xFFFF) % 65472


def name_number(name):
    """A number of 24 bits for a name (FNV-1a over the bytes, folded). The data build stops if 2 names of one
    group get one number."""
    value = fnv1a(name)
    return (value ^ (value >> 24)) & 0xFFFFFF


# The forms of a display name (CLDR's attribute "alt"; "core" and "extension" are its attribute "menu" of a language).
# The place of a form is a part of a key: new ones go to the end.
NAME_FORMS = ["", "short", "long", "variant", "menu", "core", "extension", "stand-alone", "secondary", "official", "biot", "chagos"]


def name_number28(name):
    """A number of 28 bits for a code or a name (FNV-1a over the bytes, folded). The data build stops if 2 names of
    one kind get one number."""
    value = fnv1a(name)
    return (value ^ (value >> 28)) & 0xFFFFFFF


def script_key(code):
    """The 4 letters of a script ("Latn") as a number in base 26."""
    value = 0
    for letter in code.upper():
        value = value * 26 + ord(letter) - 65
    return value


def unit_key(unit, width, form=0, case=0, gender=0):
    return unit << 16 | width << 14 | case << 9 | gender << 6 | form


def currency_code(currency):
    """The number of a currency in a key: 1 + its 3 letters as a number in base 26. None for a text that is not 3 capital letters."""
    if len(currency) != 3 or not currency.isascii() or not currency.isalpha() or not currency.isupper():
        return None
    return 1 + (ord(currency[0]) - 65) * 676 + (ord(currency[1]) - 65) * 26 + (ord(currency[2]) - 65)


# The first of the sets of the kind currencies that have the currency of each region.
CURRENCY_REGION_SET = 6


def currency_region_key(region):
    """The key of the currency of a region ("DE") in the kind currencies. None for a region that is not 2 letters."""
    if len(region) != 2 or not region.isascii() or not region.isalpha():
        return None
    number = (ord(region[0].upper()) - 65) * 26 + (ord(region[1].upper()) - 65)
    return (CURRENCY_REGION_SET + (number >> 8)) << 8 | number & 255


def currency_name(code):
    code -= 1
    return chr(65 + code // 676) + chr(65 + code // 26 % 26) + chr(65 + code % 26)


# The year from which a zone of the cut's "recent" zones keeps its rules (decision 115).
RECENT_ZONE_YEAR = 2020


def kind_zone_rules_recent(record):
    """The record of a zone with only its recent rules (kind_zone_rules.recent_record, imported here when needed)."""
    import kind_zone_rules
    return kind_zone_rules.recent_record(record, RECENT_ZONE_YEAR)


# The kinds that a cut can limit to some time zones.
ZONE_KINDS = {"zones/rules", "zones/names"}
# The kinds whose values are bytes, not text.
BINARY_KINDS = {"zones/rules", "converters", "converters/names", "normalization", "normalization/compat", "segmentation/grapheme", "segmentation/word", "segmentation/sentence", "casemap", "casemap/title", "segmentation/line", "segmentation/line/styles", "collation", "collation/implicithan", "collation/types", "bidi", "idna", "spoof", "alphaindex", "alphaindex/english", "charsetdetection", "stringprep/rfc3491", "stringprep/rfc3530cs", "stringprep/rfc3530csci", "stringprep/rfc3530mixp", "stringprep/rfc3722", "stringprep/rfc3920node", "stringprep/rfc3920res", "stringprep/rfc4011", "stringprep/rfc4013", "stringprep/rfc4505", "stringprep/rfc4518", "stringprep/rfc4518ci", "stringprep/unicode32", "transliteration", "unicodeset/patterns", "segmentation/dictionaries", "locales/transforms"}
# The kinds whose values have a length of 32 bits (a converter can be more than 64 KB).
LARGE_VALUE_KINDS = {"converters", "converters/names", "normalization", "normalization/compat", "segmentation/grapheme", "segmentation/word", "segmentation/sentence", "casemap", "casemap/title", "segmentation/line", "segmentation/line/styles", "collation", "collation/implicithan", "collation/types", "bidi", "idna", "spoof", "alphaindex", "alphaindex/english", "charsetdetection", "stringprep/rfc3491", "stringprep/rfc3530cs", "stringprep/rfc3530csci", "stringprep/rfc3530mixp", "stringprep/rfc3722", "stringprep/rfc3920node", "stringprep/rfc3920res", "stringprep/rfc4011", "stringprep/rfc4013", "stringprep/rfc4505", "stringprep/rfc4518", "stringprep/rfc4518ci", "stringprep/unicode32", "transliteration", "unicodeset/patterns", "segmentation/dictionaries", "locales/transforms"}
# The kinds that a cut can limit to some converters.
KEY_SIZES.update({kind: 2 for kind in PROPERTY_KINDS})
BINARY_KINDS |= set(PROPERTY_KINDS)
LARGE_VALUE_KINDS |= set(PROPERTY_KINDS)
CONVERTER_KINDS = {"converters"}
# The spelled-out numbers (overnight T25): the first rule set of each style that SpelledOutNumberFormatter looks for
# (Style.setNames), key 0 the spell-out rules, key 1 the ordinal digits; the cardinal style falls back to the numbering.
SPELLOUT_STYLES = {"cardinal": "%spellout-cardinal", "ordinal": "%spellout-ordinal", "year": "%spellout-numbering-year",
                   "numbering": "%spellout-numbering", "digitsOrdinal": "%digits-ordinal"}
SPELLOUT_SET = re.compile(r"(?:^|(?<=;))(%%?[\w-]+):", re.ASCII)
SPELLOUT_REFERENCE = re.compile(r"%%?[\w-]+", re.ASCII)


def spellout_chain(style, gender, case):
    """The names of rule sets that the formatter tries for a style, a gender and a case (None: not given), in order: as
    SpelledOutNumberFormatter.Style.setNames."""
    base = SPELLOUT_STYLES[style]
    names = []
    if gender is not None and case is not None:
        names.append(base + "-" + gender + "-" + case)
    if case is not None and gender is None:
        names.append(base + "-" + case)
    if gender is not None:
        names.append(base + "-" + gender)
    names.append(base)
    if style == "cardinal":
        names.append("%spellout-numbering")
    return names
# The kinds whose keys start with a calendar and a set, and that have the fallbacks of root.
CALENDAR_KINDS = {"dates/names", "dates/patterns", "dates/intervals"}

# The codes of the calendars. A code never changes. A new calendar gets the next number.
CALENDARS = {
    "gregorian": 1, "buddhist": 2, "chinese": 3, "coptic": 4, "dangi": 5, "ethiopic": 6,
    "ethiopic-amete-alem": 7, "generic": 8, "hebrew": 9, "indian": 10, "islamic": 11,
    "islamic-civil": 12, "islamic-rgsa": 13, "islamic-tbla": 14, "islamic-umalqura": 15,
    "iso8601": 16, "japanese": 17, "persian": 18, "roc": 19,
}
CALENDAR_NAMES = {code: name for name, code in CALENDARS.items()}
# The codes of the numbering systems. A code never changes. A new system gets the next number. 0 is "no system".
NUMBERING_SYSTEMS = {name: code + 1 for code, name in enumerate("""
    adlm ahom arab arabext armn armnlow bali beng bhks brah cakm cham cyrl deva diak ethi fullwide gara geor gong
    gonm grek greklow gujr gukh guru hanidays hanidec hans hansfin hant hantfin hebr hmng hmnp java jpan jpanfin
    jpanyear kali kawi khmr knda krai lana lanatham laoo latn lepc limb mathbold mathdbl mathmono mathsanb
    mathsans mlym modi mong mroo mtei mymr mymrepka mymrpao mymrshan mymrtlng nagm newa nkoo olck onao orya osma
    outlined rohg roman romanlow saur segment shrd sind sinh sora sund sunu takr talu taml tamldec telu thai tibt
    tirh tnsa tols vaii wara wcho
""".split())}
NUMBERING_SYSTEM_NAMES = {code: name for name, code in NUMBERING_SYSTEMS.items()}
NUMBER_PATTERNS = ["decimal", "percent", "scientific", "currency", "accounting", "currency-noCurrency", "accounting-noCurrency",
                   "currency-alphaNextToNumber", "accounting-alphaNextToNumber"]
MINIMUM_GROUPING_ITEM = 4  # numbers: system 0, set 0
NUMBER_SYMBOLS = ["decimal", "group", "list", "percentSign", "plusSign", "minusSign", "approximatelySign", "exponential",
                  "superscriptingExponent", "perMille", "infinity", "nan", "timeSeparator", "currencyDecimal", "currencyGroup"]
PATTERN_SETS = ["dateFormats", "timeFormats", "dateTimeFormats", "dateTimeFormats-atTime", "dateTimeFormats-relative",
                "availableFormats", "appendItems"]
LENGTHS = ["full", "long", "medium", "short"]
APPEND_ITEMS = ["Era", "Year", "Quarter", "Month", "Week", "Day", "Day-Of-Week", "Hour", "Minute", "Second", "Timezone",
                "Date-Timezone", "Time-Day-Of-Week"]
TYPES = ["months", "days", "quarters", "eras", "dayPeriods"]
DAY_PERIOD_RULES_KEY = 0   # dates/names: calendar 0, set 0, item 0
def region_of_identifier(identifier):
    """The region in a locale identifier: "GB" of "en-GB", "419" of "es-419". None when it has none."""
    for part in identifier.split("-")[1:]:
        if (len(part) == 2 and part.isalpha()) or (len(part) == 3 and part.isdigit()):
            return part.upper()
    return None


def region_preference_key(region, item):
    """regions/preferences: the key of an item of a region ("GB", "001"); see DataBuild/kind_region_preferences.py."""
    if len(region) == 2 and region.isalpha() and region.isupper():
        number = 1 + (ord(region[0]) - 65) * 26 + ord(region[1]) - 65
    elif len(region) == 3 and region.isdigit():
        number = 677 + int(region)
    else:
        raise ValueError("not a region: %r" % region)
    return number << 2 | item


WEEK_RULE_KEY = 1          # dates/names: calendar 0, set 0, item 1
HOUR_CYCLE_KEY = 2         # dates/names: calendar 0, set 0, item 2
ORDINAL_RULES_KEY = 3      # dates/names: calendar 0, set 0, item 3
CALENDAR_KEY = 4           # dates/names: calendar 0, set 0, item 4: the calendars of the locale ("persian gregorian ..." for "fa")
NUMBER_MISC_SET = 5         # numbers: the set of the pattern of a range
NUMBER_RULES_SET = 6        # numbers: in root, the rules of a numbering system written by rules (item 0)
CAPITALIZATION_KEY = 5     # dates/names: calendar 0, set 0, item 5: the capitalization of names by usage
# The usage types of contextTransforms that the date formats read, in the order of the digits of item 5 of dates/names.
CAPITALIZATION_USAGES = ["month-format-except-narrow", "month-standalone-except-narrow", "month-narrow", "day-format-except-narrow",
                         "day-standalone-except-narrow", "day-narrow", "era-name", "era-abbr", "era-narrow", "zone-long", "zone-short",
                         "metazone-long", "metazone-short"]
ALIAS_KEY = 7              # dates/names: calendar 0, set 0, item 7: "1" in a record that is another name of its parent
PATTERN_CALENDAR_KEY = 8   # dates/names: calendar 0, set 0, item 8: the calendar whose patterns ICU4C's pattern generator takes when the
                           # identifier names none (calendar/default of ICU4C's data: "persian" for "fa"; root: "gregorian")
RELATIVE_CAPITALIZATION_KEY = 6   # dates/names: calendar 0, set 0, item 6: the capitalization of relative day names
FIELD_NAMES = ["era", "year", "quarter", "month", "week", "weekOfMonth", "weekday", "dayOfYear", "weekdayOfMonth", "day",
               "dayperiod", "hour", "minute", "second", None, "zone"]
INHERITS = 128             # a fallback from "set + 128": the set inherits the items of the target
CONTEXTS = ["format", "stand-alone"]
WIDTHS = ["wide", "abbreviated", "narrow", "short"]


# ---------------------------------------------------------------- the keys

def region_key(text):
    if len(text) == 2 and text.isalpha() and text.isupper():
        return (ord(text[0]) - 65) * 26 + (ord(text[1]) - 65)
    if len(text) == 3 and text.isdigit():
        return 676 + int(text)
    raise ValueError("not a region code: %r" % text)


def region_text(key):
    if key < 676:
        return chr(65 + key // 26) + chr(65 + key % 26)
    return "%03d" % (key - 676)


def set_id(kind, context, width):
    return TYPES.index(kind) * 8 + CONTEXTS.index(context) * 4 + WIDTHS.index(width)


# The sets of the Chinese calendar, after the 40 sets of the 5 types.
YEAR_NAMES_SET = 40        # the names of the 60 years of a cycle: item 0 is the year 1 ("jia-zi")
# The pattern of a leap month ("{0}bis", "闰{0}"): one set for each, with the item 0.
LEAP_PATTERN_SETS = {("format", "wide"): 41, ("format", "abbreviated"): 42, ("format", "narrow"): 43,
                     ("stand-alone", "wide"): 44, ("stand-alone", "abbreviated"): 45, ("stand-alone", "narrow"): 46,
                     ("numeric", "all"): 47}


# The day of a month as a name: "1st", "1er". The items 0 to 5 are a pattern for each plural category of ordinal
# numbers (zero, one, two, few, many, other: "{0}st"); the item 100 + n is the name of the day n itself.
DAY_OF_MONTH_SET = 48
ORDINAL_CATEGORIES = ["zero", "one", "two", "few", "many", "other"]


def set_text(value):
    if value == DAY_OF_MONTH_SET:
        return "dayOfMonths/format/abbreviated"
    if value == YEAR_NAMES_SET:
        return "yearNames/format/abbreviated"
    if value > YEAR_NAMES_SET:
        return "leapMonthPattern/%s/%s" % next(pair for pair, a_set in LEAP_PATTERN_SETS.items() if a_set == value)
    return "%s/%s/%s" % (TYPES[value // 8], CONTEXTS[value // 4 % 2], WIDTHS[value % 4])


def date_key(calendar, a_set, item):
    return CALENDARS[calendar] << 24 | a_set << 16 | item


def date_group(key):
    """The calendar and the set of a key, as one number: calendar * 256 + set."""
    return key >> 16


def group_text(group):
    return "%s %s" % (CALENDAR_NAMES[group >> 8], set_text(group & 255))


def calendar_key(calendar, a_set, item):
    """The key of a kind with calendars: the code of the calendar, the set, the item."""
    return CALENDARS[calendar] << 24 | a_set << 16 | item


def number_key(system, a_set, item):
    return (NUMBERING_SYSTEMS[system] if system else 0) << 24 | a_set << 16 | item


def pad(data):
    while len(data) % 4:
        data.append(0)
    return data


# ---------------------------------------------------------------- the list of locales

class LocaleList:
    """The locales of a data set: each with its parent."""

    def __init__(self, parents=None):
        self.parents = dict(parents or {})   # locale -> parent locale or None

    def chain(self, locale):
        while locale is not None:
            yield locale
            locale = self.parents[locale]

    def start(self, identifier):
        """The locale that a lookup of an identifier starts from, as the Swift component finds it."""
        while identifier not in self.parents:
            if "-" not in identifier:
                return "und"
            identifier = identifier.rsplit("-", 1)[0]
        return identifier

    def order(self):
        return sorted(self.parents, key=lambda value: value.encode("utf-8"))

    def to_bytes(self):
        locales = self.order()
        index = {locale: i for i, locale in enumerate(locales)}
        records, pool = bytearray(), bytearray()
        for locale in locales:
            parent = self.parents[locale]
            records.extend(struct.pack("<HH", len(pool), NO_PARENT if parent is None else index[parent]))
            data = locale.encode("utf-8")
            pool.extend(bytes([len(data)]) + data)
        pad(pool)
        stamp = zlib.crc32(bytes(records + pool))
        header = MAGIC_LIST + struct.pack("<HHIIIIII", FORMAT, 0, LIST_HEADER + len(records) + len(pool), len(locales), stamp,
                                          LIST_HEADER, LIST_HEADER + len(records), len(pool))
        assert len(header) == LIST_HEADER
        return bytes(header + records + pool)

    def stamp(self):
        return struct.unpack_from("<I", self.to_bytes(), 16)[0]

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_LIST:
            raise ValueError("not a list of locales")
        version, _, total, count, stamp, records_at, pool_at, pool_length = struct.unpack_from("<HHIIIIII", data, 4)
        if version != FORMAT or total != len(data) or stamp != zlib.crc32(data[records_at:]):
            raise ValueError("bad version, length or stamp")
        records = [struct.unpack_from("<HH", data, records_at + 4 * i) for i in range(count)]
        identifiers = [data[pool_at + at + 1:pool_at + at + 1 + data[pool_at + at]].decode("utf-8") for at, _ in records]
        return LocaleList({identifier: None if parent == NO_PARENT else identifiers[parent]
                           for identifier, (_, parent) in zip(identifiers, records)})


# ---------------------------------------------------------------- a table

class Table:
    """One kind: for each locale that has any, its own entries."""

    def __init__(self, kind):
        self.kind = kind
        self.entries = {}        # locale -> {key: text}, only for the locales that have entries
        self.partial = set()     # the locales of the list whose data in this kind is not complete
        self.calendars = set()   # kinds with calendars: the calendars that the table has in full
        self.fallbacks = {}      # kinds with calendars: group -> group
        self.strings = []        # dates/patterns: the identifiers of the skeletons. zones/rules: of the zones

    def direct(self, locales, locale, key):
        """The text of a key in a locale or its parents, and the locale that has it."""
        for step in locales.chain(locale):
            if key in self.entries.get(step, ()):
                return self.entries[step][key], step
        return None, None

    def lookup(self, locales, locale, key):
        """The full lookup: for dates/names it follows the fallbacks of the sets."""
        first = date_group(key)
        for _ in range(8):
            text, source = self.direct(locales, locale, key)
            if text is not None or self.kind not in CALENDAR_KINDS:
                return text, source
            target = self.fallbacks.get(date_group(key))
            if target is None:
                break
            key = target << 16 | key & 0xFFFF
        else:
            raise ValueError("the fallbacks of %s do not end" % group_text(date_group(key)))
        if first | INHERITS in self.fallbacks:
            return self.lookup(locales, locale, self.fallbacks[first | INHERITS] << 16 | key & 0xFFFF)
        return None, None

    def items(self, group):
        """Kinds with calendars: the items that a set has. Root has every item of every set, or a
        fallback to a set that has them. The items of a set that it inherits are added."""
        first, found = group, []
        for _ in range(8):
            found = sorted(key & 0xFFFF for key in self.entries.get("und", ()) if date_group(key) == group)
            if found or group not in self.fallbacks:
                break
            group = self.fallbacks[group]
        if first | INHERITS in self.fallbacks:
            found = sorted(set(found) | set(self.items(self.fallbacks[first | INHERITS])))
        return found

    def cut_calendars(self, asked):
        """dates/names: the table with these calendars, and the sets that their fallbacks reach."""
        asked = {CALENDARS[name] for name in asked} & self.calendars
        # Every set of the calendar (the low 8 bits), with the year names (40), the leap month patterns (41-47) and the
        # day of a month (48): a cut to range(40) left them out of every app (found 2026-11-24 by Tests/Benchmark).
        groups = [calendar << 8 | a_set for calendar in asked for a_set in range(256)]
        reached = set(range(256))   # calendar 0: what belongs to no calendar
        while groups:
            group = groups.pop()
            while group is not None and group not in reached:
                reached.add(group)
                if group | INHERITS in self.fallbacks:
                    reached.add(group | INHERITS)
                    groups.append(self.fallbacks[group | INHERITS])
                group = self.fallbacks.get(group)
        result = Table(self.kind)
        result.calendars = asked
        result.strings = list(self.strings)
        result.fallbacks = {group: target for group, target in self.fallbacks.items() if group in reached}
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items() if date_group(key) in reached}
            if left:
                result.entries[locale] = left
        return result

    def cut_currencies(self, asked):
        """currencies: the table with these currencies, and what belongs to no currency."""
        codes = {currency_code(name) for name in asked} | {0}
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items() if key >> 16 in codes}
            if left:
                result.entries[locale] = left
        return result

    def cut_converters(self, asked, aliases=None):
        """converters: the table with these converters. A name is any name of a converter that ICU4C takes
        ("windows-1252", "ibm-1047,swaplfnl"), found in the alias table `aliases` (the value of converters/names); without
        it, ICU4C's canonical name ("ibm-5348_P100-1997"). A converter that extends the table of another converter
        (an extension-only table) brings that converter with it."""
        names = set()
        for name in asked:
            base = name.split(",")[0]
            canonical = find_converter_name(aliases, base) if aliases else None
            if aliases and canonical is None and base.startswith("x-"):
                canonical = find_converter_name(aliases, base[2:])
            # The options of the name, then those of the canonical name, as ICU4C reads them; a converter with states
            # brings the tables that it reads.
            options = name.split(",")[1:] + ((canonical or "").split(",")[1:])
            found = canonical.split(",")[0] if canonical else base
            names.add(found)
            names.update(stateful_tables(found + "".join("," + o for o in options)))
        numbers = {name_number28(name) for name in names}
        for entries in self.entries.values():
            for key in list(numbers):
                base = extension_base(entries.get(key))
                if base:
                    numbers.add(name_number28(base))
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: value for key, value in entries.items() if key in numbers}
            if left:
                result.entries[locale] = left
        return result

    def cut_units(self, asked, conversion=False):
        """units: the table with these units ("meter", or with the category: "length-meter").
        What belongs to no unit (the patterns that make a compound unit: "per", square, "kilo") stays only when
        a unit that is asked for is not a unit of the table: then it is a compound unit.
        `conversion`: the data set has the kind units/conversion; then the list of the simple units stays, for
        reading the units of a conversion, and the list patterns of mixed units and the regions of the locales.
        The patterns of a duration in numbers (unit 40) stay when an hour, a minute or a second is asked for."""
        known = {unit_number(name.split("-", 1)[1]) for name in self.units()}
        numbers = {unit_number(name) for name in asked} | {unit_number(name.split("-", 1)[1]) for name in asked if "-" in name}
        compounds = [name for name in asked if unit_number(name) not in known and ("-" not in name or unit_number(name.split("-", 1)[1]) not in known)]
        # A compound unit is made of simple units: every simple unit whose name is in the name of the compound unit
        # stays, and the list of the simple units and of the old names, which the library reads a compound unit with.
        simple = [text.split(" ")[2] for key, text in self.entries.get("und", {}).items() if key & 0xFFFF == 1 << 14 | 11]
        numbers |= {unit_number(name) for name in simple if any(name in compound for compound in compounds)}
        durations = bool(numbers & {unit_number(name) for name in ("hour", "minute", "second")})
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items()
                    if (compounds and key >> 16 < 64) or (conversion and key >> 16 in (6, 7)) or (durations and key >> 16 in (40, 6))
                    or ((compounds or conversion) and key & 0xFFFF in (1 << 14 | 11, 1 << 14 | 12))
                    or key >> 16 in numbers}
            if left:
                result.entries[locale] = left
        return result

    def units(self):
        """units: the units that the table has, with their categories ("length-meter")."""
        return sorted(text for key, text in self.entries.get("und", {}).items() if key & 0xFFFF == 1 << 14 | 9)

    def with_collation_root(self, root):
        """collation: the table with another root (key 0 of und; decision 168): the tailorings are the same."""
        result = Table(self.kind)
        result.entries = {locale: dict(entries) for locale, entries in self.entries.items()}
        result.entries.setdefault("und", {})[0] = root
        return result

    def cut_spellout(self, styles):
        """numbers/spellout: in each text, only the rule sets that the styles reach (overnight T25). A style is
        "cardinal", "ordinal/feminine", "cardinal/-/genitive" (style, gender, case; "-": none, "*": any). An exact style
        keeps the set that the formatter takes (the first of its chain that the text has); a style with "*" keeps the
        style's sets and its variants. Then the sets that the kept ones name, in the order of the text. A text that keeps
        no set stays as "" (its locale must not fall back to its parent's rules); a key that no style reads goes."""
        if "*" in styles:
            return self
        asked = {0: [], 1: []}
        for text in styles:
            parts = (text.split("/") + ["-", "-"])[:3]
            if parts[0] not in SPELLOUT_STYLES:
                continue
            gender = None if parts[1] == "-" else parts[1]
            case = None if parts[2] == "-" else parts[2]
            asked[1 if parts[0] == "digitsOrdinal" else 0].append((parts[0], gender, case))
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {}
            for key, text in entries.items():
                if not asked.get(key):
                    continue
                pieces = SPELLOUT_SET.split(text)
                names, bodies = pieces[1::2], pieces[2::2]
                keep = set()
                for style, gender, case in asked[key]:
                    chain = spellout_chain(style, None if gender == "*" else gender, None if case == "*" else case)
                    if gender == "*" or case == "*":
                        base = SPELLOUT_STYLES[style]
                        keep.update(name for name in names if name == base or name.startswith(base + "-") or name in chain)
                    else:
                        keep.update(next(([name] for name in chain if name in names), []))
                todo = list(keep)
                while todo:
                    body = bodies[names.index(todo.pop())]
                    for name in SPELLOUT_REFERENCE.findall(body):
                        if name in names and name not in keep:
                            keep.add(name)
                            todo.append(name)
                left[key] = "".join("%s:%s" % (name, body) for name, body in zip(names, bodies) if name in keep)
            if left:
                result.entries[locale] = left
        return result

    def cut_collation_types(self, asked):
        """collation/types: the table with only these collation types (ICU4C's names, COLLATION_TYPES)."""
        keep = {COLLATION_TYPES.index(name) for name in asked if name in COLLATION_TYPES}
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: value for key, value in entries.items() if key in keep}
            if left:
                result.entries[locale] = left
        return result

    def cut_transliteration(self, ids):
        """transliteration: only the values that these identifiers need (their "deps:" lists), and the values that every
        transliterator reads (DataBuild/kind_transliteration.py); no "deps:" values."""
        root = self.entries.get("und", {})
        keep = {transliteration_key(name) for name in ("likely", "bundles", "parents", "scripts")}
        keep |= {key for key, value in root.items() if value.startswith(b"anytarget\t")}
        for identifier in ids:
            value = root.get(transliteration_key("deps:" + identifier.lower()))
            if value is not None:
                keep |= {int(k, 16) for k in value.decode("utf-8").split("\t")[2].split()}
        result = Table(self.kind)
        left = {key: value for key, value in root.items() if key in keep}
        if left:
            result.entries["und"] = left
        return result

    def without_likely_regions(self):
        """regions/preferences without key 1, the likely regions of languages (12.9 KB), which only an app that asks for
        them gets (the request's "likely": False leaves them out, None keeps all, as for the other lists; overnight T5)."""
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: value for key, value in entries.items() if key != 1}
            if left:
                result.entries[locale] = left
        return result

    def cut_regions(self, regions):
        """regions/preferences: the table with these regions and the world (001), and the regions valid for rg (key 0).
        With no region at all, the table is empty: the keyword rg then changes nothing."""
        if not regions:
            return Table(self.kind)
        keep = {region_preference_key(region, 0) >> 2 for region in regions} | {region_preference_key("001", 0) >> 2, 0}
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items() if key >> 2 in keep}
            if left:
                result.entries[locale] = left
        return result

    def cut_currency_regions(self, regions):
        """currencies: the table with the currency of these regions only, and not of the other regions."""
        keep = {currency_region_key(region) for region in regions if region}
        result = Table(self.kind)
        for locale, entries in self.entries.items():
            left = {key: text for key, text in entries.items()
                    if key >> 16 or not CURRENCY_REGION_SET <= key >> 8 <= CURRENCY_REGION_SET + 2 or key in keep}
            if left:
                result.entries[locale] = left
        return result

    def currencies(self):
        """currencies: the codes that the table has."""
        return sorted({currency_name(key >> 16) for entries in self.entries.values() for key in entries if key >> 16})

    def cut_zones(self, asked, recent=None):
        """zones/rules and zones/names: the table with these zones, what they need, and nothing of the other zones.

        zones/rules: an alias needs the zone that has its rules. `recent` (zones/rules only): more zones, with only their
        rules from RECENT_ZONE_YEAR on (decision 115); "*" in it is every zone. A zone of `asked` keeps all its rules.
        zones/names: a zone needs its identifier of CLDR, and the metazones that it is in at any time.
        The strings of the section are only what is kept, so the items of the keys get new numbers.
        """
        index = {name: i for i, name in enumerate(self.strings)}
        root = self.entries.get("und", {})
        keep = {name for name in asked if name in index}
        if self.kind == "zones/rules":
            for name in list(keep):
                alias = root.get(1 << 16 | index[name])
                if alias is not None:
                    keep.add(self.strings[int(alias)])
            short = set()
            if recent is not None:
                short = set(self.strings) if "*" in recent else {name for name in recent if name in index}
                for name in list(short):
                    alias = root.get(1 << 16 | index[name])
                    if alias is not None:
                        short.add(self.strings[int(alias)])
                short -= keep
                keep |= short
        else:
            # The city of a zone with no city is the city of the zone "unknown": that name always stays.
            if "Etc/Unknown" in index:
                keep.add("Etc/Unknown")
            for name in list(keep):
                if 15 << 16 | index[name] in root:
                    keep.add(root[15 << 16 | index[name]])
            for name in list(keep):
                for period in root.get(14 << 16 | index[name], "").split(";"):
                    if period and "+" + period.split(",")[0] in index:
                        keep.add("+" + period.split(",")[0])
                # The region of the zone, for its name in the generic name of the zone.
                region = "=" + root.get(18 << 16 | index[name], "").rstrip("!")
                if region in index:
                    keep.add(region)
        result = Table(self.kind)
        result.strings = sorted(keep, key=lambda name: name.encode("utf-8"))
        new_index = {index[name]: i for i, name in enumerate(result.strings)}
        for locale, entries in self.entries.items():
            left = {}
            for key, text in entries.items():
                a_set, item = key >> 16, key & 0xFFFF
                if self.kind == "zones/names" and a_set == 0:
                    left[key] = text                      # the formats of the locale
                elif item in new_index:
                    if self.kind == "zones/rules" and a_set == 1:
                        text = str(new_index[int(text)]).encode("ascii")   # an alias: the new number of its zone
                    if self.kind == "zones/rules" and a_set == 0 and self.strings[item] in short:
                        text = kind_zone_rules_recent(text)
                    left[a_set << 16 | new_index[item]] = text
            if left:
                result.entries[locale] = left
        return result

    def section(self):
        out = bytearray()
        if self.kind in CALENDAR_KINDS:
            mask = sum(1 << code for code in self.calendars)
            out.extend(struct.pack("<II", mask, len(self.fallbacks)))
            for group, target in sorted(self.fallbacks.items()):
                out.extend(struct.pack("<HH", group, target))
        elif not self.strings:
            return b""
        if self.strings:
            offsets, texts = bytearray(), bytearray()
            for text in self.strings:
                data = text.encode("utf-8")
                offsets.extend(struct.pack("<H", 2 * len(self.strings) + len(texts)))
                texts.extend(bytes([len(data)]) + data)
            out.extend(struct.pack("<I", len(self.strings)) + offsets + texts)
            pad(out)
        return bytes(out)

    def to_bytes(self, locales):
        pool = bytearray()
        placed = {}

        def text_ref(text):
            if text not in placed:
                data = text if isinstance(text, bytes) else text.encode("utf-8")
                placed[text] = len(pool)
                pool.extend(struct.pack("<I" if self.kind in LARGE_VALUE_KINDS else "<H", len(data)) + data)
            return placed[text]

        size = KEY_SIZES[self.kind]
        key_format = "<H" if size == 2 else "<I"
        order = locales.order()
        indexes, firsts, keys, refs = bytearray(), bytearray(), bytearray(), bytearray()
        count = with_entries = 0
        # The texts of one locale are next to each other in the pool.
        for index, locale in enumerate(order):
            entries = sorted(self.entries.get(locale, {}).items())
            if not entries:
                continue
            with_entries += 1
            indexes.extend(struct.pack("<H", index))
            firsts.extend(struct.pack("<I", count))
            for key, text in entries:
                keys.extend(struct.pack(key_format, key))
                refs.extend(struct.pack("<I", text_ref(text)))
            count += len(entries)
        if set(self.entries) - set(order):
            raise ValueError("the table has entries for locales that are not in the list: %s" % sorted(set(self.entries) - set(order))[:5])
        firsts.extend(struct.pack("<I", count))
        pad(indexes)
        pad(keys)
        bits = bytearray()
        if self.partial:
            bits = bytearray((len(order) + 7) // 8)
            for index, locale in enumerate(order):
                if locale in self.partial:
                    bits[index // 8] |= 1 << index % 8
            pad(bits)
        section = self.section()
        indexes_at = HEADER
        firsts_at = indexes_at + len(indexes)
        keys_at = firsts_at + len(firsts)
        refs_at = keys_at + len(keys)
        section_at = refs_at + len(refs)
        bits_at = section_at + len(section)
        pool_at = bits_at + len(bits)
        total = pool_at + len(pool)
        header = MAGIC_TABLE + struct.pack("<HHIIIIIIIIIIIIII", FORMAT, KIND_CODES[self.kind], total, locales.stamp(), with_entries, count,
                                           indexes_at, firsts_at, keys_at, refs_at, pool_at, len(pool), size,
                                           section_at if section else 0, len(section), bits_at if bits else 0)
        assert len(header) == HEADER
        return bytes(header + indexes + firsts + keys + refs + section + bits + pool)

    @staticmethod
    def from_bytes(data, locales):
        if data[:4] != MAGIC_TABLE:
            raise ValueError("not a table")
        (version, kind, total, stamp, with_entries, count, indexes_at, firsts_at, keys_at, refs_at, pool_at, pool_length, size,
         section_at, section_length, bits_at) = struct.unpack_from("<HHIIIIIIIIIIIIII", data, 4)
        if version != FORMAT or total != len(data):
            raise ValueError("bad version or length")
        if stamp != locales.stamp():
            raise ValueError("the table belongs to another list of locales")

        def text(ref):
            large = KIND_NAMES[kind] in LARGE_VALUE_KINDS
            (length,) = struct.unpack_from("<I" if large else "<H", data, pool_at + ref)
            start = pool_at + ref + (4 if large else 2)
            value = data[start:start + length]
            if KIND_NAMES[kind] in BINARY_KINDS:
                return bytes(value)
            # A kind of text can have one value of bytes: regions/preferences key 1, the likely regions (overnight T5).
            try:
                return value.decode("utf-8")
            except UnicodeDecodeError:
                return bytes(value)

        table = Table(KIND_NAMES[kind])
        key_format = "<H" if size == 2 else "<I"
        order = locales.order()
        for i in range(with_entries):
            (index,) = struct.unpack_from("<H", data, indexes_at + 2 * i)
            first, end = struct.unpack_from("<II", data, firsts_at + 4 * i)
            table.entries[order[index]] = {
                struct.unpack_from(key_format, data, keys_at + size * e)[0]: text(struct.unpack_from("<I", data, refs_at + 4 * e)[0])
                for e in range(first, end)
            }
        if bits_at:
            table.partial = {locale for index, locale in enumerate(order) if data[bits_at + index // 8] >> index % 8 & 1}
        if section_at:
            fallbacks, strings_at = 0, section_at
            if table.kind in CALENDAR_KINDS:
                mask, fallbacks = struct.unpack_from("<II", data, section_at)
                table.calendars = {code for code in range(32) if mask >> code & 1}
                for i in range(fallbacks):
                    group, target = struct.unpack_from("<HH", data, section_at + 8 + 4 * i)
                    table.fallbacks[group] = target
                strings_at = section_at + 8 + 4 * fallbacks
            if section_at + section_length > strings_at:
                (count,) = struct.unpack_from("<I", data, strings_at)
                for i in range(count):
                    (offset,) = struct.unpack_from("<H", data, strings_at + 4 + 2 * i)
                    at = strings_at + 4 + offset
                    table.strings.append(data[at + 1:at + 1 + data[at]].decode("utf-8"))
        return table

    def stats(self, locales):
        data = self.to_bytes(locales)
        return {"locales": len(self.entries), "entries": sum(len(v) for v in self.entries.values()),
                "pool": struct.unpack_from("<I", data, 44)[0], "bytes": len(data)}


# ---------------------------------------------------------------- the data set

class DataSet:
    """The list of locales and the tables that share it."""

    def __init__(self, locales, tables=None):
        self.locales = locales
        self.tables = dict(tables or {})   # kind -> Table

    def is_complete(self, kind, identifier):
        """What the Swift component reports for a locale identifier."""
        start = self.locales.start(identifier)
        return start == identifier and start not in self.tables[kind].partial

    def reference_zones(self, zones, locales):
        """The zones that the generic names of these zones need the rules of. The generic name of a zone
        is the name of its metazone ("Pacific Time") when the zone has the same offset as the zone that
        the metazone has for the region of the locale. So the rules of that zone must be there.

        locales: the locales that the names are for, or None for all.
        """
        names = self.tables["zones/names"]
        index = {name: i for i, name in enumerate(names.strings)}
        root = names.entries.get("und", {})
        regions = None
        if locales is not None:
            regions = {"001"}
            for locale in locales:
                region = region_of_identifier(locale)
                for step in self.locales.chain(self.locales.start(locale)):
                    if region is None:
                        region = names.entries.get(step, {}).get(8)
                regions.add(region or "001")
        found = set()
        for zone in zones:
            if zone not in index:
                continue
            zone = root.get(15 << 16 | index[zone], zone)
            for period in root.get(14 << 16 | index.get(zone, 0xFFFF), "").split(";"):
                by_region = dict(pair.split("=") for pair in root.get(17 << 16 | index.get("+" + period.split(",")[0], 0xFFFF), "").split(";") if pair)
                wanted = by_region.keys() if regions is None else {region if region in by_region else "001" for region in regions}
                found.update(by_region[region] for region in wanted if region in by_region and by_region[region] != zone)
        return sorted(found)

    def cut(self, requests, helpers=True):
        """The data set with only what the requests ask for.

        requests: kind -> {"locales": a list, or None for all; "calendars": a list, or None for all;
                           "zones": a list of time zones, or None for all;
                           "currencies": a list of currencies, or None for all;
                           "converters": a list of converters (ICU4C's names), or None for all;
                           "systems": for the kind numbers, more numbering systems to ship}

        The list of the result has the locales that a table keeps, and helper records. A helper
        record is a locale that no table keeps. It is in the list for one of 2 reasons:

        The right parent. es-AR has the parent es-419. With es-419 in the list and es-AR not, a
        lookup of es-AR by its identifier alone would start at es. The record sends it to es-419.

        Complete. de-DE has no entries of its own. With de in a table, the data of de-DE in that
        table is complete, and the record lets the lookup say so. A locale that has nothing but
        the entries of root gets no record: its lookup says "not complete, the data is from root".

        Each table then has one bit for each locale of the list: the data of the locale in this
        kind is not complete. A lookup of a locale that is not in the list is never complete.

        Returns the data set and the number of helper records.
        """
        full = self.locales
        by_key, kept = {}, {}
        for kind, request in requests.items():
            table = self.tables[kind]
            if request.get("calendars") is not None and kind in CALENDAR_KINDS:
                table = table.cut_calendars(request["calendars"])
            if request.get("zones") is not None and kind in ZONE_KINDS:
                zones = list(request["zones"])
                if kind == "zones/rules" and "zones/names" in requests and "zones/names" in self.tables:
                    zones += self.reference_zones(zones, requests["zones/names"].get("locales"))
                table = table.cut_zones(zones, request.get("recent_zones") if kind == "zones/rules" else None)
            if request.get("root") == "implicithan" and kind == "collation":
                table = table.with_collation_root(self.tables["collation/implicithan"].entries["und"][0])
            if request.get("styles") is not None and kind == "numbers/spellout":
                table = table.cut_spellout(request["styles"])
            if request.get("types") is not None and kind == "collation/types":
                table = table.cut_collation_types(request["types"])
            if request.get("ids") is not None and kind == "transliteration":
                table = table.cut_transliteration(request["ids"])
            if request.get("regions") is not None and kind in REGION_KINDS:
                table = table.cut_regions(request["regions"])
            if kind in REGION_KINDS and request.get("likely") is False:
                table = table.without_likely_regions()
            if request.get("currencies") is not None and kind in CURRENCY_KINDS:
                table = table.cut_currencies(request["currencies"])
            if request.get("converters") is not None and kind in CONVERTER_KINDS:
                names = self.tables.get("converters/names")
                table = table.cut_converters(request["converters"], names.entries.get("und", {}).get(0) if names else None)
            if request.get("units") is not None and kind in UNIT_KINDS:
                table = table.cut_units(request["units"], conversion="units/conversion" in requests)
            if request.get("locales") is not None and kind in CURRENCY_KINDS:
                # The currency of a region ships for the regions of the locales that are asked for.
                table = table.cut_currency_regions({region_of_identifier(locale) for locale in request["locales"]})
            by_key[kind] = table
            if request.get("locales") is None:
                kept[kind] = set(full.parents)
            else:
                kept[kind] = {"und"}
                for locale in request["locales"]:
                    kept[kind].update(full.chain(full.start(locale)))
        # The digits of a numbering system ship when a kept locale has the system as its default,
        # or a kept pattern names it (the months of Hawaiian in roman numerals), or the request names it.
        if "numbers" in by_key and requests["numbers"].get("locales") is not None:
            numbers = by_key["numbers"]
            used = set(requests["numbers"].get("systems") or [])
            used.update(numbers.entries[locale][0] for locale in kept["numbers"] if 0 in numbers.entries.get(locale, {}))
            if "dates/patterns" in by_key:
                for locale in kept["dates/patterns"]:
                    for text in by_key["dates/patterns"].entries.get(locale, {}).values():
                        if "\x1f" in text:
                            used.update(part.split("=")[-1] for part in text.split("\x1f")[1].split(";"))
            codes = {NUMBERING_SYSTEMS[name] for name in used if name in NUMBERING_SYSTEMS and name != "latn"}
            latin = NUMBERING_SYSTEMS["latn"]
            smaller = Table("numbers")
            for locale, entries in numbers.entries.items():
                # The symbols of "latn" always stay: every system falls back to them. Its digits need no data.
                left = {key: text for key, text in entries.items()
                        if key >> 24 == 0 or key >> 24 in codes or (key >> 24 == latin and key >> 16 & 255 != 1)}
                if left:
                    smaller.entries[locale] = left
            by_key["numbers"] = smaller
        core = set().union(*kept.values()) if kept else {"und"}
        members = LocaleList({locale: full.parents[locale] for locale in core})

        def first_core(chain):
            return next(step for step in chain if step in core)

        count = 0
        for locale in sorted(full.parents, key=lambda value: (value.count("-"), value)):
            if locale in core or not helpers:
                continue
            chain = list(full.chain(locale))
            start = members.start(locale)
            wrong_start = first_core(full.chain(start)) != first_core(chain)
            complete = False
            for kind, table in by_key.items():
                named = [step for step in chain if step in table.entries and step != "und"]
                complete = complete or (named and all(step in kept[kind] for step in named))
            if wrong_start or complete:
                # The parent of a helper record: its first parent that the list has.
                members.parents[locale] = next(step for step in chain[1:] if step in members.parents)
                count += 1

        result = DataSet(members)
        for kind, table in by_key.items():
            smaller = Table(kind)
            smaller.calendars = set(table.calendars)
            smaller.fallbacks = dict(table.fallbacks)
            smaller.strings = list(table.strings)
            smaller.entries = {locale: dict(entries) for locale, entries in table.entries.items() if locale in kept[kind]}
            smaller.partial = {locale for locale in members.parents
                               if any(step in table.entries and step not in kept[kind] for step in full.chain(locale))}
            result.tables[kind] = smaller
        return result, count

    def to_bytes(self):
        """A pack file: magic, format, the list, then the tables, each with its length."""
        data = self.locales.to_bytes()
        out = bytearray(MAGIC_PACK + struct.pack("<II", FORMAT, len(data)) + data + struct.pack("<I", len(self.tables)))
        for table in sorted(self.tables.values(), key=lambda table: KIND_CODES[table.kind]):   # in the order of the kind codes
            data = table.to_bytes(self.locales)
            out.extend(struct.pack("<I", len(data)) + data)
        return bytes(out)

    @staticmethod
    def from_bytes(data):
        if data[:4] != MAGIC_PACK or struct.unpack_from("<I", data, 4)[0] != FORMAT:
            raise ValueError("not a pack of format %d" % FORMAT)
        (length,) = struct.unpack_from("<I", data, 8)
        result = DataSet(LocaleList.from_bytes(data[12:12 + length]))
        at = 12 + length
        (count,) = struct.unpack_from("<I", data, at)
        at += 4
        for _ in range(count):
            (length,) = struct.unpack_from("<I", data, at)
            table = Table.from_bytes(data[at + 4:at + 4 + length], result.locales)
            result.tables[table.kind] = table
            at += 4 + length
        return result

    def through_bytes(self):
        """The data set as an app reads it."""
        return DataSet.from_bytes(self.to_bytes())


def read_pack(path):
    with open(path, "rb") as file:
        return DataSet.from_bytes(file.read())


def find_converter_name(aliases, name):
    """The canonical name of the converter that a name opens, in ICU4C's alias table (findConverter of
    ucnv_io.cpp), or None. The table is normalized: its names are stripped for comparison."""
    import gencnval
    toc = struct.unpack_from("<I", aliases, 0)[0]
    sizes = struct.unpack_from("<%dI" % toc, aliases, 4)
    offsets, at = [], 2 * (toc + 1)
    for size in sizes:
        offsets.append(at)
        at += size
    converters, aliases_at, untagged, strings, normalized = offsets[0], offsets[2], offsets[3], offsets[7], offsets[8]

    def unit(index):
        return struct.unpack_from("<H", aliases, 2 * index)[0]

    def string(base, index):
        start = 2 * (base + index)
        return aliases[start:aliases.index(0, start)]

    key = gencnval.strip_for_compare(name.encode("ascii", "replace"))
    if len(name.encode("utf-8")) >= 60:
        return None
    start, limit, last = 0, sizes[2], -1
    while True:
        mid = (start + limit) // 2
        if mid == last:
            return None
        last = mid
        other = string(normalized, unit(aliases_at + mid))
        if key < other:
            limit = mid
        elif key > other:
            start = mid
        else:
            converter = unit(untagged + mid) & 0xFFF
            return string(strings, unit(converters + converter)).decode("ascii") if converter < sizes[0] else None


def extension_base(value):
    """The name of the converter whose table an extension-only converter extends, or None."""
    if not value or value[100] not in (4, 5):
        return None
    flags = struct.unpack_from("<I", value, 124)[0]
    if flags & 0xFF != 14:
        return None
    header = 8 if value[100] == 4 else struct.unpack_from("<I", value, 132)[0] & 0x3F
    start = 100 + 4 * header
    return value[start:value.index(0, start)].decode("ascii")


# The tables that a converter with states reads (ICU4C loads them when it opens the converter). The same as
# Registry.statefulTables of the Swift tool, and as the library's lists (ISO2022Setup.tableNames, LMBCS.tableNames,
# CompoundText.tableNames).
LMBCS_TABLES = ["lmb-excp", "ibm-850_P100-1995", "ibm-851_P100-1995", "ibm-9447_P100-2002", "ibm-9448_X100-2005", "ibm-5347_P100-1998",
                "ibm-852_P100-1995", "ibm-5350_P100-1998", "windows-874-2000", "ibm-943_P15A-2003", "windows-949-2000", "windows-950-2000",
                "windows-936-2000"]
COMPOUND_TEXT_TABLES = ["icu-internal-compound-s1", "icu-internal-compound-s2", "icu-internal-compound-s3"] + \
    ["icu-internal-compound-d%d" % i for i in range(1, 8)] + \
    ["icu-internal-compound-t", "ibm-915_P100-1995", "ibm-916_P100-1995", "ibm-914_P100-1995", "ibm-874_P100-1995", "ibm-912_P100-1995",
     "ibm-913_P100-2000", "iso-8859_14-1998", "ibm-923_P100-1998"]


def stateful_tables(name):
    """The tables that the converter of a name with options ("ISO_2022,locale=ja,version=2") reads; [] for others.
    The base of `name` without its options is in the set too, which does no harm: it has no table of its own."""
    parts = name.split(",")
    base, locale, version = parts[0], "", 0
    for option in parts[1:]:
        if option.startswith("locale="):
            locale = option[7:]
        elif option.startswith("version=") and option[8:9].isdigit():
            version = int(option[8])
    if base == "HZ":
        return ["windows-936-2000"]
    if base.startswith("LMBCS-"):
        return LMBCS_TABLES
    if base == "x11-compound-text":
        return COMPOUND_TEXT_TABLES
    if base == "ISO_2022":
        lang = locale[:6]
        if len(lang) > 2 and lang[2] != "_":
            return []
        if lang[:2] in ("ja", "jp") and version <= 4:
            names = ["ibm-943_P15A-2003"]
            if version >= 1:
                names.append("jisx-212")
            if version >= 2:
                names += ["ibm-9005_X110-2007", "ibm-5478_P100-1995", "windows-949-2000"]
            return names
        if lang[:2] in ("ko", "kr") and version <= 1:
            return ["icu-internal-25546" if version == 1 else "ibm-949_P110-1999"]
        if lang[:2] in ("zh", "cn") and version <= 2:
            return ["ibm-5478_P100-1995", "cns-11643-1992"] + (["iso-ir-165"] if version >= 1 else [])
    return []


def transliteration_key(name):
    """The key of a value of the kind transliteration: the FNV-1a hash of its name, 31 bits."""
    return fnv1a(name) & 0x7FFFFFFF
