// The conversion of units: "foot" to "meter", "mile-per-gallon" to "liter-per-100-kilometer", a number of feet to
// feet and inches. As ICU4C does it, in the same order of the arithmetic, so that the numbers are the same
// (i18n/units_converter.cpp, units_complexconverter.cpp, units_data.cpp). The factors are data of the kind
// units/conversion; the constants in them ("ft_to_m") are in the code, as in ICU4C.

// The C library, for the functions of mathematics (sin, cos, pow, ...): not Foundation (the library has no Foundation).
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(CRT)
import CRT
#endif
import ICU4S

/// The conversion data: the kind units/conversion, and the unit data for reading unit identifiers.
struct ConversionData {
    let table: TableReader
    let units: UnitData
    let start: Int?

    init(table: TableReader, units: UnitData) {
        self.table = table
        self.units = units
        start = LocaleStart(table: table, kind: "units/conversion", identifier: "und").start
    }

    func text(_ key: Int) -> String? { table.find(from: start, key: key).map { table.string($0.reference) } }

    /// A number of 24 bits for a name: as name_number() of the data build.
    static func number(_ name: String) -> Int {
        var value: UInt32 = 0x811C9DC5
        for byte in name.utf8 { value = (value ^ UInt32(byte)) &* 0x01000193 }
        return Int((value ^ (value >> 24)) & 0xFFFFFF)
    }

    struct Info {
        var baseUnit = "", factor = "", offset = "", special = "", systems = ""
    }

    /// How a simple unit is converted to its base unit. nil for a unit that the data does not have.
    func info(_ unit: String) -> Info? {
        let number = UnitData.number(unit)
        guard let head = text(number << 8)?.split(separator: " "), head.count == 2, head[0] == unit else { return nil }
        return Info(baseUnit: String(head[1]), factor: text(number << 8 | 1) ?? "", offset: text(number << 8 | 2) ?? "",
                    special: text(number << 8 | 3) ?? "", systems: text(number << 8 | 4) ?? "")
    }

    /// The quantity of a base unit: "speed" for "meter-per-second".
    func quantity(ofBaseUnit identifier: String) -> String? {
        guard let fields = text(0x8000_0000 | ConversionData.number(identifier))?.split(separator: " "), fields.count == 2, fields[0] == identifier else { return nil }
        return String(fields[1])
    }

    func unit(_ identifier: String) -> MeasureUnitImpl? { MeasureUnitImpl(identifier, data: units) }
}

/// A factor of a conversion: a ratio, with the powers of the constants not yet multiplied in (Factor of ICU4C).
struct ConversionFactor {
    var numerator = 1.0
    var denominator = 1.0
    var offset = 0.0
    var constants = [Int](repeating: 0, count: 15)

    static let constantValues: [Double] = [
        0.3048,                         // ft_to_m
        411557987.0 / 131002976.0,      // PI
        9.80665,                        // gravity
        6.67408E-11,                    // G
        0.00454609,                     // gal_imp_to_m3
        0.45359237,                     // lb_to_kg
        180.1557,                       // glucose_molar_mass
        6.02214076E+23,                 // item_per_mole
        149597870700,                   // meters_per_AU
        31557600,                       // sec_per_julian_year
        299792458,                      // speed_of_light_meters_per_second
        2401.0 / (1331.0 * 1000.0),     // sho_to_m3
        400.0 / 121.0,                  // tsubo_to_m2
        4.0 / 121.0,                    // shaku_to_m
        1.66053878283E-27,              // AMU
    ]
    static let constantNames = ["ft_to_m", "PI", "gravity", "G", "gal_imp_to_m3", "lb_to_kg", "glucose_molar_mass", "item_per_mole", "meters_per_AU",
                                "sec_per_julian_year", "speed_of_light_meters_per_second", "sho_to_m3", "tsubo_to_m2", "shaku_to_m", "AMU"]

    mutating func multiply(by other: ConversionFactor) {
        numerator *= other.numerator
        denominator *= other.denominator
        for index in constants.indices { constants[index] += other.constants[index] }
        offset = max(other.offset, offset)
    }

    mutating func divide(by other: ConversionFactor) {
        numerator *= other.denominator
        denominator *= other.numerator
        for index in constants.indices { constants[index] -= other.constants[index] }
        offset = max(other.offset, offset)
    }

    mutating func power(_ power: Int) {
        for index in constants.indices { constants[index] *= power }
        numerator = pow(numerator, Double(abs(power)))
        denominator = pow(denominator, Double(abs(power)))
        if power < 0 { swap(&numerator, &denominator) }
    }

