// The patterns of a compound unit that CLDR does not have as one unit: "5 square kilometers per hour".
// Made from the patterns of its simple units, of the prefixes and powers, and of "per" and "times", as CLDR
// defines it and as ICU4C does it (LongNameHandler::forArbitraryUnit and processPatternTimes in
// i18n/number_longnames.cpp). The comments with numbers are the steps of the algorithm in CLDR's specification.

import ICU4S
import Numbers
import NumberSkeletons

/// The texts of a unit: the patterns for the 6 plural forms, and the "per" pattern.
struct UnitTexts {
    var plural = [String?](repeating: nil, count: 6)
    var per: String?

    /// The pattern of a plural form, or else the one of "other" (getWithPlural of ICU4C).
    func pattern(_ form: Int) -> String? { plural[form] ?? plural[5] }
}

extension UnitData {
    static let perPattern = 1, timesPattern = 2, derivations = 5
    static let cases = ["ablative", "accusative", "dative", "elative", "ergative", "genitive", "illative", "instrumental", "locative", "oblique",
                        "partitive", "prepositional", "sociative", "terminative", "translative", "vocative"]
    static let genders = ["animate", "common", "feminine", "inanimate", "masculine", "neuter", "personal"]

    /// The number of a case in a key: 0 for none and for the nominative.
    static func caseNumber(_ name: String) -> Int { (cases.firstIndex(of: name) ?? -1) + 1 }
    static func genderNumber(_ name: String) -> Int { (genders.firstIndex(of: name) ?? -1) + 1 }

    /// The texts of a unit of CLDR in a case (getMeasureData of ICU4C): for each text, the one of the case
    /// (the long width only), or else the one with no case.
    func texts(of unit: Int, width: Int, case aCase: Int) -> UnitTexts {
        var result = UnitTexts()
        for index in 0..<6 {
            if width == 0, aCase != 0, let found = text(UnitData.key(unit, 0, index, case: aCase)) {
                result.plural[index] = found
            } else {
                result.plural[index] = form(unit, width: width, index)
            }
        }
        result.per = form(unit, width: width, UnitData.per)
        return result
    }

    /// A pattern that joins units: "per", "times", a prefix (getCompoundValue of ICU4C): in the width, or else short.
    func compound(_ number: Int, width: Int) -> String? {
        text(UnitData.key(number, width, 0)) ?? (width != 1 ? text(UnitData.key(number, 1, 0)) : nil)
    }

    /// A rule for the parts of a compound unit: 2 values. "compound" stands for the value of the whole unit.
    func derivation(_ rule: Int, compound: String) -> (String, String) {
        let parts = (text(UnitData.key(UnitData.derivations, 0, rule)) ?? ",").split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        func value(_ index: Int) -> String { index < parts.count ? (parts[index] == "compound" ? compound : parts[index]) : "" }
        return (value(0), value(1))
    }

    /// The patterns of a square or a cube for the 6 plural forms (getInflectedMeasureData of ICU4C). For each plural
    /// form: the first locale on the way up that has a pattern for the gender (or neuter, or no gender) and the case
    /// (or no case); the long and the narrow width go on in the short width.
    func powerPatterns(_ power: Int, width: Int, gender: Int, case aCase: Int) -> [String?] {
        let unit = power == 2 ? 3 : 4
        var genders = [gender]
        if gender != 0 && gender != UnitData.genderNumber("neuter") { genders.append(UnitData.genderNumber("neuter")) }
        if gender != 0 { genders.append(0) }
        let cases = aCase != 0 ? [aCase, 0] : [0]
        var result = [String?](repeating: nil, count: 6)
        for form in 0..<6 {
            search: for aWidth in width == 1 ? [1] : [width, 1] {
                var step = start
                while let locale = step {
                    for aGender in genders {
                        for candidate in cases {
                            if let reference = table.reference(locale: locale, key: UnitData.key(unit, aWidth, form, case: candidate, gender: aGender)) {
                                result[form] = table.string(reference)
                                break search
                            }
                        }
                    }
                    step = table.parent(locale)
                }
            }
        }
        return result
    }

