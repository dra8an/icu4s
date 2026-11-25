// A unit of measure as a value, with ICU4C's operations on it (MeasureUnit of i18n/measunit.cpp and
// measunit_extra.cpp): its prefix and power, the product and the reciprocal of units, the simple units of a compound
// unit. Where ICU4C sets an error (an operation that a compound or a mixed unit does not have, a power above 15),
// the result is nil. A product of its own (decision 86): an app that formats units but does not compute with them
// does not carry this code.

import Core
import Units

/// A unit of measure: one unit ("kilometer", "per-cubic-centimeter"), a compound unit ("meter-per-second"), a mixed unit
/// ("foot-and-inch"), or no unit at all (dimensionless, the identifier ""). Two units are equal when their identifiers
/// are, as in ICU4C.
public struct MeasureUnit: Equatable, Sendable {
    /// UMeasureUnitComplexity of ICU4C.
    public enum Complexity: Sendable {
        /// One unit, with a prefix and a power or not: "kilometer", "square-meter".
        case single
        /// A product or quotient of units: "meter-per-second".
        case compound
        /// Units added up, as in "5 ft, 10 in": "foot-and-inch".
        case mixed
    }

    /// A prefix of a unit: kilo is 10 to the power 3, kibi is 1024 to the power 1 (UMeasurePrefix of ICU4C).
    public struct Prefix: Equatable, Sendable {
        /// The base of the prefix: 10 for the SI prefixes (kilo), 1024 for the binary ones (kibi).
        public let base: Int
        /// The power of the base: 3 for kilo (10³), 1 for kibi (1024¹).
        public let power: Int
        /// No prefix: 10⁰.
        public static let one = Prefix(base: 10, power: 0)
        /// Quecto: 10⁻³⁰.
        public static let quecto = Prefix(base: 10, power: -30)
        /// Ronto: 10⁻²⁷.
        public static let ronto = Prefix(base: 10, power: -27)
        /// Yocto: 10⁻²⁴.
        public static let yocto = Prefix(base: 10, power: -24)
        /// Zepto: 10⁻²¹.
        public static let zepto = Prefix(base: 10, power: -21)
        /// Atto: 10⁻¹⁸.
        public static let atto = Prefix(base: 10, power: -18)
        /// Femto: 10⁻¹⁵.
        public static let femto = Prefix(base: 10, power: -15)
        /// Pico: 10⁻¹².
        public static let pico = Prefix(base: 10, power: -12)
        /// Nano: 10⁻⁹.
        public static let nano = Prefix(base: 10, power: -9)
        /// Micro: 10⁻⁶.
        public static let micro = Prefix(base: 10, power: -6)
        /// Milli: 10⁻³.
        public static let milli = Prefix(base: 10, power: -3)
        /// Centi: 10⁻².
        public static let centi = Prefix(base: 10, power: -2)
        /// Deci: 10⁻¹.
        public static let deci = Prefix(base: 10, power: -1)
        /// Deka: 10¹.
        public static let deka = Prefix(base: 10, power: 1)
        /// Hecto: 10².
        public static let hecto = Prefix(base: 10, power: 2)
        /// Kilo: 10³.
        public static let kilo = Prefix(base: 10, power: 3)
        /// Mega: 10⁶.
        public static let mega = Prefix(base: 10, power: 6)
        /// Giga: 10⁹.
        public static let giga = Prefix(base: 10, power: 9)
        /// Tera: 10¹².
        public static let tera = Prefix(base: 10, power: 12)
        /// Peta: 10¹⁵.
        public static let peta = Prefix(base: 10, power: 15)
        /// Exa: 10¹⁸.
        public static let exa = Prefix(base: 10, power: 18)
        /// Zetta: 10²¹.
        public static let zetta = Prefix(base: 10, power: 21)
        /// Yotta: 10²⁴.
        public static let yotta = Prefix(base: 10, power: 24)
        /// Ronna: 10²⁷.
        public static let ronna = Prefix(base: 10, power: 27)
        /// Quetta: 10³⁰.
        public static let quetta = Prefix(base: 10, power: 30)
        /// Kibi: 1024¹.
        public static let kibi = Prefix(base: 1024, power: 1)
        /// Mebi: 1024².
        public static let mebi = Prefix(base: 1024, power: 2)
        /// Gibi: 1024³.
        public static let gibi = Prefix(base: 1024, power: 3)
        /// Tebi: 1024⁴.
        public static let tebi = Prefix(base: 1024, power: 4)
        /// Pebi: 1024⁵.
        public static let pebi = Prefix(base: 1024, power: 5)
        /// Exbi: 1024⁶.
        public static let exbi = Prefix(base: 1024, power: 6)
        /// Zebi: 1024⁷.
        public static let zebi = Prefix(base: 1024, power: 7)
        /// Yobi: 1024⁸.
        public static let yobi = Prefix(base: 1024, power: 8)