    mutating func apply(_ prefix: UnitPrefix?) {
        guard let prefix else { return }
        let factor = pow(Double(prefix.base), Double(abs(prefix.power)))
        if prefix.power >= 0 { numerator *= factor } else { denominator *= factor }
    }

    mutating func substituteConstants() {
        for index in constants.indices where constants[index] != 0 {
            let value = pow(ConversionFactor.constantValues[index], Double(abs(constants[index])))
            if constants[index] < 0 { denominator *= value } else { numerator *= value }
            constants[index] = 0
        }
    }

    /// One part of a factor: "ft_to_m", "12", "PI^2" (addFactorElement and addSingleFactorConstant of ICU4C).
    /// false for a text that is no number and no constant.
    mutating func add(element: Substring, sign: Int) -> Bool {
        var base = element, power = 1
        if let caret = element.firstIndex(of: "^") {
            base = element[..<caret]
            guard let value = Double(element[element.index(after: caret)...]) else { return false }
            power = Int(value)
        }
        switch base {
        case "ft2_to_m2": constants[0] += 2 * power * sign
        case "ft3_to_m3": constants[0] += 3 * power * sign
        case "in3_to_m3":
            constants[0] += 3 * power * sign
            denominator *= pow(Double(12 * 12 * 12), Double(power * sign))
        case "gal_to_m3":
            constants[0] += 3 * power * sign
            numerator *= pow(231, Double(power * sign))
            denominator *= pow(Double(12 * 12 * 12), Double(power * sign))
        default:
            if let index = ConversionFactor.constantNames.firstIndex(of: String(base)) {
                constants[index] += power * sign
            } else {
                guard let value = Double(base) else { return false }
                if sign < 0 { denominator *= pow(value, Double(power)) } else { numerator *= pow(value, Double(power)) }
            }
        }
        return true
    }

    /// A factor as CLDR writes it: "ft_to_m*5280", "lb_to_kg/16" (extractFactorConversions of ICU4C). All after the
    /// first "/" divides.
    init?(_ text: String) {
        let bytes = Array(text.utf8)
        var sign = 1, start = 0
        for index in bytes.indices {
            if bytes[index] == UInt8(ascii: "*") || bytes[index] == UInt8(ascii: "/") {
                guard add(element: Substring(String(decoding: bytes[start..<index], as: UTF8.self)), sign: sign) else { return nil }
                start = index + 1
            } else if index == bytes.count - 1 {
                guard add(element: Substring(String(decoding: bytes[start...], as: UTF8.self)), sign: sign) else { return nil }
            }
            if bytes[index] == UInt8(ascii: "/") { sign = -1 }
        }
    }

    init() {}
}

extension ConversionData {
    /// A number, or a ratio of 2 numbers: "273.15", "2298.35/9". An empty text is 0.
    static func ratio(_ text: String) -> Double {
        if text.isEmpty { return 0 }
        if let slash = text.firstIndex(of: "/") {
            return (Double(text[..<slash]) ?? 0) / (Double(text[text.index(after: slash)...]) ?? 0)
        }
        return Double(text) ?? 0
    }

    /// The factor of a unit to its base units (loadCompoundFactor of ICU4C).
    func factor(_ unit: MeasureUnitImpl) -> ConversionFactor? {
        var result = ConversionFactor()
        for single in unit.singles {
            guard let info = info(single.name), var one = ConversionFactor(info.factor) else { return nil }
            one.offset = ConversionData.ratio(info.offset)
            one.apply(single.prefix)
            one.power(single.dimensionality)
            result.multiply(by: one)
        }
        if unit.constantDenominator != 0 { result.denominator *= Double(unit.constantDenominator) }
        return result
    }

    /// The base units of a unit: "meter-per-second" for "mile-per-hour" (extractCompoundBaseUnit of ICU4C).
    func baseUnit(_ unit: MeasureUnitImpl) -> MeasureUnitImpl? {
        var result = MeasureUnitImpl()
        for single in unit.singles {
            guard let info = info(single.name), let base = self.unit(info.baseUnit) else { return nil }
            for var part in base.singles {
                part.dimensionality *= single.dimensionality
                result.append(part)
            }
        }
        return result
    }

    enum Convertibility { case convertible, reciprocal, unconvertible }

