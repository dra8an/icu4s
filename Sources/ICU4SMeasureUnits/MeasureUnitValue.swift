// A unit of measure as a value, with ICU4C's operations on it (MeasureUnit of i18n/measunit.cpp and
// measunit_extra.cpp): its prefix and power, the product and the reciprocal of units, the simple units of a compound
// unit. Where ICU4C sets an error (an operation that a compound or a mixed unit does not have, a power above 15),
// the result is nil. A product of its own (decision 86): an app that formats units but does not compute with them
// does not carry this code.

import ICU4S
import ICU4SUnits

/// A unit of measure: one unit ("kilometer", "per-cubic-centimeter"), a compound unit ("meter-per-second"), a mixed unit
/// ("foot-and-inch"), or no unit at all (dimensionless, the identifier ""). Two units are equal when their identifiers
/// are, as in ICU4C.
public struct ICUMeasureUnit: Equatable, Sendable {
    /// UMeasureUnitComplexity of ICU4C.
    public enum Complexity: Sendable { case single, compound, mixed }

    /// A prefix of a unit: kilo is 10 to the power 3, kibi is 1024 to the power 1 (UMeasurePrefix of ICU4C).
    public struct Prefix: Equatable, Sendable {
        public let base: Int
        public let power: Int
        public static let one = Prefix(base: 10, power: 0)
        public static let quecto = Prefix(base: 10, power: -30), ronto = Prefix(base: 10, power: -27), yocto = Prefix(base: 10, power: -24)
        public static let zepto = Prefix(base: 10, power: -21), atto = Prefix(base: 10, power: -18), femto = Prefix(base: 10, power: -15)
        public static let pico = Prefix(base: 10, power: -12), nano = Prefix(base: 10, power: -9), micro = Prefix(base: 10, power: -6)
        public static let milli = Prefix(base: 10, power: -3), centi = Prefix(base: 10, power: -2), deci = Prefix(base: 10, power: -1)
        public static let deka = Prefix(base: 10, power: 1), hecto = Prefix(base: 10, power: 2), kilo = Prefix(base: 10, power: 3)
        public static let mega = Prefix(base: 10, power: 6), giga = Prefix(base: 10, power: 9), tera = Prefix(base: 10, power: 12)
        public static let peta = Prefix(base: 10, power: 15), exa = Prefix(base: 10, power: 18), zetta = Prefix(base: 10, power: 21)
        public static let yotta = Prefix(base: 10, power: 24), ronna = Prefix(base: 10, power: 27), quetta = Prefix(base: 10, power: 30)
        public static let kibi = Prefix(base: 1024, power: 1), mebi = Prefix(base: 1024, power: 2), gibi = Prefix(base: 1024, power: 3)
        public static let tebi = Prefix(base: 1024, power: 4), pebi = Prefix(base: 1024, power: 5), exbi = Prefix(base: 1024, power: 6)
        public static let zebi = Prefix(base: 1024, power: 7), yobi = Prefix(base: 1024, power: 8)

        init(base: Int, power: Int) { (self.base, self.power) = (base, power) }

        init(_ prefix: UnitPrefix?) { self = prefix.map { Prefix(base: $0.base, power: $0.power) } ?? .one }

        /// The prefix of the identifiers; nil for one.
        var unitPrefix: UnitPrefix? { UnitPrefix.all.first { $0.base == base && $0.power == power } }
    }

    let unit: MeasureUnitImpl

    /// No unit: the identifier "" (the MeasureUnit of ICU4C's default constructor).
    public static let dimensionless = ICUMeasureUnit(MeasureUnitImpl())

    init(_ unit: MeasureUnitImpl) {
        var unit = unit
        unit.isCompound = !unit.isMixed && (unit.singles.count > 1 || unit.constantDenominator != 0)
        self.unit = unit
    }

    /// The identifier in its one form ("meter-per-second", "per-pow4-kilometer"); "" for no unit.
    public var identifier: String { unit.serialized() ?? "" }

