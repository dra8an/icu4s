// Numbers with a unit that is converted before it is written:
// - a mixed unit: 5.25 feet as "5 ft, 3 in" (MixedUnitLongNameHandler of ICU4C, i18n/number_longnames.cpp);
// - a usage: a length for a road in the unit that the region of the locale prefers, 300 meters as "984 ft" in the
//   United States (units_router.cpp, number_usageprefs.cpp, units_data.cpp).

import CData
import Core
import Numbers
import NumberSkeletons
import NumberingSystems

extension ConversionData {
    struct Preference {
        var unit: String
        /// The least number that the unit is for.
        var limit: Double
        /// A number skeleton with the precision for the unit; empty for none.
        var skeleton: String
    }

    /// The units of a quantity for a usage in a region, the first for the largest numbers (getPreferencesFor of
    /// ICU4C). A usage that the data does not have: the usage without its last part ("land-agriculture-grain",
    /// "land-agriculture", "land"), then "default". A region that the data does not have: the world.
    func preferences(category: String, usage given: String, region: String) -> [Preference]? {
        guard text(0x2000_0000 | ConversionData.number(category)) == category else { return nil }
        var usage = given
        while text(0x1000_0000 | ConversionData.number(category + " " + usage)) != category + " " + usage {
            if let dash = usage.lastIndex(of: "-"), dash != usage.startIndex {
                usage = String(usage[..<dash])
            } else if usage != "default" {
                usage = "default"
            } else {
                return nil
            }
        }
        func list(_ region: String) -> [Preference]? {
            let name = "\(category) \(usage) \(region)"
            guard let found = text(0x4000_0000 | ConversionData.number(name)), found.hasPrefix(name + "\t") else { return nil }
            return found.dropFirst(name.count + 1).split(separator: ";").map { item in
                let fields = item.split(separator: ",", omittingEmptySubsequences: false)
                return Preference(unit: String(fields[0]), limit: fields.count > 1 && !fields[1].isEmpty ? Double(fields[1]) ?? 1 : 1,
                                  skeleton: fields.count > 2 ? String(fields[2]) : "")
            }
        }
        return list(region) ?? (region != "001" ? list("001") : nil)
    }
}

extension UnitData {
    static let lists = 6, region = 7

    /// The region of a locale: of its identifier, or else the one that CLDR's likely subtags give for it. Only the
    /// subtags before the keywords ("-u-", "@") count.
    func region(ofLocaleIdentifier identifier: String) -> String {
        // The keyword rg first, as ICU4C's GetRegionFromKey: a subdivision of 3 to 6 characters that starts with the 2
        // letters of a region ("gbzzzz", "gboxf"). ICU4C also checks the region against its list of valid regions.
        if let rg = LocaleKeywords(identifier)["rg"], (3...6).contains(rg.utf8.count),
           rg.utf8.prefix(2).allSatisfy({ ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 }) {
            return String(rg.prefix(2)).uppercased()
        }
        let subtags: [Substring] = String(identifier.prefix { $0 != "@" }).split { $0 == "-" || $0 == "_" }
        for part in subtags.dropFirst().prefix(while: { $0.count > 1 }) {
            if (part.utf8.count == 2 && part.utf8.allSatisfy { ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 })
                || (part.utf8.count == 3 && part.utf8.allSatisfy { $0 >= 48 && $0 <= 57 }) {
                return part.uppercased()
            }
        }
        return text(UnitData.key(UnitData.region, 0, 0)) ?? "001"
    }

    /// A list pattern for the parts of a mixed unit: 0 for 2 parts, 1 the start, 2 the middle, 3 the end.
    /// In the width, or else short, or else the standard list pattern (as root of CLDR says).
    func listPattern(width: Int, part: Int) -> String? {
        text(UnitData.key(UnitData.lists, width, part)) ?? (width != 1 ? text(UnitData.key(UnitData.lists, 1, part)) : nil)
            ?? text(UnitData.key(UnitData.lists, 3, part))
    }
}

/// The patterns of a mixed unit, and what joins them.
struct MixedUnitPatterns: Sendable {
    /// For each part: the patterns for the 6 plural forms.
    var parts: [[String?]]
    /// The list patterns: for 2 parts, the start, the middle, the end.
    var list: [String]
    /// The formatter of the whole numbers of the larger units (with the digits of the locale).
    var integers: NumberOptionsFormatter

    static let categories = PluralCategory.allCases