    /// Can one unit be converted to another: as it is, or as 1 divided by it (miles per gallon, liters per 100 km).
    func convertibility(_ source: MeasureUnitImpl, _ target: MeasureUnitImpl) -> Convertibility {
        guard !source.isMixed, !target.isMixed, let sourceBase = baseUnit(source), let targetBase = baseUnit(target) else { return .unconvertible }
        var same: [Int: Int] = [:], inverse: [Int: Int] = [:]
        for single in sourceBase.singles {
            same[single.index, default: 0] += single.dimensionality
            inverse[single.index, default: 0] += single.dimensionality
        }
        for single in targetBase.singles {
            same[single.index, default: 0] -= single.dimensionality
            inverse[single.index, default: 0] += single.dimensionality
        }
        if same.values.allSatisfy({ $0 == 0 }) { return .convertible }
        if inverse.values.allSatisfy({ $0 == 0 }) { return .reciprocal }
        return .unconvertible
    }

    /// The name of a special scale of a unit ("beaufort"), for a unit that is one simple unit with no prefix and no power.
    func specialName(_ unit: MeasureUnitImpl) -> String {
        guard !unit.isMixed, !unit.isCompound, unit.singles.count == 1, unit.singles[0].dimensionality == 1, unit.singles[0].prefix == nil else { return "" }
        return info(unit.singles[0].name)?.special ?? ""
    }

    func isSimple(_ unit: MeasureUnitImpl) -> Bool {
        if unit.isMixed || unit.isCompound { return false }
        if unit.singles.isEmpty { return true }
        return unit.singles[0].dimensionality == 1 && unit.singles[0].prefix == nil
    }

    /// The quantity of a unit, by its base units: "length" (getUnitQuantity of ICU4C).
    func quantity(of base: MeasureUnitImpl) -> String? {
        var candidates: [MeasureUnitImpl] = [base, base.reciprocal]
        let simple = base.simplified
        candidates += [simple, simple.reciprocal]
        for candidate in candidates {
            if let identifier = candidate.serialized(), let found = quantity(ofBaseUnit: identifier) { return found }
        }
        return nil
    }
}

extension MeasureUnitImpl {
    var reciprocal: MeasureUnitImpl {
        var result = self
        for index in result.singles.indices { result.singles[index].dimensionality *= -1 }
        if !result.singles.isEmpty && (result.singles.count > 1 || result.singles[0].dimensionality < 0) { result.isCompound = true }
        return result
    }

    /// copyAndSimplify of ICU4C: the same unit with the same prefix once, with the sum of its powers.
    var simplified: MeasureUnitImpl {
        var result = MeasureUnitImpl()
        for single in singles {
            if let same = result.singles.firstIndex(where: { $0.name == single.name && $0.prefix == single.prefix }) {
                result.singles[same].dimensionality += single.dimensionality
            } else {
                result.append(single)
            }
        }
        return result
    }

    /// Each simple unit of a mixed unit as a unit of its own. A unit that is not mixed is one unit.
    var individualUnits: [MeasureUnitImpl] {
        if !isMixed { return [self] }
        return singles.map { single in
            var unit = MeasureUnitImpl()
            unit.append(single)
            if single.dimensionality < 0 { unit.isCompound = true }
            return unit
        }
    }
}

/// The conversion of one unit to another (UnitsConverter of ICU4C).
struct UnitsConverter: Sendable {
    var factorNumerator = 1.0
    var factorDenominator = 1.0
    var sourceOffset = 0.0
    var targetOffset = 0.0
    var reciprocal = false
    var specialSource = ""
    var specialTarget = ""

    /// nil for 2 units that are not of the same quantity.
    init?(_ source: MeasureUnitImpl, _ target: MeasureUnitImpl, _ data: ConversionData) {
        let state = data.convertibility(source, target)
        if state == .unconvertible { return nil }
        specialSource = data.specialName(source)
        specialTarget = data.specialName(target)
        if specialSource.isEmpty && specialTarget.isEmpty {
            guard let sourceToBase = data.factor(source), let targetToBase = data.factor(target) else { return nil }
            var final = ConversionFactor()
            final.multiply(by: sourceToBase)
            if state == .convertible { final.divide(by: targetToBase) } else { final.multiply(by: targetToBase) }
            final.substituteConstants()
            factorNumerator = final.numerator
            factorDenominator = final.denominator
            if data.isSimple(source) && data.isSimple(target) {
                sourceOffset = sourceToBase.offset * sourceToBase.denominator / sourceToBase.numerator
                targetOffset = targetToBase.offset * targetToBase.denominator / targetToBase.numerator
            }
            reciprocal = state == .reciprocal
        } else if specialSource.isEmpty || specialTarget.isEmpty {
            if state != .convertible { return nil }
            guard var final = data.factor(specialSource.isEmpty ? source : target) else { return nil }
            final.substituteConstants()
            factorNumerator = final.numerator
            factorDenominator = final.denominator
        }
    }

