// Numbers with a unit of measure: "5 meters", "5 m", "5m".
// The patterns of a unit are data of the kind units (DataBuild/kind_units.py); the number is written by ICU4SNumbers.
// The rules are those of ICU4C (i18n/number_longnames.cpp).

import CICU4SData
import ICU4S
import ICU4SNumbers

/// The unit data of a locale.
struct UnitData {
    let table: TableReader
    let start: Int?

    static let name = 6, per = 7, gender = 8, identifier = 9, sameAs = 10, simple = 11, oldName = 12

    init(table: TableReader, locale: String) {
        self.table = table
        start = LocaleStart(table: table, kind: "units", identifier: locale).start
    }

    /// The number of a unit in a key, from its letters ("meter"): as unit_number() of the data build.
    static func number(_ name: String) -> Int {
        var value: UInt32 = 0x811C9DC5
        for byte in name.utf8 { value = (value ^ UInt32(byte)) &* 0x01000193 }
        return 64 + Int((value ^ (value >> 16)) & 0xFFFF) % 65472
    }

    static func key(_ unit: Int, _ width: Int, _ form: Int, case aCase: Int = 0, gender: Int = 0) -> Int {
        unit << 16 | width << 14 | aCase << 9 | gender << 6 | form
    }

    func text(_ key: Int) -> String? {
        table.find(from: start, key: key).map { table.string($0.reference) }
    }

    /// The number of a unit that the data has: "meter", or with its category: "length-meter". nil for another text.
    func unit(_ identifier: String) -> Int? {
        var name = Substring(identifier)
        while true {
            let number = UnitData.number(String(name))
            // The data has the full name of each unit: is it this one?
            if let full = text(UnitData.key(number, 1, UnitData.identifier)) {
                // The text without a category is the unit; the text with a category is the full name.
                let found = name.count == identifier.count ? full.split(separator: "-", maxSplits: 1).last.map { $0 == name } == true : full == identifier
                if found { return number }
            }
            // With a category: once more without it.
            guard name.count == identifier.count, let dash = name.firstIndex(of: "-") else { return nil }
            name = name[name.index(after: dash)...]
        }
    }

    /// A unit without its category: "meter" for "length-meter". A text that is no unit of the data stays as it is.
    func name(_ identifier: String) -> String {
        guard let number = unit(identifier), let full = text(UnitData.key(number, 1, UnitData.identifier)) else { return identifier }
        return full.split(separator: "-", maxSplits: 1).last.map(String.init) ?? identifier
    }

    /// One text of a unit: a pattern for a plural form, its name, its "per" pattern. As ICU4C reads it: in the width,
    /// then in the short width, then of the unit that root says it is the same as.
    func form(_ unit: Int, width: Int, _ form: Int) -> String? {
        if let found = text(UnitData.key(unit, width, form)) { return found }
        if width != 1, let found = text(UnitData.key(unit, 1, form)) { return found }
        if let same = text(UnitData.key(unit, 1, UnitData.sameAs)), let other = self.unit(same) {
            return text(UnitData.key(other, 1, form))
        }
        return nil
    }

    /// The patterns of a unit for the 6 plural forms: of a unit of CLDR, or made for a compound unit.
    /// nil for a unit that the data does not have.
    func patterns(of identifier: String, width: Int, locale: String) -> [String?]? {
        // ICU4C writes a unit for the age of a person ("year-person") with the patterns of the plain unit.
        func known(_ name: String) -> Int? { unit(name.hasSuffix("-person") ? String(name.dropLast(7)) : name) }
        var number = known(identifier)
        var parsed: MeasureUnit?
        if number == nil {
            // The identifier in its one form ("metric-ton" is "tonne"): a unit of CLDR, or else a compound unit.
            parsed = MeasureUnit(identifier, data: self)
            guard let unit = parsed, !unit.isMixed, let normal = unit.serialized() else { return nil }
            number = known(normal)
        }
        if let number {
            let patterns = (0..<6).map { form(number, width: width, $0) }
            return patterns[5] == nil ? nil : patterns
        }
        return parsed.flatMap { patterns(ofCompound: $0, width: width, locale: locale) }
    }
}

extension ICUNumberOptions.CurrencyWidth {
    /// The width of the unit patterns: 0 long, 1 short, 2 narrow. As ICU4C: every width but short and narrow is long.
    var unitWidth: Int { self == .narrow ? 2 : self == .short ? 1 : 0 }
}