    func pattern(_ part: Int, _ category: PluralCategory) -> String {
        parts[part][MixedUnitPatterns.categories.firstIndex(of: category) ?? 5] ?? parts[part][5] ?? "{0}"
    }

    /// ListFormatter::format of ICU4C.
    func joined(_ items: [String]) -> String { MixedUnitPatterns.joined(items, list: list) }

    /// ListFormatter::format of ICU4C, with the 4 list patterns: for 2 items, the start, the middle, the end.
    static func joined(_ items: [String], list: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return icuSimpleFormat(list[0], [items[0], items[1]])
        default:
            var result = icuSimpleFormat(list[1], [items[0], items[1]])
            for item in items[2..<(items.count - 1)] { result = icuSimpleFormat(list[2], [result, item]) }
            return icuSimpleFormat(list[3], [result, items[items.count - 1]])
        }
    }

    /// The number to write, and the pattern around it: "5 ft, {0} in" (getMixedUnitModifier of ICU4C).
    /// Of a negative measure, only the first number has the sign.
    func pattern(values: [Double], indexOfQuantity: Int, formatter: NumberOptionsFormatter, precision: NumberPrecision?) -> (value: Double, pattern: String) {
        var quantity = values[indexOfQuantity]
        var items: [String] = []
        for index in values.indices {
            if index == indexOfQuantity {
                if index > 0 && quantity.sign == .minus { quantity = -quantity }
                let category = formatter.pluralCategory(ofRounded: quantity, precision: precision)
                items.append(icuSimpleFormat(pattern(index, category), ["{0}"]))
            } else {
                let value = index > 0 ? abs(values[index]) : values[index]
                if let number = Int(exactly: value) {
                    items.append(icuSimpleFormat(pattern(index, formatter.pluralCategory(of: number)), [integers.format(number)]))
                } else {
                    // A whole number beyond Int (an earth mass in stones): from the Double, never a trap.
                    let category = formatter.pluralCategory(ofRounded: value, precision: .integer)
                    items.append(icuSimpleFormat(pattern(index, category), [integers.format(value)]))
                }
            }
        }
        return (quantity, joined(items))
    }
}

/// The units that a number can be written in, for a usage in a region (UnitsRouter of ICU4C).
struct UnitsRouter: Sendable {
    struct Route: Sendable {
        var unit: MeasureUnitImpl
        var converter: ComplexUnitsConverter
        var limit: Double
        /// A number skeleton with the precision for the unit; empty for none.
        var skeleton: String
        // For a formatter: the precision, and the patterns of the unit.
        var precision: NumberPrecision?
        var patterns: [String?]?
        var mixed: MixedUnitPatterns?
    }
    var routes: [Route] = []

    init() {}

    /// The units for a unit, a usage and a region. nil when the data has no preferences for the quantity of the unit,
    /// or a unit of the preferences cannot be converted to. The keywords of the locale (getPreferencesFor of ICU4C):
    /// mu, a unit for a temperature ("celsius", "fahrenhe", "kelvin"); ms, a measurement system ("metric",
    /// "ussystem", "uksystem"): when a unit of the region's preferences is not of that system, the preferences of
    /// 001, US or GB.
    init?(input: MeasureUnitImpl, usage: String, region: String, keywords: LocaleKeywords = LocaleKeywords(""), _ data: ConversionData) {
        guard let base = data.baseUnit(input), let category = data.quantity(of: base),
              var preferences = data.preferences(category: category, usage: usage, region: region) else { return nil }
        let wanted = keywords["mu"] == "fahrenhe" ? "fahrenheit" : keywords["mu"]
        if category == "temperature", let wanted, ["celsius", "fahrenheit", "kelvin"].contains(wanted) {
            preferences = [ConversionData.Preference(unit: wanted, limit: 1, skeleton: "")]
        } else if let system = keywords["ms"], ["metric", "ussystem", "uksystem"].contains(system) {
            // A unit matches when each of its simple units is of the system, or "metric_adjacent".
            let matches = preferences.allSatisfy { preference in
                guard let unit = data.unit(preference.unit) else { return false }
                return unit.singles.allSatisfy { single in
                    let systems = data.info(single.name)?.systems.split(separator: " ") ?? []
                    return systems.contains("metric_adjacent") || systems.contains(Substring(system))
                }
            }
            if !matches, let other = data.preferences(category: category, usage: usage, region: ["ussystem": "US", "uksystem": "GB"][system] ?? "001") {
                preferences = other
            }
        }
        for preference in preferences {
            guard let target = data.unit(preference.unit), let converter = ComplexUnitsConverter(input: input, output: target, data) else { return nil }
            routes.append(Route(unit: target, converter: converter, limit: preference.limit, skeleton: preference.skeleton))
        }
        if routes.isEmpty { return nil }
    }

