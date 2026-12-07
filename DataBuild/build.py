#!/usr/bin/env python3
"""The data build: CLDR XML to the full pack, and the C header of the library.

    build.py pack   --cldr <common folder of CLDR> [--locales <file>] --out <pack>
    build.py header --pack <pack> --out <CData.h>
    build.py info   --pack <pack>

The file of locales lists the locales to ship, one on each line. The default is
icu-locales.txt: the locales that ICU ships (decided on 2026-11-16).
icu-locale-aliases.txt: the alias locales of ICU, each with the locale that it is another name for.
icu-calendar-defaults.txt: the locales of ICU with calendar/default in their data, each with that calendar.

Each kind is a class in kind_<name>.py with read(locale, root element of the CLDR file)
and finish(list of locales), which gives its table. To add a kind: write its class, add it
to KINDS here, give it a code in tables.py, and declare its symbol in SYMBOLS.
"""
import argparse
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cldr                 # noqa: E402
import tables               # noqa: E402
from kind_compact import Compact              # noqa: E402
from kind_converters import Converters        # noqa: E402
from kind_converter_names import ConverterNames  # noqa: E402
from kind_currencies import Currencies        # noqa: E402
from kind_units import Units                  # noqa: E402
from kind_unit_conversion import UnitConversion  # noqa: E402
from kind_display_names import Languages, Scripts, LocaleNames  # noqa: E402
from kind_date_names import DateNames         # noqa: E402
from kind_date_patterns import DatePatterns   # noqa: E402
from kind_numbers import Numbers              # noqa: E402
from kind_plurals import Plurals              # noqa: E402
from kind_regions import Regions              # noqa: E402
from kind_lists import Lists                  # noqa: E402
from kind_normalization import Normalization, NormalizationCompat  # noqa: E402
from kind_segmentation import Segmentation, SegmentationOther  # noqa: E402
from kind_segmentation_dictionaries import SegmentationDictionaries  # noqa: E402
from kind_sentence_abbreviations import SentenceAbbreviations  # noqa: E402
from kind_person_names import PersonNames  # noqa: E402
from kind_casemap import CaseMap, CaseMapTitle  # noqa: E402
from kind_collation import CollationImplicithanRoot, Collation, CollationTypes  # noqa: E402
from kind_bidi import Bidi  # noqa: E402
from kind_idna import IDNA  # noqa: E402
from kind_spoof import Spoof  # noqa: E402
from kind_alphaindex import AlphaIndex, AlphaIndexEnglish  # noqa: E402
from kind_charsetdetection import CharsetDetection  # noqa: E402
from kind_gender import Gender  # noqa: E402
from kind_spellout import Spellout  # noqa: E402
from kind_locales import Locales  # noqa: E402
import kind_stringprep  # noqa: E402
from kind_transliteration import Transliteration  # noqa: E402
from kind_transliteration import UnicodeSetPatterns  # noqa: E402
import kind_properties  # noqa: E402
from kind_region_preferences import RegionPreferences  # noqa: E402
from kind_relative_dates import RelativeDates  # noqa: E402
from kind_date_intervals import DateIntervals  # noqa: E402
from kind_zone_names import ZoneNames         # noqa: E402
from kind_zone_rules import ZoneRules         # noqa: E402