/// A formatter of numbers with a unit: the number formatter, with the patterns of the unit.
func unitFormatter(_ unit: String?, _ given: ICUNumberOptions, _ locale: String, numbers: UnsafePointer<UInt8>, units: UnsafePointer<UInt8>,
                   plurals: UnsafePointer<UInt8>, compact: UnsafePointer<UInt8>?, locales: UnsafePointer<UInt8>) -> ICUNumberFormatter {
    var options = given
    if let unit { options.unit = .measure(unit) }
    // The units "percent" and "permille" are the percentage and the per mille of the number formatter (as in ICU4C):
    // with the sign of the locale in the short and the narrow width, with the patterns of the unit else.
    if options.perUnit == nil, case .measure(let name) = options.unit, ["percent", "permille", "concentr-percent", "concentr-permille"].contains(name) {
        options.unit = name.hasSuffix("percent") ? .percent : .permille
    }
    var formatter = ICUNumberFormatter(numbers: NumbersTable(table: TableReader(table: numbers, locales: locales, kind: 3, name: "numbers")),
                                       locale: locale, options: options,
                                       compact: compact.map { TableReader(table: $0, locales: locales, kind: 8, name: "numbers/compact") },
                                       plurals: TableReader(table: plurals, locales: locales, kind: 7, name: "plurals"))
    guard options.isUnitOfMeasure else { return formatter }
    var name: String
    switch options.unit {
    case .measure(let given): name = given
    case .percent: name = "percent"
    case .permille: name = "permille"
    case .none, .currency: return formatter
    }
    let data = UnitData(table: TableReader(table: units, locales: locales, kind: 10, name: "units"), locale: locale)
    // A unit divided by a unit: "meter" and "second" are "meter-per-second" (without the categories).
    if let per = options.perUnit {
        let upper = data.name(name), lower = data.name(per)
        name = upper + "-per-" + lower
        if let a = MeasureUnit(upper, data: data), let b = MeasureUnit(lower, data: data), let both = a.divided(by: b)?.serialized() { name = both }
    }
    formatter.missing.removeAll { $0 == "units" }
    if let patterns = data.patterns(of: name, width: options.currencyWidth.unitWidth, locale: locale) {
        formatter.unitPatterns = patterns
    } else {
        formatter.missing.append("the unit \(name)")
    }
    return formatter
}

extension ICUUnitFormat {
    // A unit is a value that the code names (`.meter`): the tool sees it and ships the patterns of this unit.
    // The functions with `unitIdentifier:` take the unit at run time ("meter", "kilometer-per-hour", or with its
    // category: "length-meter"); then the configuration of the app lists the units to ship.
    // The width of the unit is the setting `currencyWidth`: `.short` "5 m" (the default), `.narrow` "5m", `.fullName` "5 meters".

    /// A formatter of numbers with a unit that the code names, in a locale that the code names.
    public func formatter(unit: ICUUnitIdentifier, _ options: ICUNumberOptions = ICUNumberOptions(), in locale: ICULocale) -> ICUNumberFormatter {
        resolve(String(cString: unit.identifier), options, String(cString: locale.identifier))
    }

    /// A formatter of numbers with a unit that the code names, in a locale that is known only at run time.
    public func formatter(unit: ICUUnitIdentifier, _ options: ICUNumberOptions = ICUNumberOptions(), inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        resolve(String(cString: unit.identifier), options, identifier)
    }

    /// A formatter of numbers with a unit that is known only at run time. `unitIdentifier`: nil when the settings already have a unit.
    public func formatter(unitIdentifier: String?, _ options: ICUNumberOptions = ICUNumberOptions(), in locale: ICULocale) -> ICUNumberFormatter {
        resolve(unitIdentifier, options, String(cString: locale.identifier))
    }

    /// A formatter of numbers with a unit and a locale that are known only at run time.
    public func formatter(unitIdentifier: String?, _ options: ICUNumberOptions = ICUNumberOptions(), inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        resolve(unitIdentifier, options, identifier)
    }

    /// The name of a unit: "meters", "m". nil for a unit that the data does not have.
    public func displayName(ofUnitIdentifier unit: String, width: ICUNumberOptions.CurrencyWidth = .short, inLocaleIdentifier identifier: String) -> String? {
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: identifier)
        func known(_ name: String) -> Int? { data.unit(name.hasSuffix("-person") ? String(name.dropLast(7)) : name) }
        // A unit of CLDR, also by an old name ("metric-ton"). A compound unit has no name.
        let number = known(unit) ?? MeasureUnit(unit, data: data)?.serialized().flatMap(known)
        return number.flatMap { data.form($0, width: width.unitWidth, UnitData.name) }
    }

    func resolve(_ unit: String?, _ options: ICUNumberOptions, _ locale: String) -> ICUNumberFormatter {
        unitFormatter(unit, options, locale, numbers: self.numbers, units: self.units, plurals: self.plurals, compact: nil, locales: self.locales)
    }
}

extension ICUCompactUnitFormat {
    /// A formatter of numbers in compact notation with a unit that the code names ("5K meters").
    public func formatter(unit: ICUUnitIdentifier, _ options: ICUNumberOptions = ICUNumberOptions(), in locale: ICULocale) -> ICUNumberFormatter {
        resolve(String(cString: unit.identifier), options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation with a unit that is known only at run time. `unitIdentifier`: nil
    /// when the settings already have a unit.
    public func formatter(unitIdentifier: String?, _ options: ICUNumberOptions = ICUNumberOptions(), inLocaleIdentifier identifier: String) -> ICUNumberFormatter {
        resolve(unitIdentifier, options, identifier)
    }

    func resolve(_ unit: String?, _ given: ICUNumberOptions, _ locale: String) -> ICUNumberFormatter {
        var options = given
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return unitFormatter(unit, options, locale, numbers: self.numbers, units: self.units, plurals: self.plurals, compact: self.compact, locales: self.locales)
    }
}