    /// The route for a number: the first unit whose least number it reaches, or else the last unit.
    func route(_ quantity: Double) -> Route {
        for route in routes where route.converter.greaterThanOrEqual(abs(quantity) * (1 + Double.ulpOfOne), route.limit) { return route }
        return routes[routes.count - 1]
    }
}

/// A formatter for a unit that is converted. `usage`: nil for a mixed unit as it is.
func convertedUnitFormatter(_ unit: String?, usage given: String?, _ given2: NumberOptions, _ locale: String, numbers: UnsafePointer<UInt8>,
                            units: UnsafePointer<UInt8>, plurals: UnsafePointer<UInt8>, conversion: UnsafePointer<UInt8>,
                            locales: UnsafePointer<UInt8>) -> NumberOptionsFormatter {
    var options = given2
    if let unit { options.unit = .measure(unit) }
    if let given { options.usage = given }
    let unitData = UnitData(table: TableReader(table: units, locales: locales, kind: 10, name: "units"), locale: locale)
    let data = ConversionData(table: TableReader(table: conversion, locales: locales, kind: 11, name: "units/conversion"), units: unitData)
    // A usage with no unit of measure (none, a percentage, a currency): an error, as in ICU4C (U_ILLEGAL_ARGUMENT_ERROR when
    // a number is formatted; the percentage and the currency found 2026-11-25 by malformed skeletons).
    var hasMeasure = false
    if case .measure = options.unit { hasMeasure = true }
    if options.usage != nil, !hasMeasure {
        var formatter = unitFormatter(nil, options, locale, numbers: numbers, units: units, plurals: plurals, compact: nil, locales: locales)
        formatter.missing.append("a unit for the usage \(options.usage!)")
        return formatter
    }
    guard case .measure(let name) = options.unit, let parsed = data.unit(unitData.name(name)), options.usage != nil || parsed.isMixed else {
        // No conversion: a plain unit.
        return unitFormatter(nil, options, locale, numbers: numbers, units: units, plurals: plurals, compact: nil, locales: locales)
    }
    let numbersTable = NumbersTable(table: TableReader(table: numbers, locales: locales, kind: 3, name: "numbers"))
    var formatter = NumberOptionsFormatter(numbers: numbersTable, locale: locale, options: options,
                                       plurals: TableReader(table: plurals, locales: locales, kind: 7, name: "plurals"))
    formatter.missing.removeAll { $0 == "units" }
    let width = options.currencyWidth.unitWidth

    /// The patterns of a unit of the output: of its parts for a mixed unit.
    func patterns(_ unit: MeasureUnitImpl) -> (plain: [String?]?, mixed: MixedUnitPatterns?)? {
        guard let identifier = unit.serialized() else { return nil }
        if !unit.isMixed {
            return unitData.patterns(of: identifier, width: width, locale: locale).map { ($0, nil) }
        }
        var parts: [[String?]] = []
        for part in unit.individualUnits {
            guard let name = part.serialized(), let number = unitData.known(name).number else { return nil }
            parts.append((0..<6).map { unitData.form(number, width: width, $0) })
        }
        guard let list = (0..<4).map({ unitData.listPattern(width: width, part: $0) }) as? [String] else { return nil }
        return (nil, MixedUnitPatterns(parts: parts, list: list, integers: NumberOptionsFormatter(numbers: numbersTable, locale: locale, options: NumberOptions())))
    }

    if let usage = options.usage {
        // The units that the region prefers for the usage, for the quantity of the unit.
        var router = UnitsRouter(input: parsed, usage: usage, region: unitData.region(ofLocaleIdentifier: locale), keywords: LocaleKeywords(locale), data)
            ?? UnitsRouter()
        for index in router.routes.indices {
            guard let found = patterns(router.routes[index].unit) else {
                router.routes = []
                break
            }
            router.routes[index].patterns = found.plain
            router.routes[index].mixed = found.mixed
            // The precision of the unit: of the data, or else a whole number, with 2 digits for a number below 10.
            if options.precision == nil {
                let skeleton = router.routes[index].skeleton
                router.routes[index].precision = (skeleton.isEmpty ? nil : NumberOptions(skeleton: skeleton)?.precision)
                    ?? .fractionAndSignificant(minFraction: 0, maxFraction: 0, minSignificant: 1, maxSignificant: 2, relaxed: true, retainTrailingZeros: false)
            }
        }
        guard !router.routes.isEmpty else {
            formatter.missing.append("the usage \(usage) for the unit \(name)")
            return formatter
        }
        let routes = router
        formatter.unitConversion = { value, formatter in
            let route = routes.route(value)
            let (values, index) = route.converter.convert(value, round: { formatter.rounded($0, precision: route.precision) })
            if let mixed = route.mixed {
                let made = mixed.pattern(values: values, indexOfQuantity: index, formatter: formatter, precision: route.precision)
                return (made.value, made.pattern, route.precision)
            }
            let category = formatter.pluralCategory(ofRounded: values[index], precision: route.precision)
            let patterns = route.patterns ?? []
            return (values[index], patterns.isEmpty ? nil : patterns[MixedUnitPatterns.categories.firstIndex(of: category) ?? 5] ?? patterns[5], route.precision)
        }
        return formatter
    }
    // A mixed unit: the number is of its largest part.
    guard let converter = ComplexUnitsConverter(target: parsed, data), let mixed = patterns(parsed)?.mixed else {
        formatter.missing.append("the unit \(name)")
        return formatter
    }
    formatter.unitConversion = { value, formatter in
        let (values, index) = converter.convert(value, round: { formatter.rounded($0, precision: nil) })
        let made = mixed.pattern(values: values, indexOfQuantity: index, formatter: formatter, precision: nil)
        return (made.value, made.pattern, nil)
    }
    return formatter
}