    /// The conversion as one factor and one number to add (getConversionInfo of ICU4C).
    var info: (rate: Double, offset: Double, reciprocal: Bool) {
        (factorNumerator / factorDenominator, sourceOffset * (factorNumerator / factorDenominator) - targetOffset, reciprocal)
    }

    /// 1: the first unit is larger; -1: smaller; 0: the same. nil for units that cannot be compared.
    static func compare(_ first: MeasureUnitImpl, _ second: MeasureUnitImpl, _ data: ConversionData) -> Int? {
        guard data.convertibility(first, second) == .convertible else { return nil }
        let firstSpecial = data.specialName(first), secondSpecial = data.specialName(second)
        if !firstSpecial.isEmpty || !secondSpecial.isEmpty {
            if firstSpecial.isEmpty { return -1 }
            if secondSpecial.isEmpty { return 1 }
            return firstSpecial == secondSpecial ? 0 : firstSpecial < secondSpecial ? -1 : 1
        }
        guard var one = data.factor(first), var other = data.factor(second) else { return nil }
        one.substituteConstants()
        other.substituteConstants()
        let difference = one.numerator / one.denominator - other.numerator / other.denominator
        return difference > 0 ? 1 : difference < 0 ? -1 : 0
    }

    /// The least speed in meters per second of each number of the Beaufort scale; the last is the end of 17.
    static let beaufort: [Double] = [0.0, 0.3, 1.6, 3.4, 5.5, 8.0, 10.8, 13.9, 17.2, 20.8, 24.5, 28.5, 32.7, 36.9, 41.4, 46.1, 51.1, 55.8, 61.4]

    static func scaleToBase(_ given: Double) -> Double {
        let most = beaufort.count - 2
        var value = abs(given) + 0.5
        if value > Double(most) { value = Double(most) }
        let index = Int(value)
        return (beaufort[index] + beaufort[index + 1]) / 2.0
    }

    static func baseToScale(_ given: Double) -> Double {
        let most = beaufort.count - 2, key = abs(given)
        if key >= beaufort[most] { return Double(most) }
        var begin = 0, middle = 0, end = most + 1
        while begin < end {
            middle = (begin + end) / 2
            if key < beaufort[middle] {
                end = middle
            } else if key > beaufort[middle + 1] {
                begin = middle + 1
            } else {
                break
            }
        }
        return Double(middle)
    }

    func convert(_ input: Double) -> Double {
        if !specialSource.isEmpty || !specialTarget.isEmpty {
            var base = input
            if !specialSource.isEmpty {
                base = specialSource == "beaufort" ? UnitsConverter.scaleToBase(input) : input
            } else {
                base = input * factorNumerator / factorDenominator
            }
            if !specialTarget.isEmpty { return specialTarget == "beaufort" ? UnitsConverter.baseToScale(base) : base }
            return base * factorDenominator / factorNumerator
        }
        var result = input + sourceOffset
        result *= factorNumerator / factorDenominator
        result -= targetOffset
        if reciprocal {
            if result == 0 { return .infinity }
            result = 1.0 / result
        }
        return result
    }

    func convertInverse(_ input: Double) -> Double {
        var result = input
        if !specialSource.isEmpty || !specialTarget.isEmpty {
            var base = input
            if !specialTarget.isEmpty {
                base = specialTarget == "beaufort" ? UnitsConverter.scaleToBase(input) : input
            } else {
                base = input * factorNumerator / factorDenominator
            }
            if !specialSource.isEmpty { return specialSource == "beaufort" ? UnitsConverter.baseToScale(base) : base }
            return base * factorDenominator / factorNumerator
        }
        if reciprocal {
            if result == 0 { return .infinity }
            result = 1.0 / result
        }
        result += targetOffset
        result *= factorDenominator / factorNumerator
        result -= sourceOffset
        return result
    }
}

/// The conversion of a number of one unit to a mixed unit: 5.25 feet to 5 feet and 3 inches
/// (ComplexUnitsConverter of ICU4C).
struct ComplexUnitsConverter: Sendable {
    /// The units from the largest to the smallest, each with its place in the mixed unit.
    var units: [(unit: MeasureUnitImpl, index: Int)] = []
    var converters: [UnitsConverter] = []