    /// The patterns of a unit that is not a unit of CLDR (forArbitraryUnit of ICU4C). nil when a part of it has no data.
    func patterns(ofCompound unit: MeasureUnitImpl, width: Int, locale: String) -> [String?]? {
        // 4. The units before "per" and after it.
        let (numerator, denominator) = unit.numeratorAndDenominator
        let perCases = derivation(0, compound: "")
        // 6., 7. The texts of both.
        guard let upper = product(numerator, width: width, case: perCases.0, locale: locale),
              let lower = product(denominator, width: width, case: perCases.1, locale: locale) else { return nil }
        var perUnitPattern: String
        if let own = lower.per {
            perUnitPattern = own
        } else {
            // 8. The pattern "{0} per {1}", with the unit after "per" in the form for one, without its number.
            guard let perPattern = compound(UnitData.perPattern, width: width), let one = lower.pattern(1) else { return nil }
            let name = UnitData.trimmed(icuSimpleFormat(one, [""]))
            // 9. With no unit after "per", the result is the unit before it.
            perUnitPattern = icuSimpleFormat(perPattern, ["{0}", name])
        }
        if perUnitPattern.isEmpty { return upper.plural[5] == nil ? nil : (0..<6).map { upper.pattern($0) } }
        return (0..<6).map { form in
            guard let lead = upper.pattern(form) else { return nil }
            return lead.isEmpty ? perUnitPattern : icuSimpleFormat(perUnitPattern, [lead])
        }
    }

    /// A space at the start or the end of a text is not a part of it (trimSpaceChars of ICU4C).
    static func trimmed(_ text: String) -> String {
        var scalars = Substring(text).unicodeScalars
        func isSpace(_ scalar: Unicode.Scalar) -> Bool {
            switch scalar.properties.generalCategory {
            case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
            default: return false
            }
        }
        while let first = scalars.first, isSpace(first) { scalars.removeFirst() }
        while let last = scalars.last, isSpace(last) { scalars.removeLast() }
        return String(String.UnicodeScalarView(scalars))
    }

    /// Small letters, as the locale writes them (the Turkish and the Azerbaijani I).
    static func lowercased(_ text: String, locale: String) -> String {
        let language = locale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? ""
        guard language == "tr" || language == "az" else { return text.lowercased() }
        var out = ""
        for character in text {
            if character == "I" { out += "\u{131}" } else if character == "\u{130}" { out += "i" } else { out += character.lowercased() }
        }
        return out
    }

