"""The kind units: the patterns and the names of units of measure in each locale ("{0} meters", "{0} m").

From common/main of CLDR (units/unitLength).

A key is 32 bits: unit (16 bits), width (2 bits), case (5 bits), gender (3 bits), form (6 bits).

    unit        what the entry belongs to:
                1 "per", 2 "times": the patterns that join 2 units ("{0} per {1}", "{0}⋅{1}"), form 0
                3 "power2", 4 "power3": the patterns for a square and a cube ("square {0}"), by plural form,
                  gender and case
                5 the rules of the language for the parts of a compound unit (grammaticalFeatures.xml), width 0:
                  form 0 the case of the 2 parts of "a per b", form 1 the plural form of the 2 parts of "a times b",
                  form 2 the case of the 2 parts of "a times b", form 3 the case of the 2 parts of a power.
                  The text is the 2 values with a comma: "compound,accusative" ("compound": as the whole unit).
                6 the patterns that join the parts of a mixed unit ("5 ft, 3 in"): the list patterns of CLDR of the
                  types unit (width 0), unit-short (width 1), unit-narrow (width 2), and the standard list
                  pattern (width 3). Form 0 for 2 parts ("{0}, {1}"), 1 for the start of a list, 2 for its
                  middle, 3 for its end. Root says: what the types unit and unit-narrow do not have is in
                  unit-short, and what that does not have is in the standard pattern; the library looks there.
                7 the region of a locale with no region in its identifier ("US" for "en"), from the likely subtags
                  of CLDR: width 0, form 0. The unit that a number is written in for a usage is by region.
                8 and up: a prefix ("kilo{0}"), form 0: 8 + its place in PREFIXES
                40 the patterns of a duration in numbers (CLDR's durationUnit, for MeasureFormat's numeric width),
                  width 0: form 0 hours and minutes ("h:mm"), 1 minutes and seconds ("m:ss"), 2 all 3 ("h:mm:ss")
                64 and up: a unit: see unit_number() of tables.py. The number is made from the letters of the
                  unit ("meter", "kilometer-per-hour"), without its category ("length-").
    width       0 long ("5 meters"), 1 short ("5 m"), 2 narrow ("5m")
    case        0 for no case (the nominative); else 1 + its place in CASES. Only patterns in the long width
                have cases.
    gender      0 for none; else 1 + its place in GENDERS. Only the patterns of a power have a gender.
    form        0 to 5: the pattern for a plural form (0 zero, 1 one, 2 two, 3 few, 4 many, 5 other)
                6       the name of the unit ("meters")
                7       the pattern for "per this unit" ("{0} per meter")
                8       the gender of the unit (long width only): "masculine"
                In root only, width short:
                9       the unit as CLDR writes it, with its category ("length-meter"). The library checks
                        with it that a unit is the one that it asked for.
                10      "the same as this other unit": its name with its category ("duration-year")
                11      a simple unit, of which compound units are made (units.xml: convertUnits): the number
                        of its quantity, its own number (both give the order of the parts of a compound unit, as
                        in ICU4C), and its name: "13 82 meter"
                12      an old name of a unit, and the name that takes its place: "metric-ton tonne"

What a locale does not have in the long or in the narrow width, it has in the short width: CLDR says so in
root. The library looks there, form by form, as ICU4C does. So a table has no entry for it.

No section.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

import cldr
import tables

WIDTHS = {"long": 0, "short": 1, "narrow": 2}
PLURALS = {"zero": 0, "one": 1, "two": 2, "few": 3, "many": 4, "other": 5}
NAME, PER, GENDER, IDENTIFIER, SAME_AS, SIMPLE, OLD_NAME = 6, 7, 8, 9, 10, 11, 12
DERIVATIONS = 5
LISTS = 6
# The patterns of a duration in numbers, by their type in CLDR.
DURATION = 40
DURATIONS = ["hm", "ms", "hms"]
REGION = 7
LIST_TYPES = {"unit": 0, "unit-short": 1, "unit-narrow": 2, None: 3}
LIST_PARTS = {"2": 0, "start": 1, "middle": 2, "end": 3}
RULES = [("case", "per"), ("plural", "times"), ("case", "times"), ("case", "power")]
NO_COUNT = 15       # only inside the build
COMPOUND = {"per": 1, "times": 2, "power2": 3, "power3": 4}

key = tables.unit_key


class Units:
    kind = "units"

    def __init__(self, cldr_folder):
        self.own = {}
        self.skipped = {"draft": 0, "alt": 0, "inherit": 0}
        self.units = {}     # number -> the unit with its category
        self.names = {}     # number -> the name that has it
        self.root = {}      # what root has from the supplemental data
        self.cldr_folder = cldr_folder
        units = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "units.xml")).getroot()
        # The simple units, in the order of ICU4C: by name, and the kilogram is not one of them (the gram is).
        quantities = [element.get("baseUnit") for element in units.iter("unitQuantity")]
        targets = {element.get("source"): element.get("baseUnit") for element in units.iter("convertUnit")}
        for index, name in enumerate(sorted(name for name in targets if name != "kilogram")):
            self.root[key(self.number(name), 1, SIMPLE)] = "%d %d %s" % (quantities.index(targets[name]), index, name)
        for alias in units.iter("unitAlias"):
            self.root[key(self.number(alias.get("type")), 1, OLD_NAME)] = "%s %s" % (alias.get("type"), alias.get("replacement"))
        # The rules for the parts of a compound unit, by language. A language with rules that lacks one of them
        # has no value there (as ICU4C reads it), not the value of root.
        self.derivations = {}
        features = ElementTree.parse(os.path.join(cldr_folder, "supplemental", "grammaticalFeatures.xml")).getroot()
        for block in features.findall("./grammaticalData/grammaticalDerivations"):
            rules = {(element.get("feature"), element.get("structure")): "%s,%s" % (element.get("value0"), element.get("value1"))
                     for element in block.findall("deriveComponent")}
            for language in block.get("locales").split():
                self.derivations[cldr.locale_of_file(language)] = {key(DERIVATIONS, 0, form): rules.get(rule, ",") for form, rule in enumerate(RULES)}
        # What a language has: its plural forms, and the cases of its units (rule 2 of the marks, below).
        self.plural_categories, self.unit_cases, self.unit_genders = {}, {}, {}
        supplemental = os.path.join(cldr_folder, "supplemental")
        for rules in ElementTree.parse(os.path.join(supplemental, "plurals.xml")).getroot().findall("./plurals[@type='cardinal']/pluralRules"):
            categories = {rule.get("count") for rule in rules.findall("pluralRule")}
            for language in rules.get("locales").split():
                self.plural_categories[language] = categories
        for features in ElementTree.parse(os.path.join(supplemental, "grammaticalFeatures.xml")).getroot().findall(
                "./grammaticalData/grammaticalFeatures[@targets='nominal']"):
            general = [element.get("values", "").split() for element in features.findall("grammaticalCase") if element.get("scope") is None]
            for_units = [element.get("values", "").split() for element in features.findall("grammaticalCase") if element.get("scope") == "units"]
            genders = [element.get("values", "").split() for element in features.findall("grammaticalGender") if element.get("scope") is None]
            unit_genders = [element.get("values", "").split() for element in features.findall("grammaticalGender") if element.get("scope") == "units"]
            for language in features.get("locales").split():
                self.unit_cases[language] = set((for_units or general or [[]])[0])
                self.unit_genders[language] = set((unit_genders or genders or [[]])[0])

    def unit(self, name):
        """The number of a unit of CLDR ("length-meter"). Two units with one number stop the build."""
        number = self.number(name.split("-", 1)[1])
        self.units.setdefault(number, name)
        return number

    def number(self, name):
        """The number of a name of a unit ("meter"). Two names with one number stop the build."""
        number = tables.unit_number(name)
        if self.names.setdefault(number, name) != name:
            sys.exit("the units %s and %s have the same number: tables.unit_number() needs another rule" % (name, self.names[number]))
        return number

    def read(self, locale, root):
        entries = self.own.setdefault(locale, {})

        def put(a_key, element):
            # CLDR's mark "the value that is inherited" stays until finish(): it is not the same as no value.
            inherited = element.text == cldr.INHERIT and element.get("draft") not in cldr.SKIPPED_DRAFTS and not element.get("alt")
            if inherited or cldr.usable(element, self.skipped):
                entries[a_key] = element.text or ""

        def number_of(mapping, value, what):
            if value is None:
                return 0
            if value not in mapping:
                sys.exit("%s: a unit pattern with the %s %s" % (locale, what, value))
            return 1 + mapping[value]

        for pattern in root.findall("./listPatterns/listPattern"):
            if pattern.get("type") not in LIST_TYPES:
                continue
            if pattern.find("alias") is not None:
                # Root: unit and unit-narrow are unit-short, unit-short is the standard pattern. In the code of the library.
                expected = {"unit": "../listPattern[@type='unit-short']", "unit-narrow": "../listPattern[@type='unit-short']",
                            "unit-short": "../listPattern"}
                if locale != "und" or pattern.find("alias").get("path") != expected.get(pattern.get("type")):
                    sys.exit("%s: an alias of list patterns that the reader does not know" % locale)
                continue
            for part in pattern.findall("listPatternPart"):
                if part.get("type") in LIST_PARTS and cldr.usable(part, self.skipped):
                    entries[key(LISTS, LIST_TYPES[pattern.get("type")], LIST_PARTS[part.get("type")])] = part.text or ""
        for element in root.findall("./units/durationUnit"):
            pattern = element.find("durationUnitPattern")
            if element.get("type") in DURATIONS and pattern is not None:
                put(key(DURATION, 0, DURATIONS.index(element.get("type"))), pattern)
        for length in root.findall("./units/unitLength"):
            width = WIDTHS[length.get("type")]
            alias = length.find("alias")
            if alias is not None:
                # Root: "the long and the narrow patterns are the short patterns". The library has this rule in its code.
                if locale != "und" or alias.get("path") != "../unitLength[@type='short']":
                    sys.exit("%s: an alias of unit patterns that the reader does not know" % locale)
                continue
            for compound in length.findall("compoundUnit"):
                name = compound.get("type")
                if name in COMPOUND:
                    number = COMPOUND[name]
                elif name in tables.UNIT_PREFIXES:
                    number = 8 + tables.UNIT_PREFIXES.index(name)
                else:
                    sys.exit("%s: a compound unit of the type %s" % (locale, name))
                for element in compound:
                    if element.tag in ("compoundUnitPattern", "unitPrefixPattern"):
                        put(key(number, width), element)
                    elif element.tag == "compoundUnitPattern1":
                        if element.get("count") is None:
                            # The pattern with no plural form: the data of ICU4C does not have it, but a mark for a
                            # plural form can stand for it. It is here until finish(), as the form NO_COUNT.
                            put(key(number, width, NO_COUNT, number_of(tables.UNIT_CASES_INDEX, element.get("case"), "case"),
                                    number_of(tables.UNIT_GENDERS_INDEX, element.get("gender"), "gender")), element)
                            continue
                        if element.get("count") not in PLURALS:
                            sys.exit("%s: a pattern of %s for the plural form %s" % (locale, name, element.get("count")))
                        put(key(number, width, PLURALS[element.get("count")], number_of(tables.UNIT_CASES_INDEX, element.get("case"), "case"),
                                number_of(tables.UNIT_GENDERS_INDEX, element.get("gender"), "gender")), element)
                    else:
                        sys.exit("%s: %s in a compound unit" % (locale, element.tag))
            for unit in length.findall("unit"):
                number = self.unit(unit.get("type"))
                for element in unit:
                    if element.tag == "alias":
                        match = re.fullmatch(r"\.\./unit\[@type='([\w-]+)'\]", element.get("path"))
                        if locale != "und" or width != 1 or not match:
                            sys.exit("%s: an alias of a unit that the reader does not know" % locale)
                        entries[key(number, 1, SAME_AS)] = match.group(1)
                    elif element.tag == "displayName":
                        put(key(number, width, NAME), element)
                    elif element.tag == "perUnitPattern":
                        put(key(number, width, PER), element)
                    elif element.tag == "gender":
                        put(key(number, width, GENDER), element)
                    elif element.tag == "unitPattern":
                        if element.get("count") not in PLURALS:
                            sys.exit("%s: a pattern of %s for the plural form %s" % (locale, unit.get("type"), element.get("count")))
                        put(key(number, width, PLURALS[element.get("count")], number_of(tables.UNIT_CASES_INDEX, element.get("case"), "case")), element)
                    else:
                        sys.exit("%s: %s in a unit" % (locale, element.tag))

    # CLDR's mark "inherited" (and a value that is the same as the inherited one).
    #
    # The files of CLDR that this build reads are the ones that the translators work on. ICU4C's data is made from
    # the "production" form of them, where a mark is gone or has become the value that it stands for. Which of the
    # 2, and which value, is not written down in a place that this build can use; the rules here are found by
    # comparison with the unit data of ICU4C (Verification/units_icu_data.py), value by value:
    #
    # 1. The value that a mark stands for: the value of its path in the parents (a mark there is no value); then what
    #    root says: the long and the narrow patterns are the short patterns, and a few units are the same as another
    #    unit - both from the locale itself again, where a mark stands for its value; then the value with no gender;
    #    then with no case; then for the plural form "other".
    #    A pattern for a square or a cube: at the end, the pattern that CLDR has with no plural form.
    # 2. A mark becomes its value when the locale has a pattern of its own (a value that is not the inherited one,
    #    or that no parent has)
    #    for the same unit, width, case and gender. A mark with a case or a gender also when the locale has a pattern
    #    of its own for the same unit and width, no parent has the pattern in its finished data, and the locale or
    #    a parent (not only its language) has grammatical features in CLDR.
    #    Only for the plural forms, the cases and the genders that the locale has. Every other mark is gone.

    def direct(self, locales, locale, final, memo, unit, width, form, case, gender, above=False):
        """The value of one path of CLDR. `above`: not the value of the locale itself."""
        a_key = key(unit, width, form, case, gender)
        if not above:
            text = self.own.get(locale, {}).get(a_key)
            if text == cldr.INHERIT:
                if a_key not in memo:
                    memo[a_key] = None      # a mark that leads back to itself has no value
                    memo[a_key] = self.bailey(locales, locale, final, memo, unit, width, form, case, gender, above=True)
                text = memo[a_key]
            if text is not None:
                return text
        for step in list(locales.chain(locale))[1:]:
            text = self.own.get(step, {}).get(a_key)
            if text is not None and text != cldr.INHERIT:       # a mark in a parent is no value
                return text
        if width != 1:
            return self.direct(locales, locale, final, memo, unit, 1, form, case, gender)
        same = self.own.get("und", {}).get(key(unit, 1, SAME_AS))
        if same:
            return self.direct(locales, locale, final, memo, self.unit(same), 1, form, case, gender)
        return None

    def bailey(self, locales, locale, final, memo, unit, width, form, case, gender, above=False):
        """Rule 1."""
        value = self.direct(locales, locale, final, memo, unit, width, form, case, gender, above)
        if value is not None:
            return value
        if gender:
            return self.bailey(locales, locale, final, memo, unit, width, form, case, 0)
        if case:
            return self.bailey(locales, locale, final, memo, unit, width, form, 0, gender)
        if form < 5:
            return self.bailey(locales, locale, final, memo, unit, width, 5, case, gender)
        if form == 5 and unit < 64:
            return self.bailey(locales, locale, final, memo, unit, width, NO_COUNT, case, gender)
        return None

    def finish(self, locales):
        final = {}
        names = {number: name for name, number in PLURALS.items()}
        for locale in sorted(locales.parents, key=lambda value: len(list(locales.chain(value)))):
            own, memo, out = self.own.get(locale, {}), {}, {}
            categories = self.plural_categories.get(locale.split("-")[0], {"other"})
            # The cases and genders of the locale: of the locale or a parent, else of its language. (Serbian in Latin
            # script has root as its parent; it has the cases of Serbian only by its language.)
            by_parents = next((step for step in locales.chain(locale) if step in self.unit_cases), None)
            features = by_parents or locale.split("-")[0]
            cases, genders = self.unit_cases.get(features, set()), self.unit_genders.get(features, set())

            def valid(a_key):
                case, gender = a_key >> 9 & 31, a_key >> 6 & 7
                return ((a_key & 63 == NO_COUNT or names[a_key & 63] in categories) and (case == 0 or tables.UNIT_CASES[case - 1] in cases)
                        and (gender == 0 or tables.UNIT_GENDERS[gender - 1] in genders))

            inherited = {}
            plural_forms = (0, 1, 2, 3, 4, 5, NO_COUNT)
            for a_key, text in own.items():
                if a_key & 63 in plural_forms:
                    inherited[a_key] = self.bailey(locales, locale, final, memo, a_key >> 16, a_key >> 14 & 3, a_key & 63, a_key >> 9 & 31,
                                                   a_key >> 6 & 7, above=True)
            def in_parents(a_key):
                return any(a_key in final.get(step, {}) for step in list(locales.chain(locale))[1:])

            its_own = {a_key for a_key, text in own.items() if a_key & 63 in plural_forms and text != cldr.INHERIT and valid(a_key)
                       and (locale == "und" or text != inherited[a_key] or not in_parents(a_key))}
            by_case, by_width = {a_key >> 6 for a_key in its_own}, {a_key >> 14 for a_key in its_own}
            for a_key, text in own.items():
                if a_key & 63 == NO_COUNT:
                    continue
                if text != cldr.INHERIT:
                    out[a_key] = text
                elif a_key & 63 < 6 and valid(a_key) and inherited[a_key] is not None:
                    above = any(a_key in final.get(step, {}) for step in list(locales.chain(locale))[1:])
                    sideways = by_parents is not None
                    if a_key >> 6 in by_case or (a_key >> 14 in by_width and not above and sideways):
                        out[a_key] = inherited[a_key]
                    else:
                        self.skipped["inherit"] += 1
                else:
                    self.skipped["inherit"] += 1
            # A power with a gender: ICU4C looks for the gender in the table of the plural form (and case) of the first
            # locale that has one, and else takes that table's form with no gender; it does not go on to the parents.
            # So a locale with its own pattern with no gender has it for every gender that a parent has another
            # pattern for ("pt-PT": "{0} cúbico" for "chávena métrica", feminine, not pt's "{0} cúbica"; found 2026-11-25
            # by the unit monkey in every identifier).
            for a_key in [a_key for a_key in out if a_key >> 6 & 7 == 0 and a_key & 63 < 6]:
                for gender in genders:
                    gendered = a_key | (tables.UNIT_GENDERS.index(gender) + 1) << 6
                    if gendered in out:
                        continue
                    above = next((final[step][gendered] for step in list(locales.chain(locale))[1:] if gendered in final.get(step, {})), None)
                    if above is not None and above != out[a_key]:
                        out[gendered] = out[a_key]
                        self.skipped.setdefault("gender of the plain form", 0)
                        self.skipped["gender of the plain form"] += 1
            final[locale] = out
        self.own = final
        root = self.own.setdefault("und", {})
        for number, name in self.units.items():
            root[key(number, 1, IDENTIFIER)] = name
        root.update(self.root)
        # The region of each locale with none in its identifier (also of root: the one that the likely subtags give).
        regions = cldr.regions_of(self.cldr_folder, locales.parents, root_region=None)
        for locale in locales.parents:
            if tables.region_of_identifier(locale) is None:
                self.own.setdefault(locale, {})[key(REGION, 0, 0)] = regions[locale]
        for locale, rules in self.derivations.items():
            if locale in locales.parents:
                self.own.setdefault(locale, {}).update(rules)
        # ICU4C takes the rules of the language of a locale. The table gives the rules of the locale and its parents:
        # that must be the same.
        for locale in locales.parents:
            by_language = self.derivations.get(locale.split("-")[0], self.derivations["und"])
            by_parents = next(self.derivations[step] for step in locales.chain(locale) if step in self.derivations)
            if by_language != by_parents:
                sys.exit("%s: the rules for compound units of its language are not those of its parents" % locale)
        table = tables.Table(self.kind)
        table.entries = cldr.without_inherited(self.own, locales.parents)
        print("units: %d units, %d values read, skipped: %s" % (len(self.units), sum(len(v) for v in self.own.values()), self.skipped))
        return table