        init(base: Int, power: Int) { (self.base, self.power) = (base, power) }

        init(_ prefix: UnitPrefix?) { self = prefix.map { Prefix(base: $0.base, power: $0.power) } ?? .one }

        /// The prefix of the identifiers; nil for one.
        var unitPrefix: UnitPrefix? { UnitPrefix.all.first { $0.base == base && $0.power == power } }
    }

    let unit: MeasureUnitImpl

    /// No unit: the identifier "" (the MeasureUnit of ICU4C's default constructor).
    public static let dimensionless = MeasureUnit(MeasureUnitImpl())

    init(_ unit: MeasureUnitImpl) {
        var unit = unit
        unit.isCompound = !unit.isMixed && (unit.singles.count > 1 || unit.constantDenominator != 0)
        self.unit = unit
    }

    /// The identifier in its one form ("meter-per-second", "per-pow4-kilometer"); "" for no unit.
    public var identifier: String { unit.serialized() ?? "" }

    public static func == (a: MeasureUnit, b: MeasureUnit) -> Bool { a.identifier == b.identifier }

    /// Whether the unit is one unit, a compound or a mixed unit.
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
    public func withPrefix(_ prefix: Prefix) -> MeasureUnit? {
        guard complexity == .single else { return nil }
        guard prefix == .one || prefix.unitPrefix != nil else { return nil }
        var result = unit
        if !result.singles.isEmpty { result.singles[0].prefix = prefix.unitPrefix }
        return MeasureUnit(result)
    }

    /// The single unit with another power ("meter" with 2 is "square-meter"); no unit stays no unit. nil for a
    /// compound or mixed unit, or a power that an identifier cannot have (above 15).
    public func withDimensionality(_ power: Int) -> MeasureUnit? {
        guard complexity == .single, abs(power) <= 15 else { return nil }
        var result = unit
        if !result.singles.isEmpty { result.singles[0].dimensionality = power }
        return MeasureUnit(result)
    }

    /// The unit with every power negated: "meter-per-second" is "second-per-meter". nil for a mixed unit or a unit with
    /// a constant ("per-100-kilometer").
    public func reciprocal() -> MeasureUnit? {
        guard !unit.isMixed, unit.constantDenominator == 0 else { return nil }
        var result = unit
        for index in result.singles.indices { result.singles[index].dimensionality = -result.singles[index].dimensionality }
        result.normalize()
        return MeasureUnit(result)
    }

    /// The product of 2 units: "meter" and "square-kilosecond" is "meter-square-kilosecond"; a unit that is in both gets
    /// the sum of the powers. nil for a mixed unit, 2 constants, or a power above 15.
    public func product(_ other: MeasureUnit) -> MeasureUnit? {
        guard !unit.isMixed, !other.unit.isMixed, unit.constantDenominator == 0 || other.unit.constantDenominator == 0 else { return nil }
        var result = unit
        result.isCompound = true
        for single in other.unit.singles { result.append(single) }
        result.singles.removeAll { $0.dimensionality == 0 }
        guard result.singles.allSatisfy({ abs($0.dimensionality) <= 15 }) else { return nil }
        result.constantDenominator = max(unit.constantDenominator, other.unit.constantDenominator)
        result.isCompound = result.singles.count > 1 || result.constantDenominator != 0
        result.normalize()
        return MeasureUnit(result)
    }

    /// The single units: of a compound unit in the order of its identifier ("centimeter", "square-kilosecond",
    /// "per-kilometer"); of a mixed unit in its own order. None for no unit (splitToSingleUnits of ICU4C).
    public var singleUnits: [MeasureUnit] {
        var ordered = unit
        ordered.normalize()
        return ordered.singles.map { single in
            var one = MeasureUnitImpl()
            one.append(single)
            return MeasureUnit(one)
        }
    }
}

extension UnitFormat {
    /// A unit from its identifier (MeasureUnit::forIdentifier of ICU4C): a unit of the data, or one made of them ("" is
    /// no unit). nil for a text that is no unit identifier.
    @usableFromInline
    package func unit(identifier: String) -> MeasureUnit? {
        if identifier.isEmpty { return .dimensionless }
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: "und")
        return MeasureUnitImpl(identifier, data: data).map(MeasureUnit.init)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension MeasureUnit {
    /// A unit from its identifier (MeasureUnit::forIdentifier of ICU4C): a unit of the data, or one made of them ("" is
    /// no unit). nil for a text that is no unit identifier.
    @_alwaysEmitIntoClient
    public init?(identifier: String) {
        guard let made = UnitFormat.tables.unit(identifier: identifier) else { return nil }
        self = made
    }
}