    /// To a unit, from its largest part: a number of feet for "foot-and-inch".
    init?(target: MeasureUnitImpl, _ data: ConversionData) {
        let parts = target.individualUnits
        guard var biggest = parts.first else { return nil }
        for part in parts.dropFirst() {
            guard let order = UnitsConverter.compare(part, biggest, data) else { return nil }
            if order > 0 { biggest = part }
        }
        self.init(input: biggest, output: target, data)
    }

    init?(input: MeasureUnitImpl, output: MeasureUnitImpl, _ data: ConversionData) {
        units = output.individualUnits.enumerated().map { ($0.element, $0.offset) }
        guard !units.isEmpty else { return nil }
        // From the largest unit to the smallest. (An insertion sort: the list is short.)
        for index in units.indices.dropFirst() {
            var place = index
            while place > 0 {
                guard let order = UnitsConverter.compare(units[place - 1].unit, units[place].unit, data) else { return nil }
                if order >= 0 { break }
                units.swapAt(place - 1, place)
                place -= 1
            }
        }
        for index in units.indices {
            guard let converter = UnitsConverter(index == 0 ? input : units[index - 1].unit, units[index].unit, data) else { return nil }
            converters.append(converter)
        }
    }

    func greaterThanOrEqual(_ quantity: Double, _ limit: Double) -> Bool { converters[0].convert(quantity) >= limit }

    /// The numbers of the units, in the order of the mixed unit: whole numbers but for the smallest unit, which has
    /// the rest. `round`: how the formatter rounds the rest; a rest that rounds up to a whole larger unit goes there.
    func convert(_ given: Double, round: ((Double) -> Double)?) -> (values: [Double], indexOfQuantity: Int) {
        var quantity = given, sign = 1.0
        if quantity < 0 && converters.count > 1 {
            quantity *= -1
            sign = -1
        }
        var whole = [Int64](repeating: 0, count: converters.count - 1)
        for index in converters.indices {
            quantity = converters[index].convert(quantity)
            if index < converters.count - 1 {
                let floored: Int64 = quantity.isNaN ? 0 : ComplexUnitsConverter.floor(quantity * (1 + Double.ulpOfOne))
                whole[index] = floored
                let rest = quantity - Double(floored)
                quantity = rest < 0 ? 0 : rest
            }
        }
        // applyRounder of ICU4C.
        if !quantity.isInfinite, !quantity.isNaN, let round {
            quantity = round(quantity)
            let last = converters.count - 1
            if last > 0 {
                var carry = ComplexUnitsConverter.floor(converters[last].convertInverse(quantity) * (1 + Double.ulpOfOne))
                if carry > 0 {
                    quantity -= converters[last].convert(Double(carry))
                    whole[last - 1] += carry
                    var place = last - 1
                    while place > 0 {
                        carry = ComplexUnitsConverter.floor(converters[place].convertInverse(Double(whole[place])) * (1 + Double.ulpOfOne))
                        if carry <= 0 { break }
                        whole[place] -= Int64(converters[place].convert(Double(carry)).rounded())
                        whole[place - 1] += carry
                        place -= 1
                    }
                }
            }
        }
        var values = [Double](repeating: 0, count: converters.count)
        for index in converters.indices {
            values[units[index].index] = index < converters.count - 1 ? Double(whole[index]) * sign : quantity * sign
        }
        return (values, units[converters.count - 1].index)
    }

    static func floor(_ value: Double) -> Int64 {
        let floored = value.rounded(.down)
        return floored >= 9.2e18 ? Int64.max : floored <= -9.2e18 ? Int64.min : Int64(floored)
    }
}

extension UnitConversion {
    var data: ConversionData {
        ConversionData(table: TableReader(table: self.conversion, locales: self.locales, kind: 11, name: "units/conversion"),
                       units: UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: "und"))
    }

    /// A number of one unit as a number of another unit: 1000 feet are 304.8 meters. The units are as CLDR names
    /// them ("foot", "mile-per-gallon", "liter-per-100-kilometer"). nil for a text that is no unit, and for 2 units
    /// that are not of the same quantity.
    public func convert(_ value: Double, from source: String, to target: String) -> Double? {
        let data = self.data
        guard let from = data.unit(source), let to = data.unit(target), let converter = UnitsConverter(from, to, data) else { return nil }
        return converter.convert(value)
    }

    /// The quantity of a unit: "length" for "foot", "speed" for "mile-per-hour". nil for a text that is no unit.
    public func quantity(ofUnitIdentifier identifier: String) -> String? {
        let data = self.data
        return data.unit(identifier).flatMap(data.baseUnit).flatMap(data.quantity(of:))
    }
}