# The registry of the symbols. The app-side tool has the same list (Sources/DataKit/Registry.swift).
LOCALE_LIST_SYMBOL = "icu4s_locales_v1"
LOCALE_SYMBOL = "icu4s_locale_"
CALENDAR_SYMBOL = "icu4s_calendar_"
ZONE_SYMBOL = "icu4s_zone_"
CURRENCY_SYMBOL = "icu4s_currency_"
TRANSLITERATOR_SYMBOL = "icu4s_translit_"   # + the 8 hexadecimal digits of the identifier's key (decision 147)
UNIT_SYMBOL = "icu4s_unit_"
CALENDAR_FUNCTION = "icu4s_fields_"    # code of the library, not data: the function of a calendar
# kind -> symbol
SYMBOLS = {
    "names/regions": "icu4s_names_regions_v1",
    "dates/names": "icu4s_dates_names_v1",
    "numbers": "icu4s_numbers_v1",
    "dates/patterns": "icu4s_dates_patterns_v1",
    "zones/rules": "icu4s_zones_rules_v1",
    "zones/names": "icu4s_zones_names_v1",
    "plurals": "icu4s_plurals_v1",
    "numbers/compact": "icu4s_numbers_compact_v1",
    "currencies": "icu4s_currencies_v1",
    "units": "icu4s_units_v1",
    "units/conversion": "icu4s_units_conversion_v1",
    "names/languages": "icu4s_names_languages_v1",
    "names/scripts": "icu4s_names_scripts_v1",
    "names/locales": "icu4s_names_locales_v1",
    "converters": "icu4s_converters_v1",
    "converters/names": "icu4s_converters_names_v1",
    "dates/relative": "icu4s_dates_relative_v1",
    "dates/intervals": "icu4s_dates_intervals_v1",
    "regions/preferences": "icu4s_regions_preferences_v1",
    "lists": "icu4s_lists_v1",
    "normalization": "icu4s_normalization_v1",
    "normalization/compat": "icu4s_normalization_compat_v1",
    "segmentation/grapheme": "icu4s_segmentation_grapheme_v1",
    "segmentation/word": "icu4s_segmentation_word_v1",
    "segmentation/sentence": "icu4s_segmentation_sentence_v1",
    "casemap": "icu4s_casemap_v1",
    "casemap/title": "icu4s_casemap_title_v1",
    "segmentation/line": "icu4s_segmentation_line_v1",
    "segmentation/line/styles": "icu4s_segmentation_line_styles_v1",
    "segmentation/dictionaries": "icu4s_segmentation_dictionaries_v1",
    "segmentation/sentence/abbreviations": "icu4s_segmentation_sentence_abbreviations_v1",
    "names/person": "icu4s_names_person_v1",
    "locales/transforms": "icu4s_locales_transforms_v1",
    "collation": "icu4s_collation_v1",
    "collation/types": "icu4s_collation_types_v1",
    "bidi": "icu4s_bidi_v1",
    "idna": "icu4s_idna_v1",
    "spoof": "icu4s_spoof_v1",
    "alphaindex": "icu4s_alphaindex_v1",
    "alphaindex/english": "icu4s_alphaindex_english_v1",
    "collation/implicithan": "icu4s_collation_implicithan_v1",
    "charsetdetection": "icu4s_charsetdetection_v1",
    "gender": "icu4s_gender_v1",
    "numbers/spellout": "icu4s_numbers_spellout_v1",
    "stringprep/rfc3491": "icu4s_stringprep_rfc3491_v1",
    "stringprep/rfc3530cs": "icu4s_stringprep_rfc3530cs_v1",
    "stringprep/rfc3530csci": "icu4s_stringprep_rfc3530csci_v1",
    "stringprep/rfc3530mixp": "icu4s_stringprep_rfc3530mixp_v1",
    "stringprep/rfc3722": "icu4s_stringprep_rfc3722_v1",
    "stringprep/rfc3920node": "icu4s_stringprep_rfc3920node_v1",
    "stringprep/rfc3920res": "icu4s_stringprep_rfc3920res_v1",
    "stringprep/rfc4011": "icu4s_stringprep_rfc4011_v1",
    "stringprep/rfc4013": "icu4s_stringprep_rfc4013_v1",
    "stringprep/rfc4505": "icu4s_stringprep_rfc4505_v1",
    "stringprep/rfc4518": "icu4s_stringprep_rfc4518_v1",
    "stringprep/rfc4518ci": "icu4s_stringprep_rfc4518ci_v1",
    "stringprep/unicode32": "icu4s_stringprep_unicode32_v1",
    "transliteration": "icu4s_transliteration_v1",
    "unicodeset/patterns": "icu4s_unicodeset_patterns_v1",
}
# The kinds of the Unicode properties (decision 132).
SYMBOLS.update({row[1]: kind_properties.symbol(row[1]) for row in kind_properties.property_list()})
# The values that app code names: (Swift type, C type, Swift name of the value, what it is, [(field, kind)]).
# A value refers to the tables of its kinds and to the list of locales.
VALUES = [
    ("RegionNames", "icu4s_display_names", "regions", "The display names of regions", [("table", "names/regions")]),
    ("ListFormat", "icu4s_list_format", "table", "Lists: a, b, and c", [("table", "lists")]),
    ("CanonicalNormalization", "icu4s_canonical_normalization", "table", "Normalization: NFC and NFD", [("table", "normalization")]),
    ("CompatibilityNormalization", "icu4s_compatibility_normalization", "tables", "Normalization: NFKC and NFKD",
     [("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("GraphemeSegmentation", "icu4s_grapheme_segmentation", "table", "Grapheme clusters: the characters that a user sees", [("table", "segmentation/grapheme")]),
    ("WordSegmentation", "icu4s_word_segmentation", "table", "Words", [("table", "segmentation/word"), ("dictionaries", "segmentation/dictionaries")]),
    ("SentenceSegmentation", "icu4s_sentence_segmentation", "table", "Sentences", [("table", "segmentation/sentence")]),
    ("PersonNameData", "icu4s_person_name_data", "tables", "Person names (CLDR's personNames; decision 207)",
     [("names", "names/person"), ("script", "properties/sc"), ("casemap", "casemap"), ("title", "casemap/title"),
      ("word", "segmentation/word"), ("dictionaries", "segmentation/dictionaries"), ("grapheme", "segmentation/grapheme")]),
    ("SentenceAbbreviationSegmentation", "icu4s_sentence_abbreviation_segmentation", "tables",
     "Sentences with no break after abbreviations (ICU4C's ss=standard)",
     [("table", "segmentation/sentence"), ("abbreviations", "segmentation/sentence/abbreviations")]),
    ("LineSegmentation", "icu4s_line_segmentation", "table", "Lines: where a text may wrap", [("table", "segmentation/line"), ("dictionaries", "segmentation/dictionaries")]),
    ("LineStyleSegmentation", "icu4s_line_style_segmentation", "tables", "Lines in the styles of ICU4C's lb and lw keywords",
     [("line", "segmentation/line"), ("styles", "segmentation/line/styles"), ("dictionaries", "segmentation/dictionaries")]),
    ("CaseMapData", "icu4s_case_map_data", "table", "Case mapping: lower case, upper case, folding", [("table", "casemap")]),
    ("BidiData", "icu4s_bidi_data", "table", "The bidirectional algorithm (UAX #9)", [("table", "bidi")]),
    ("IDNAData", "icu4s_idna_data", "tables", "IDNA (UTS #46)", [("idna", "idna"), ("normalization", "normalization")]),
    ("SpoofData", "icu4s_spoof_data", "tables", "Spoof checking (UTS #39)", [("spoof", "spoof"), ("normalization", "normalization")]),
    ("SpoofBidiData", "icu4s_spoof_bidi_data", "tables", "The bidi skeletons of spoof checking (UTS #39; decision 154)",
     [("bidi", "bidi"), ("generalCategory", "properties/gc")]),
    ("CharsetDetectionData", "icu4s_charset_detection_data", "table", "Charset detection", [("table", "charsetdetection")]),
    ("GenderData", "icu4s_gender_data", "table", "The gender of a list of persons", [("table", "gender")]),
    ("SpelledOutNumberData", "icu4s_spelled_out_number_data", "tables", "Spelled-out numbers: the rules of ICU's rule-based number format",
     [("rules", "numbers/spellout"), ("plurals", "plurals"), ("numbers", "numbers")]),
    ("LocaleTransformData", "icu4s_locale_transform_data", "table", "The likely subtags and aliases of locales (maximize, minimize, canonicalize)",
     [("table", "locales/transforms")]),
    ("UnicodeSetPatterns", "icu4s_unicodeset_patterns", "table", "The sets of the literal patterns of an app (decision 144)", [("table", "unicodeset/patterns")]),
    ("TransliterationData", "icu4s_transliteration_data", "tables", "Transliteration",
     [("rules", "transliteration"), ("canonical", "normalization"), ("compat", "normalization/compat"), ("casemap", "casemap"), ("title", "casemap/title"), ("word", "segmentation/word"), ("dictionaries", "segmentation/dictionaries")]),
    ("StringPrepRFC3491", "icu4s_stringprep_rfc3491", "tables", "StringPrep profile rfc3491",
     [("profile", "stringprep/rfc3491"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3530CS", "icu4s_stringprep_rfc3530cs", "tables", "StringPrep profile rfc3530cs",
     [("profile", "stringprep/rfc3530cs"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3530CSCI", "icu4s_stringprep_rfc3530csci", "tables", "StringPrep profile rfc3530csci",
     [("profile", "stringprep/rfc3530csci"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3530MIXP", "icu4s_stringprep_rfc3530mixp", "tables", "StringPrep profile rfc3530mixp",
     [("profile", "stringprep/rfc3530mixp"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3722", "icu4s_stringprep_rfc3722", "tables", "StringPrep profile rfc3722",
     [("profile", "stringprep/rfc3722"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3920NODE", "icu4s_stringprep_rfc3920node", "tables", "StringPrep profile rfc3920node",
     [("profile", "stringprep/rfc3920node"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC3920RES", "icu4s_stringprep_rfc3920res", "tables", "StringPrep profile rfc3920res",
     [("profile", "stringprep/rfc3920res"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC4011", "icu4s_stringprep_rfc4011", "tables", "StringPrep profile rfc4011",
     [("profile", "stringprep/rfc4011"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC4013", "icu4s_stringprep_rfc4013", "tables", "StringPrep profile rfc4013",
     [("profile", "stringprep/rfc4013"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC4505", "icu4s_stringprep_rfc4505", "tables", "StringPrep profile rfc4505",
     [("profile", "stringprep/rfc4505"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC4518", "icu4s_stringprep_rfc4518", "tables", "StringPrep profile rfc4518",
     [("profile", "stringprep/rfc4518"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("StringPrepRFC4518CI", "icu4s_stringprep_rfc4518ci", "tables", "StringPrep profile rfc4518ci",
     [("profile", "stringprep/rfc4518ci"), ("unicode32", "stringprep/unicode32"), ("bidi", "properties/bc"), ("canonical", "normalization"), ("compat", "normalization/compat")]),
    ("MessageFormatData", "icu4s_message_format_data", "tables", "Message formatting: numbers, plurals, dates, currencies",
     [("names", "dates/names"), ("patterns", "dates/patterns"), ("numbers", "numbers"), ("regions", "regions/preferences"),
      ("currencies", "currencies"), ("plurals", "plurals"), ("compact", "numbers/compact")]),
    ("AlphabeticIndexData", "icu4s_alphabetic_index_data", "tables", "The alphabetic index: buckets of names",
     [("buckets", "alphaindex"), ("collation", "collation"), ("normalization", "normalization")]),
    ("AlphabeticIndexEnglishData", "icu4s_alphabetic_index_english_data", "tables", "The alphabetic index with the labels of English added (decision 155)",
     [("buckets", "alphaindex/english"), ("collation", "collation"), ("normalization", "normalization")]),
    ("CollationTables", "icu4s_collation_tables", "tables", "Collation: the order of strings in a language",
     [("collation", "collation"), ("normalization", "normalization")]),
    ("CollationTypeTables", "icu4s_collation_type_tables", "tables", "Collation types other than the default: \"de-u-co-phonebk\", \"zh-u-co-stroke\"",
     [("types", "collation/types"), ("collation", "collation"), ("normalization", "normalization")]),
    ("TitleCaseMapData", "icu4s_title_case_map_data", "tables", "Title case", [("casemap", "casemap"), ("title", "casemap/title")]),
    ("LanguageNames", "icu4s_language_names", "table", "The display names of languages", [("table", "names/languages")]),
    ("ScriptNames", "icu4s_script_names", "table", "The display names of scripts", [("table", "names/scripts")]),
    ("LocaleDisplayNames", "icu4s_locale_display_names", "tables", "The display name of a locale: English (United States)",
     [("languages", "names/languages"), ("scripts", "names/scripts"), ("regions", "names/regions"), ("names", "names/locales")]),
    ("DateNames", "icu4s_date_names", "table", "The names of months, days, quarters and eras", [("table", "dates/names")]),
    ("DateFormat", "icu4s_date_format", "tables", "Date formatting",
     [("names", "dates/names"), ("patterns", "dates/patterns"), ("numbers", "numbers"), ("regions", "regions/preferences")]),
    ("TimeZones", "icu4s_time_zones", "table", "Time zones", [("rules", "zones/rules"), ("names", "zones/names")]),
    ("NumberFormat", "icu4s_number_format", "tables", "Number formatting", [("numbers", "numbers")]),
    ("CompactNumberFormat", "icu4s_compact_number_format", "tables", "Number formatting in compact notation (1.2K)",
     [("numbers", "numbers"), ("compact", "numbers/compact"), ("plurals", "plurals")]),
    ("CurrencyFormat", "icu4s_currency_format", "tables", "Amounts of money",
     [("numbers", "numbers"), ("currencies", "currencies"), ("plurals", "plurals")]),
    ("CompactCurrencyFormat", "icu4s_compact_currency_format", "tables", "Amounts of money in compact notation ($1.2K)",
     [("numbers", "numbers"), ("currencies", "currencies"), ("plurals", "plurals"), ("compact", "numbers/compact")]),
    ("UnitFormat", "icu4s_unit_format", "tables", "Numbers with a unit of measure (5 meters)",
     [("numbers", "numbers"), ("units", "units"), ("plurals", "plurals")]),
    ("CompactUnitFormat", "icu4s_compact_unit_format", "tables", "Numbers with a unit of measure in compact notation (5K meters)",
     [("numbers", "numbers"), ("units", "units"), ("plurals", "plurals"), ("compact", "numbers/compact")]),
    ("UnitConversion", "icu4s_unit_conversion", "tables", "The conversion of units of measure",
     [("units", "units"), ("conversion", "units/conversion")]),
    ("ConvertedUnitFormat", "icu4s_converted_unit_format", "tables",
     "Numbers with a unit of measure that are converted: mixed units (5 ft, 3 in), and the unit that a region prefers",
     [("numbers", "numbers"), ("units", "units"), ("plurals", "plurals"), ("conversion", "units/conversion")]),
    ("PluralRules", "icu4s_plural_rules", "table", "The plural rules: which form of a word goes with a number", [("table", "plurals")]),
    ("ConverterTables", "icu4s_converter_tables", "table", "The tables of the converters between Unicode and other charsets", [("table", "converters")]),
    ("ConverterNames", "icu4s_converter_names", "table", "The names of the converters: aliases, and the names in standards (IANA, MIME, ...)",
     [("table", "converters/names")]),
    ("RelativeDateFormat", "icu4s_relative_date_format", "tables", "Relative dates and times (yesterday, in 3 days, last Monday)",
     [("relative", "dates/relative"), ("numbers", "numbers"), ("plurals", "plurals")]),
    ("RelativeDateStyleFormat", "icu4s_relative_date_style_format", "tables", "Date formatting with relative days (today, yesterday, 10:30)",
     [("names", "dates/names"), ("patterns", "dates/patterns"), ("numbers", "numbers"), ("relative", "dates/relative"),
      ("regions", "regions/preferences")]),
    ("DateIntervalFormat", "icu4s_date_interval_format", "tables", "Date intervals (Jan 10 – 20, 2007)",
     [("names", "dates/names"), ("patterns", "dates/patterns"), ("numbers", "numbers"), ("intervals", "dates/intervals"),
      ("regions", "regions/preferences")]),
]
VALUES += kind_properties.c_values()   # the Unicode properties (decision 132)


def pack(args):
    shipped = set(open(args.locales).read().split())
    locales = tables.LocaleList(cldr.parents_of(args.cldr, shipped))
    rules = ZoneRules()
    numbers = Numbers(args.cldr)
    kinds = [Regions(), DateNames(args.cldr), numbers, DatePatterns(), rules, ZoneNames(args.cldr, rules), Plurals(args.cldr), Compact(),
             Currencies(args.cldr, numbers), Units(args.cldr), UnitConversion(args.cldr), Languages(args.cldr), Scripts(), LocaleNames(args.cldr),
             Converters(args.mappings), ConverterNames(args.mappings), RelativeDates(args.cldr), DateIntervals(), RegionPreferences(args.cldr), Lists(),
             Spellout(args.cldr)]
    normalization = Normalization(os.path.join(args.unidata, "norm2"))
    kinds += [normalization, NormalizationCompat(normalization)]
    segmentation = Segmentation(os.path.join(os.path.dirname(args.unidata), "brkitr"), args.brk)
    kinds += [segmentation, SegmentationOther(segmentation, "segmentation/word"), SegmentationOther(segmentation, "segmentation/sentence"),
              SegmentationOther(segmentation, "segmentation/line"), SegmentationOther(segmentation, "segmentation/line/styles"),
              SegmentationDictionaries(args.dictionaries), SentenceAbbreviations(os.path.join(os.path.dirname(args.unidata), "brkitr")),
              PersonNames(args.cldr, kind_properties.EXPORT)]
    kinds += [CaseMap(os.path.dirname(os.path.dirname(args.unidata)), args.unidata), CaseMapTitle(args.unidata), Collation(args.collation), CollationTypes(args.collation), Bidi(args.unidata), IDNA(), Spoof(), AlphaIndex(), AlphaIndexEnglish(), CollationImplicithanRoot(args.collation), CharsetDetection(), Gender(args.cldr), Locales(args.cldr)] + kind_stringprep.kinds() + [Transliteration(args.cldr), UnicodeSetPatterns()] + kind_properties.kinds()
    for locale, root in cldr.main_files(args.cldr, shipped):
        for kind in kinds:
            kind.read(locale, root)
    finished = {kind.kind: kind.finish(locales) for kind in kinds}
    # The alias locales of ICU ("zh-TW" is "zh-Hant-TW"): in the list, with the locale that they are a name for
    # as their parent. They have no entries. A lookup of an alias goes on at once in its locale.
    aliases = dict(line.split("\t") for line in open(args.aliases, encoding="utf-8").read().splitlines())
    # The identifiers that ICU4C sends at run time to another locale than their truncation (getParentLocaleID of
    # uresbund.cpp): CLDR's parent locales ("es-JP" is "es-419"), and a language and a region whose likely script is
    # not the language's ("zh-US" is "zh-Hant"; "az-IR" is "az-Arab", which has no data: root). Decision 93.
    fallbacks = [identifier for identifier, target in runtime_fallbacks(args.cldr, locales.parents) if aliases.setdefault(identifier, target) == target]
    locales.parents.update(aliases)
    # Their plural rules are those of their language: ICU4C finds plural rules by truncation ("pt-FR" is "pt", not
    # "pt-PT"; "az-IR" is "az", not root).
    for identifier in fallbacks:
        language = identifier.split("-")[0]
        for key in (0, 1):
            wanted = finished["plurals"].lookup(locales, language, key)[0]
            if finished["plurals"].lookup(locales, identifier, key)[0] != wanted:
                finished["plurals"].entries.setdefault(identifier, {})[key] = wanted
    # 2 values of a locale are from its region, and ICU4C takes the region of the identifier that the caller
    # gave. So an alias has an entry where the region of its own identifier gives another value.
    names, zones = finished["dates/names"], finished["zones/names"]
    # The calendar of ICU4C's pattern generator for an identifier that names none (DataBuild/icu-calendar-defaults.txt,
    # from ICU4C's data: CLDR's files do not have it).
    for line in open(args.calendar_defaults, encoding="utf-8").read().splitlines():
        locale, calendar = line.split("\t")
        if locale in locales.parents and locale != "und":   # root's is "gregorian", as no value
            names.entries.setdefault(locale, {})[tables.PATTERN_CALENDAR_KEY] = calendar
    plurals_kind = next(kind for kind in kinds if kind.kind == "plurals")
    for alias in aliases:
        names.entries.setdefault(alias, {})[tables.ALIAS_KEY] = "1"
        # The day period rules: ICU4C finds them by the identifier and its truncations, with no alias
        # (DayPeriodRules::getInstance): "in" has none, "az-IR" has those of "az". "" is none.
        steps = alias.split("-")
        rules = next((names.entries[step][tables.DAY_PERIOD_RULES_KEY] for step in ("-".join(steps[:n]) for n in range(len(steps), 0, -1))
                      if step in names.entries and tables.DAY_PERIOD_RULES_KEY in names.entries[step]), "")
        if (names.lookup(locales, alias, tables.DAY_PERIOD_RULES_KEY)[0] or "") != rules:
            names.entries[alias][tables.DAY_PERIOD_RULES_KEY] = rules
        # The plural ranges: ICU4C takes them by the language of the identifier ("in" has none; "id" has some).
        ranges = plurals_kind.ranges.get(alias.split("-")[0], "")
        if finished["plurals"].lookup(locales, alias, 2)[0] != ranges:
            finished["plurals"].entries.setdefault(alias, {})[2] = ranges
        region = tables.region_of_identifier(alias)
        if region:
            # The week rule: "en-RH" is "en-ZW", but CLDR has no week rule for RH, so it has the rule of the world.
            rule = kinds[1].week_rule(region)
            if names.lookup(locales, alias, tables.WEEK_RULE_KEY)[0] != rule:
                names.entries.setdefault(alias, {})[tables.WEEK_RULE_KEY] = rule
            # The calendar of the region, the same way.
            calendar = kinds[1].calendar_of(region)
            if names.lookup(locales, alias, tables.CALENDAR_KEY)[0] != calendar:
                names.entries.setdefault(alias, {})[tables.CALENDAR_KEY] = calendar
            # The hour cycle of the language and the region of the identifier, for a region that CLDR's time data has
            # (a deprecated region, "NH", keeps the one of the record's locale: ICU4C replaces the region, "VU").
            hours = kinds[1].hour_cycle(alias.split("-")[0], region) if region in kinds[1].hours else None
            if hours and names.lookup(locales, alias, tables.HOUR_CYCLE_KEY)[0] != hours:
                names.entries.setdefault(alias, {})[tables.HOUR_CYCLE_KEY] = hours
        else:
            # The region for the generic names of zones: "ars" is "ar-SA", so its region is SA, not the one of "ar".
            for step in locales.chain(alias):
                wanted = tables.region_of_identifier(step) or zones.entries.get(step, {}).get(8)
                if wanted:
                    break
            if zones.lookup(locales, alias, 8)[0] != wanted:
                zones.entries.setdefault(alias, {})[8] = wanted
            # The region for the units of a usage, the same way (ICU4C takes it from the locale that the alias names:
            # "ars" writes a barometric pressure in hectopascals as "ar-SA", not in millibars as "ar", whose region is
            # EG; found 2026-11-25 by the usage monkey in every identifier).
            units = finished["units"]
            if wanted and units.lookup(locales, alias, tables.unit_key(7, 0, 0))[0] != wanted:
                units.entries.setdefault(alias, {})[tables.unit_key(7, 0, 0)] = wanted
    # The names of the weekdays and the date-time pattern for relative dates, as the finished date kinds give them
    # (after the alias records, which take the pattern of the calendar of their own region: "kk-AF" is Persian).
    next(kind for kind in kinds if kind.kind == "dates/relative").add_from_dates(finished["dates/names"], finished["dates/patterns"], locales)
    result = tables.DataSet(locales, finished)
    with open(args.out, "wb") as output:
        output.write(result.to_bytes())
    info_of(result)


def runtime_fallbacks(cldr_folder, parents):
    """The identifiers with no data that ICU4C sends at run time to another locale than their truncation, each with
    that locale: CLDR's parent locales of identifiers that the list does not have, and a language of the list with
    a region whose likely script is not the default script of the language (the locale of that script, or root)."""
    supplemental = os.path.join(cldr_folder, "supplemental")
    likely = dict(re.findall(r'<likelySubtag from="([^"]+)" to="([^"]+)"', open(os.path.join(supplemental, "likelySubtags.xml"), encoding="utf-8").read()))

    def script(key):
        parts = likely.get(key, "").split("_")
        return parts[1] if len(parts) > 1 and len(parts[1]) == 4 else None
    result = []
    languages = {locale.split("-")[0] for locale in parents if locale != "und"}
    for key in sorted(likely):
        parts = key.split("_")
        if len(parts) != 2 or parts[0] not in languages or len(parts[1]) not in (2, 3):
            continue
        language, region = parts
        own, default = script(key), script(language)
        identifier = language + "-" + region
        if own and default and own != default and identifier not in parents:
            target = language + "-" + own
            result.append((identifier, target if target in parents else "und"))
    data = open(os.path.join(supplemental, "supplementalData.xml"), encoding="utf-8").read()
    for parent, children in re.findall(r'<parentLocale parent="([^"]+)" locales="([^"]+)"', data):
        for child in children.split():
            identifier = child.replace("_", "-")
            if identifier not in parents and parent != "root" and parent.replace("_", "-") in parents:
                result.append((identifier, parent.replace("_", "-")))
    return result


def info_of(data):
    print("  %-16s %5d locales %39s %9s bytes" % ("the locales", len(data.locales.parents), "", format(len(data.locales.to_bytes()), ",")))
    total = len(data.locales.to_bytes())
    for table in data.tables.values():
        stats = table.stats(data.locales)
        total += stats["bytes"]
        print("  %-16s %5d locales with entries %7d entries %9s bytes of text %9s bytes" % (
            table.kind, stats["locales"], stats["entries"], format(stats["pool"], ","), format(stats["bytes"], ",")))
    print("  %-16s %55s %9s bytes" % ("in total", "", format(total, ",")))


def transliterator_member(identifier):
    """The Swift name of a transliterator (decision 147): lowerCamel of the parts of its identifier ("Greek-Latin" gives
    greekLatin, "Latin-ASCII" latinASCII, "am-am_Latn/BGN" amAmLatnBGN, "ASCII-Latin" asciiLatin)."""
    parts = [p for p in re.split(r"[^A-Za-z0-9]+", identifier) if p]
    first = parts[0].lower() if parts[0].isupper() and len(parts[0]) > 1 else parts[0][0].lower() + parts[0][1:]
    name = first + "".join(p[0].upper() + p[1:] for p in parts[1:])
    return name if name[0].isalpha() else "id" + name


def zone_symbol(identifier):
    """The symbol of a time zone, without the prefix: "Europe/Berlin" gives "Europe_Berlin", "Etc/GMT+5" gives
    "Etc_GMT_plus_5", "Etc/GMT-5" gives "Etc_GMT_minus_5". The tool has the same rule (Registry.zoneSymbol)."""
    out = ""
    for index, character in enumerate(identifier):
        digit_next = index + 1 < len(identifier) and identifier[index + 1].isdigit()
        if character == "+":
            out += "_plus_"
        elif character == "-" and digit_next and identifier[max(0, index - 3):index] == "GMT":
            out += "_minus_"
        elif character in "/-":
            out += "_"
        else:
            out += character
    return out


def swift_member(text):
    """de-AT gives de_AT. islamic-umalqura gives islamicUmalqura."""
    if text in tables.CALENDARS:
        parts = text.split("-")
        return parts[0] + "".join(part.capitalize() for part in parts[1:])
    return "root" if text == "und" else text.replace("-", "_")


def header(args):
    full = tables.read_pack(args.pack)
    locales = sorted(full.locales.parents)
    calendars = sorted({tables.CALENDAR_NAMES[code] for table in full.tables.values() for code in table.calendars})
    out = ["// Generated by DataBuild/build.py header. Do not edit.", "#ifndef CDATA_H", "#define CDATA_H", "#include <stdint.h>", "",
           "#define ICU4S_NAME(name) __attribute__((swift_name(name)))", "",
           "// The values of the enumerated Unicode properties as C enums (decision 146; DataBuild/kind_properties.py).",
           "#include \"PropertyValues.h\"", "",
           "// A value below refers to the symbols of its data. Its function is inline, so the references",
           "// are in the object file of the code that uses the value, not in the library.", "",
           "// The list of the locales of the data. Every table shares it.",
           "extern const uint8_t %s[];" % LOCALE_LIST_SYMBOL]
    out += ["", "// The tables, one for each kind."]
    out += ["extern const uint8_t %s[];   // %s" % (SYMBOLS[kind], kind) for kind in full.tables]
    for swift_type, c_type, member, what, fields in VALUES:
        # The documentation comments (`///`, `/** */`): Swift shows them on the imported types (D1, decision 179).
        members = " ".join("/** The table of the kind %s. */ const uint8_t * _Nonnull %s;" % (kind, field) for field, kind in fields)
        symbols = ", ".join(SYMBOLS[kind] for _, kind in fields)
        # Without the decision numbers: DocC shows the doc comments to an app's developers (CLAUDE.md).
        plain = re.sub(r"; decision \d+|\s*\(decision \d+\)", "", what)
        subject = plain[0].lower() + plain[1:] if plain[1:2].islower() else plain
        kinds = ", ".join(kind for _, kind in fields)
        out += ["", "// %s: %s." % (what, kinds),
                "/// The app's data for %s (%s %s). The data tool writes the tables into the app; the functions of this" % (
                    subject, "the kind" if len(fields) == 1 else "the kinds", kinds),
                "/// type read them.",
                "typedef struct ICU4S_NAME(\"%s\") %s { %s /** The list of the locales of the data, which every table shares. */ "
                "const uint8_t * _Nonnull locales; } %s;" % (swift_type, c_type, members, c_type),
                "/// The app's data for %s." % subject,
                "static inline %s %s_%s(void) ICU4S_NAME(\"getter:%s.%s()\") { %s value = { %s, %s }; return value; }" % (
                    c_type, c_type, member, swift_type, member, c_type, symbols, LOCALE_LIST_SYMBOL)]
    out += ["", "// Numbering systems written by rules (\"hant\", \"armn\"; decision 91). The data of an app defines the hook: it",
            "// returns the engine of the product RuleNumbers when the data has the rules of such a system, else NULL.",
            "// So an app links the engine only when it has such a system.",
            "typedef int32_t (*icu4s_rule_numbers_function)(const char * _Nonnull rules, const char * _Nonnull symbols, double value, "
            "char * _Nullable out, int32_t capacity);",
            "extern int32_t icu4s_rule_numbers_format(const char * _Nonnull rules, const char * _Nonnull symbols, double value, "
            "char * _Nullable out, int32_t capacity);",
            "extern icu4s_rule_numbers_function _Nullable icu4s_rule_numbers_hook(void);",
            "",
            "// The likely regions of languages (overnight T5, decision 202). The data of an app defines the hook: it returns the",
            "// engine of the product LikelySubtags when the data has the likely regions (an app asks for them), else NULL.",
            "typedef int32_t (*icu4s_likely_region_function)(const uint8_t * _Nonnull table, const char * _Nonnull identifier);",
            "extern int32_t icu4s_likely_region(const uint8_t * _Nonnull table, const char * _Nonnull identifier);",
            "extern icu4s_likely_region_function _Nullable icu4s_likely_subtags_hook(void);",
            "",
            "// The dictionaries of word and line breaking (overnight T6, decision 204). The data of an app defines the hook: it",
            "// returns the engine of the product SegmentationDictionaries when the data has a dictionary, else NULL.",
            "typedef int32_t (*icu4s_dictionary_breaks_function)(const uint8_t * _Nonnull table, const uint8_t * _Nonnull locales, "
            "const uint32_t * _Nonnull text, int32_t count, int32_t start, int32_t end, int32_t * _Nonnull breaks, int32_t capacity);",
            "// The engine of Chinese and Japanese (product SegmentationDictionariesCJ): the breaks inside a run; `canonical` and",
            "// `compat` are the tables of NFKC (the kinds normalization and normalization/compat): ICU4C matches a run in NFKC.",
            "typedef int32_t (*icu4s_cj_dictionary_breaks_function)(const void * _Nonnull trie, const uint8_t * _Nonnull locales, "
            "const uint8_t * _Nullable canonical, const uint8_t * _Nullable compat, const uint32_t * _Nonnull text, int32_t count, "
            "int32_t * _Nonnull breaks, int32_t capacity);",
            "extern int32_t icu4s_cj_dictionary_breaks(const void * _Nonnull trie, const uint8_t * _Nonnull locales, "
            "const uint8_t * _Nullable canonical, const uint8_t * _Nullable compat, const uint32_t * _Nonnull text, int32_t count, "
            "int32_t * _Nonnull breaks, int32_t capacity);",
            "// The engine; `cj` (with the tables of NFKC) when the data has the dictionary of Chinese and Japanese, else NULL.",
            "extern int32_t icu4s_dictionary_breaks(const uint8_t * _Nonnull table, const uint8_t * _Nonnull locales, "
            "icu4s_cj_dictionary_breaks_function _Nullable cj, const uint8_t * _Nullable canonical, "
            "const uint8_t * _Nullable compat, const uint32_t * _Nonnull text, int32_t count, int32_t start, int32_t end, int32_t * _Nonnull breaks, int32_t capacity);",
            "extern icu4s_dictionary_breaks_function _Nullable icu4s_dictionary_breaks_hook(void);",
            "",
            "// The converters with states (overnight T11): the product StatefulConverters opens one by its name (with the",
            "// tables of the data, or none for the algorithmic ones) into `out`, a Converter? of Swift, and gives 1; 0 when",
            "// it has none of that name. The data of an app defines the hook: the opener when the app links the product.",
            "typedef int32_t (*icu4s_stateful_converter_function)(const char * _Nonnull name, const uint8_t * _Nullable table, "
            "const uint8_t * _Nullable locales, void * _Nonnull out);",
            "extern int32_t icu4s_stateful_converter(const char * _Nonnull name, const uint8_t * _Nullable table, "
            "const uint8_t * _Nullable locales, void * _Nonnull out);",
            "extern icu4s_stateful_converter_function _Nullable icu4s_stateful_converters_hook(void);",
            "",
            "// The sets of the property queries of UnicodeSet's patterns made at run time (overnight T13, 2026-12-02): the",
            "// product UnicodePropertySource's evaluator, an object of Swift (Unmanaged, unretained). The data of an app defines",
            "// the hook: it returns `icu4s_unicodeset_properties()` when the app links the product, else NULL.",
            "extern const void * _Nonnull icu4s_unicodeset_properties(void);",
            "extern const void * _Nullable icu4s_unicodeset_properties_hook(void);",
            "",
            "// The forms of Unicode, Latin-1 and ASCII by name (overnight T18, 2026-12-06): the opener of the product",
            "// UnicodeConverters, which writes the converter of a name into `out` (a Converter? of Swift) and returns 1, else 0.",
            "// The data of an app defines the hook: it returns the opener when the app links the product, else NULL.",
            "typedef int32_t (*icu4s_unicode_converter_function)(const char * _Nonnull name, void * _Nonnull out);",
            "extern int32_t icu4s_unicode_converter(const char * _Nonnull name, void * _Nonnull out);",
            "extern icu4s_unicode_converter_function _Nullable icu4s_unicode_converters_hook(void);",
            "",
            "// The names of time zones in date patterns (overnight T17, 2026-12-06): the product TimeZoneNames' writer, an object",
            "// of Swift (Unmanaged, unretained). The data of an app defines the hook: it returns `icu4s_zone_names()` when the app",
            "// links the product, else NULL (a zone is then written as its offset).",
            "extern const void * _Nonnull icu4s_zone_names(void);",
            "extern const void * _Nullable icu4s_zone_names_hook(void);",
            "",
            "// The Unicode properties that the data of an app has (decision 144). The data of an app defines the hook: it lists",
            "// the property tables of the data by their kind codes, so that PropertySource.shipped (the properties of patterns",
            "// and transliteration) links only those. The data tool chooses them.",
            "typedef struct icu4s_property_table { int32_t code; const uint8_t * _Nonnull table; } icu4s_property_table;",
            "typedef struct icu4s_property_list { int32_t count; const icu4s_property_table * _Nullable tables; "
            "const uint8_t * _Nonnull locales; } icu4s_property_list;",
            "extern icu4s_property_list icu4s_property_source_hook(void);"]
    out += ["", "// The calendars: the values of the key \"calendar\".",
            "// A value refers to 2 symbols: the anchor of the calendar in the data, and the function of the library",
            "// that computes the fields of the calendar. So an app links the code of the calendars that it names, and no other.",
            "// leapMonth is 1 in a leap month of the Chinese calendar: the month has the number of the month before it.",
            "// daysInYear and daysInPreviousYear are for the week of the year. firstWeekday and minimalDays are -1,",
            "// or the week rule of the calendar itself (ISO 8601: Monday, 4 days) in place of the rule of the locale.",
            "typedef struct icu4s_date_fields { int32_t era, year, extendedYear, month, monthName, day, weekday, dayOfYear, "
            "hour, minute, second, millisecond, offset, relatedYear, daysInYear, daysInPreviousYear, firstWeekday, minimalDays, "
            "leapMonth; } icu4s_date_fields;",
            "typedef void (*icu4s_calendar_function)(double secondsSince1970, int32_t offset, icu4s_date_fields * _Nonnull fields);",
            "/// A calendar that the code names: `.gregorian`, `.hebrew`. The data tool gives the app the data of the calendars",
            "/// that its code names, and the app links the code of those calendars only.",
            "typedef struct ICU4S_NAME(\"CalendarIdentifier\") icu4s_calendar { /** The calendar's CLDR identifier: \"gregorian\". */ "
            "const char * _Nonnull identifier; /** The function of the library that computes the calendar's fields, for date "
            "formatting. */ icu4s_calendar_function _Nonnull fields; } icu4s_calendar;"]
    for name in calendars:
        symbol = CALENDAR_SYMBOL + name.replace("-", "_")
        function = CALENDAR_FUNCTION + name.replace("-", "_")
        out.append("extern const char %s[];" % symbol)
        out.append("extern void %s(double, int32_t, icu4s_date_fields * _Nonnull);" % function)
        out.append("static inline icu4s_calendar %s_value(void) ICU4S_NAME(\"getter:CalendarIdentifier.%s()\") { icu4s_calendar value = { %s, %s }; return value; }"
                   % (symbol, swift_member(name), symbol, function))
    if "zones/rules" in full.tables:
        zones = full.tables["zones/rules"].strings
        symbols = {zone_symbol(zone) for zone in zones}
        if len(symbols) != len(zones) or len({symbol.lower() for symbol in symbols}) != len(zones):
            sys.exit("2 time zones have the same symbol or the same Swift name")
        out += ["", "// The time zones: the values of the key \"zone\".",
                "/// A time zone that the code names: `.europe_berlin`. The data tool gives the app the rules and names of the zones",
                "/// that its code names.",
                "typedef struct ICU4S_NAME(\"TimeZoneIdentifier\") icu4s_zone { /** The zone's identifier: \"Europe/Berlin\". */ "
                "const char * _Nonnull identifier; } icu4s_zone;"]
        for zone in zones:
            symbol = ZONE_SYMBOL + zone_symbol(zone)
            out.append("extern const char %s[];" % symbol)
            out.append("static inline icu4s_zone %s_value(void) ICU4S_NAME(\"getter:TimeZoneIdentifier.%s()\") { icu4s_zone value = { %s }; return value; }"
                       % (symbol, zone_symbol(zone).lower(), symbol))
    if "transliteration" in full.tables:
        # The transliterators of the data: the values of the key "id" (decision 147). The symbol has the key of the
        # identifier (tables.transliteration_key of it in lower case), which both data tools compute.
        ids = sorted(value.decode("utf-8").split("\t")[1] for value in full.tables["transliteration"].entries.get("und", {}).values()
                     if value.startswith(b"deps\t"))
        names = {identifier: transliterator_member(identifier) for identifier in ids}
        if len(set(names.values())) != len(ids):
            sys.exit("2 transliterators have the same Swift name")
        out += ["", "// The transliterators: the values of the key \"id\" (decision 147). A value refers to an anchor that the data",
                "// of the app defines for the transliterators it ships, so that the data tool sees which ones the app uses.",
                "/// A transliterator that the code names: `.latinASCII`. The data tool gives the app the rules of the transliterators",
                "/// that its code names.",
                "typedef struct ICU4S_NAME(\"TransliteratorIdentifier\") icu4s_transliterator { /** The transliterator's identifier: "
                "\"Latin-ASCII\". */ const char * _Nonnull identifier; } icu4s_transliterator;"]
        for identifier in ids:
            symbol = TRANSLITERATOR_SYMBOL + "%08x" % tables.transliteration_key(identifier.lower())
            out.append("extern const char %s[];   // %s" % (symbol, identifier))
            out.append("static inline icu4s_transliterator %s_value(void) ICU4S_NAME(\"getter:TransliteratorIdentifier.%s()\") { icu4s_transliterator value = { %s }; return value; }"
                       % (symbol, names[identifier], symbol))
    if "currencies" in full.tables:
        out += ["", "// The currencies: the values of the key \"currency\".",
                "/// A currency that the code names: `.eur`. The data tool gives the app the data of the currencies that its code names.",
                "typedef struct ICU4S_NAME(\"CurrencyIdentifier\") icu4s_currency { /** The currency's 3 letters (ISO 4217): \"EUR\". */ "
                "const char * _Nonnull code; } icu4s_currency;"]
        for code in full.tables["currencies"].currencies():
            symbol = CURRENCY_SYMBOL + code
            out.append("extern const char %s[];" % symbol)
            out.append("static inline icu4s_currency %s_value(void) ICU4S_NAME(\"getter:CurrencyIdentifier.%s()\") { icu4s_currency value = { %s }; return value; }"
                       % (symbol, code.lower(), symbol))
    if "units" in full.tables:
        out += ["", "// The units of measure: the values of the key \"unit\".",
                "/// A unit of measure that the code names: `.meter`, `.kilometerPerHour`. The data tool gives the app the data of the",
                "/// units that its code names.",
                "typedef struct ICU4S_NAME(\"UnitIdentifier\") icu4s_unit { /** The unit's CLDR name: \"kilometer-per-hour\". */ "
                "const char * _Nonnull identifier; } icu4s_unit;"]
        for name in sorted(unit.split("-", 1)[1] for unit in full.tables["units"].units()):
            # "kilometer-per-hour" is kilometerPerHour in Swift.
            parts = name.split("-")
            member = parts[0] + "".join(part.capitalize() for part in parts[1:])
            symbol = UNIT_SYMBOL + name.replace("-", "_")
            out.append("extern const char %s[];" % symbol)
            out.append("static inline icu4s_unit %s_value(void) ICU4S_NAME(\"getter:UnitIdentifier.%s()\") { icu4s_unit value = { %s }; return value; }"
                       % (symbol, member, symbol))
    out += ["", "// The locales.",
            "/// A locale that the code names: `.de`, `.de_AT`, `.root`. The data tool gives the app the data of the locales that its",
            "/// code names.",
            "typedef struct ICU4S_NAME(\"LocaleIdentifier\") icu4s_locale { /** The locale's identifier: \"de-AT\". */ "
            "const char * _Nonnull identifier; } icu4s_locale;"]
    for locale in locales:
        symbol = LOCALE_SYMBOL + locale.replace("-", "_")
        out.append("extern const char %s[];" % symbol)
        out.append("static inline icu4s_locale %s_value(void) ICU4S_NAME(\"getter:LocaleIdentifier.%s()\") { icu4s_locale value = { %s }; return value; }"
                   % (symbol, swift_member(locale), symbol))
    out += ["", "#endif", ""]
    with open(args.out, "w") as output:
        output.write("\n".join(out))
    print("wrote the header: %d kinds, %d calendars, %d locales" % (len(full.tables), len(calendars), len(locales)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=["pack", "header", "info"])
    parser.add_argument("--cldr")
    parser.add_argument("--mappings", default="work/icu-mappings", help="ICU4C's mapping files of converters (Scripts/get-icu-mappings.sh)")
    parser.add_argument("--unidata", default=os.path.join(os.path.dirname(HERE), "experiments", "02-icu4c-manifest", "work", "src", "icu4c", "source", "data", "unidata"),
                        help="the Unicode data of ICU4C's sources (normalization: norm2/nfc.txt, nfkc.txt)")
    parser.add_argument("--brk", default=os.path.join(os.path.dirname(HERE), "experiments", "02-icu4c-manifest", "work", "build-full", "data", "out", "build", "icudt80l", "brkitr"),
                        help="the break rules of ICU4C as its data build compiled them (segmentation)")
    parser.add_argument("--collation", default="work/icu-collation", help="ICU4C's collation data (Scripts/get-icu-collation.sh)")
    parser.add_argument("--dictionaries", default="work/icu-dictionaries", help="ICU4C's dictionaries of word breaking (Scripts/get-icu-dictionaries.sh)")
    parser.add_argument("--locales", default=os.path.join(HERE, "icu-locales.txt"))
    parser.add_argument("--aliases", default=os.path.join(HERE, "icu-locale-aliases.txt"))
    parser.add_argument("--calendar-defaults", default=os.path.join(HERE, "icu-calendar-defaults.txt"))
    parser.add_argument("--pack")
    parser.add_argument("--out")
    arguments = parser.parse_args()
    if arguments.command == "pack":
        pack(arguments)
    elif arguments.command == "header":
        header(arguments)
    else:
        info_of(tables.read_pack(arguments.pack))