    public static func == (a: ICUMeasureUnit, b: ICUMeasureUnit) -> Bool { a.identifier == b.identifier }

    public var complexity: Complexity { unit.isMixed ? .mixed : unit.isCompound ? .compound : .single }

    /// The prefix of a single unit; one for no unit. nil for a compound or mixed unit.
    public var prefix: Prefix? {
        guard complexity == .single else { return nil }
        return Prefix(unit.singles.first?.prefix)
    }

    /// The power of a single unit ("cubic-meter" 3, "per-second" -1); 0 for no unit. nil for a compound or mixed unit.
    public var dimensionality: Int? {
        guard complexity == .single else { return nil }
        return unit.singles.first?.dimensionality ?? 0
    }

    /// The single unit with another prefix ("kilometer" with centi is "centimeter"); no unit stays no unit. nil for a
    /// compound or mixed unit.
    public func withPrefix(_ prefix: Prefix) -> ICUMeasureUnit? {
        guard complexity == .single else { return nil }
        guard prefix == .one || prefix.unitPrefix != nil else { return nil }
        var result = unit
        if !result.singles.isEmpty { result.singles[0].prefix = prefix.unitPrefix }
        return ICUMeasureUnit(result)
    }

    /// The single unit with another power ("meter" with 2 is "square-meter"); no unit stays no unit. nil for a
    /// compound or mixed unit, or a power that an identifier cannot have (above 15).
    public func withDimensionality(_ power: Int) -> ICUMeasureUnit? {
        guard complexity == .single, abs(power) <= 15 else { return nil }
        var result = unit
        if !result.singles.isEmpty { result.singles[0].dimensionality = power }
        return ICUMeasureUnit(result)
    }

    /// The unit with every power negated: "meter-per-second" is "second-per-meter". nil for a mixed unit or a unit with
    /// a constant ("per-100-kilometer").
    public func reciprocal() -> ICUMeasureUnit? {
        guard !unit.isMixed, unit.constantDenominator == 0 else { return nil }
        var result = unit
        for index in result.singles.indices { result.singles[index].dimensionality = -result.singles[index].dimensionality }
        result.normalize()
        return ICUMeasureUnit(result)
    }

    /// The product of 2 units: "meter" and "square-kilosecond" is "meter-square-kilosecond"; a unit that is in both gets
    /// the sum of the powers. nil for a mixed unit, 2 constants, or a power above 15.
    public func product(_ other: ICUMeasureUnit) -> ICUMeasureUnit? {
        guard !unit.isMixed, !other.unit.isMixed, unit.constantDenominator == 0 || other.unit.constantDenominator == 0 else { return nil }
        var result = unit
        result.isCompound = true
        for single in other.unit.singles { result.append(single) }
        result.singles.removeAll { $0.dimensionality == 0 }
        guard result.singles.allSatisfy({ abs($0.dimensionality) <= 15 }) else { return nil }
        result.constantDenominator = max(unit.constantDenominator, other.unit.constantDenominator)
        result.isCompound = result.singles.count > 1 || result.constantDenominator != 0
        result.normalize()
        return ICUMeasureUnit(result)
    }

    /// The single units: of a compound unit in the order of its identifier ("centimeter", "square-kilosecond",
    /// "per-kilometer"); of a mixed unit in its own order. None for no unit (splitToSingleUnits of ICU4C).
    public var singleUnits: [ICUMeasureUnit] {
        var ordered = unit
        ordered.normalize()
        return ordered.singles.map { single in
            var one = MeasureUnitImpl()
            one.append(single)
            return ICUMeasureUnit(one)
        }
    }
}

extension ICUUnitFormat {
    /// A unit from its identifier (MeasureUnit::forIdentifier of ICU4C): a unit of the data, or one made of them ("" is
    /// no unit). nil for a text that is no unit identifier.
    public func unit(identifier: String) -> ICUMeasureUnit? {
        if identifier.isEmpty { return .dimensionless }
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: "und")
        return MeasureUnitImpl(identifier, data: data).map(ICUMeasureUnit.init)
    }
}