extension ConvertedUnitFormat {
    /// A formatter of numbers with a unit that is converted, with a unit and a locale that are known only at run time.
    /// - A mixed unit: `formatter(unitIdentifier: "foot-and-inch", …).format(5.25)` is "5 ft, 3 in"; the number is of
    ///   the largest part.
    /// - A usage: `formatter(unitIdentifier: "meter", usage: "road", …)` writes a number of meters in the unit that
    ///   the region of the locale prefers for a road. The usages are those of CLDR: "default", "person-height",
    ///   "road", "weather", "vehicle-fuel", …
    /// The data of the app must have the units that the numbers are written in: the configuration lists them.
    @usableFromInline
    package func formatter(unitIdentifier: String?, usage: String? = nil, _ options: NumberOptions = NumberOptions(),
                          inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        convertedUnitFormatter(unitIdentifier, usage: usage, options, identifier, numbers: self.numbers, units: self.units, plurals: self.plurals,
                               conversion: self.conversion, locales: self.locales)
    }

    /// The same, in a locale that the code names.
    @usableFromInline
    package func formatter(unitIdentifier: String?, usage: String? = nil, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        convertedUnitFormatter(unitIdentifier, usage: usage, options, String(cString: locale.identifier), numbers: self.numbers, units: self.units,
                               plurals: self.plurals, conversion: self.conversion, locales: self.locales)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension NumberOptionsFormatter {
    /// A formatter of numbers with a unit that is converted, with a unit and a locale that are known only at run time.
    /// - A mixed unit: `formatter(unitIdentifier: "foot-and-inch", …).format(5.25)` is "5 ft, 3 in"; the number is of
    ///   the largest part.
    /// - A usage: `formatter(unitIdentifier: "meter", usage: "road", …)` writes a number of meters in the unit that
    ///   the region of the locale prefers for a road. The usages are those of CLDR: "default", "person-height",
    ///   "road", "weather", "vehicle-fuel", …
    /// The data of the app must have the units that the numbers are written in: the configuration lists them.
    @_alwaysEmitIntoClient
    public init(unitIdentifier: String?, usage: String?, _ options: NumberOptions = NumberOptions(), locale: String) {
        self = ConvertedUnitFormat.tables.formatter(unitIdentifier: unitIdentifier, usage: usage, options, inLocaleIdentifier: locale)
    }

    /// The same, in a locale that the code names.
    @_alwaysEmitIntoClient
    public init(unitIdentifier: String?, usage: String?, _ options: NumberOptions = NumberOptions(), locale: LocaleIdentifier) {
        self = ConvertedUnitFormat.tables.formatter(unitIdentifier: unitIdentifier, usage: usage, options, in: locale)
    }
}