    /// The texts of a product of single units: "kilowatt-hour", "square-meter" (processPatternTimes of ICU4C).
    /// With no unit: empty texts. nil when a part has no data.
    func product(_ unit: MeasureUnitImpl, width: Int, case aCase: String, locale: String) -> UnitTexts? {
        var result = UnitTexts()
        guard let identifier = unit.serialized() else { return nil }
        if identifier.isEmpty {
            // No unit: empty texts, also for "per".
            result.plural[5] = ""
            result.per = ""
            return result
        }
        // A unit of CLDR has its own texts.
        if let known = self.unit(identifier.hasSuffix("-person") ? String(identifier.dropLast(7)) : identifier) {
            return texts(of: known, width: width, case: UnitData.caseNumber(aCase))
        }
        // 2. The pattern "{0}⋅{1}".
        guard let timesPattern = compound(UnitData.timesPattern, width: width) else { return nil }
        // Where the number is in the patterns: before the unit or after it; and the space between them.
        enum Place { case empty, none, beginning, middle, end }
        var places = [Place](repeating: .empty, count: 6)
        var joiner: Unicode.Scalar?
        result.plural[5] = ""
        var pluralCategory = "", caseVariant = aCase
        let singles = unit.singles
        for (place, given) in singles.enumerated() {
            let single = given
            // 4.1. The plural form and the case of this unit, and of the units after it.
            let singlePlural: String, singleCase: String
            var singleCaseVariant: String
            if place < singles.count - 1 {
                (singlePlural, pluralCategory) = derivation(1, compound: pluralCategory)
                (singleCase, caseVariant) = derivation(2, compound: caseVariant)
            } else {
                singlePlural = derivation(1, compound: pluralCategory).1
                singleCase = derivation(2, compound: caseVariant).1
            }
            singleCaseVariant = singleCase
            // 4.2. The gender of the unit.
            guard let simple = self.unit(single.name) else { return nil }
            let gender = UnitData.genderNumber(form(simple, width: 0, UnitData.gender) ?? "")
            // 4.3. The pattern of a square or a cube.
            let dimensionality = single.dimensionality
            var powers: [String?] = []
            if dimensionality != 1 {
                guard dimensionality == 2 || dimensionality == 3 else { return nil }
                powers = powerPatterns(dimensionality, width: width, gender: gender, case: UnitData.caseNumber(singleCaseVariant))
                if powers[5] == nil { return nil }
                singleCaseVariant = derivation(3, compound: singleCaseVariant).0
            }
            // 4.4. The pattern of a prefix.
            var prefixPattern: String?
            if let prefix = single.prefix {
                guard let index = UnitData.prefixNames.firstIndex(of: prefix.patternName), let found = compound(8 + index, width: width) else { return nil }
                prefixPattern = found
            }
            // 4.5. The patterns of the simple unit.
            let own = texts(of: simple, width: width, case: UnitData.caseNumber(singleCaseVariant))
            if own.plural[5] == nil { return nil }
            for index in 0..<6 {
                var plural = index
                if result.plural[index] == nil {
                    if own.plural[index] == nil { continue }      // the form "other" stands for this form
                    result.plural[index] = result.plural[5]
                }
                if !singlePlural.isEmpty, let named = ["zero", "one", "two", "few", "many", "other"].firstIndex(of: singlePlural) { plural = named }
                // 4.6. The unit without the number.
                guard let pattern = own.pattern(plural) else { return nil }
                var core: String
                var found: Place, space: Unicode.Scalar?
                let scalars = Array(pattern.unicodeScalars)
                func isSpace(_ scalar: Unicode.Scalar) -> Bool {
                    switch scalar.properties.generalCategory {
                    case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
                    default: return false
                    }
                }
                if pattern.hasPrefix("{0}") {
                    found = .beginning
                    if scalars.count > 3, isSpace(scalars[3]) {
                        space = scalars[3]
                        core = String(String.UnicodeScalarView(scalars[4...]))
                    } else {
                        core = String(String.UnicodeScalarView(scalars[3...]))
                    }
                } else if pattern.hasSuffix("{0}") {
                    found = .end
                    if scalars.count > 3, isSpace(scalars[scalars.count - 4]) {
                        space = scalars[scalars.count - 4]
                        core = String(String.UnicodeScalarView(scalars[..<(scalars.count - 4)]))
                    } else {
                        core = String(String.UnicodeScalarView(scalars[..<(scalars.count - 3)]))
                    }
                } else if !pattern.contains("{0}") {
                    found = .none
                    core = pattern
                } else {
                    found = .middle
                    core = pattern
                }
                // 4.7. A number in the middle of the unit: no compound unit.
                if found == .middle { return nil }
                // 4.8.
                if places[index] == .empty {
                    places[index] = found
                    joiner = space
                }
                // 4.9., 4.10. The prefix and the power, before the unit in small letters (the long width).
                if let prefixPattern {
                    if width == 0 { core = UnitData.lowercased(core, locale: locale) }
                    core = icuSimpleFormat(prefixPattern, [core])
                }
                if dimensionality != 1 {
                    guard let power = powers[plural] ?? powers[5] else { return nil }
                    if width == 0 { core = UnitData.lowercased(core, locale: locale) }
                    core = icuSimpleFormat(power, [core])
                }
                // 4.11., 4.12.
                if (result.plural[index] ?? "").isEmpty {
                    result.plural[index] = core
                } else {
                    result.plural[index] = icuSimpleFormat(timesPattern, [result.plural[index]!, core])
                }
            }
        }
        // 5. The number of "per 100 kilometers".
        if unit.constantDenominator != 0, let first = (0..<6).first(where: { result.plural[$0] != nil }) {
            let constant = String(unit.constantDenominator)
            result.plural[first] = result.plural[first]!.isEmpty ? constant : icuSimpleFormat(timesPattern, [constant, result.plural[first]!])
        }
        for index in 0..<6 where result.plural[index] != nil {
            let space = joiner.map { String($0) } ?? ""
            if places[index] == .beginning {
                result.plural[index] = "{0}" + space + result.plural[index]!
            } else if places[index] == .end {
                result.plural[index] = result.plural[index]! + space + "{0}"
            }
        }
        return result
    }

    static let prefixNames = ["10p-30", "10p-27", "10p-24", "10p-21", "10p-18", "10p-15", "10p-12", "10p-9", "10p-6", "10p-3", "10p-2", "10p-1",
                              "10p1", "10p2", "10p3", "10p6", "10p9", "10p12", "10p15", "10p18", "10p21", "10p24", "10p27", "10p30",
                              "1024p1", "1024p2", "1024p3", "1024p4", "1024p5", "1024p6", "1024p7", "1024p8"]
}
