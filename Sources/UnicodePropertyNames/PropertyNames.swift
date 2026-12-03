// The names of Unicode properties and of their values (decision 132): ICU4C's aliases, from the kind properties/names.
// A module of its own (the review of 2026-12-02, item 9): only apps that look properties up by name (property patterns,
// transliteration rules, `PropertyNames`) carry it.

import Core
import CData
import PropertyTables

/// The names of the properties and of their values: ICU4C's aliases (u_getPropertyName, u_getPropertyValueName,
/// u_getPropertyEnum, u_getPropertyValueEnum). Names are matched loosely, as UAX #44 (LM3) says: case, spaces, "_" and
/// "-" do not count.
public final class PropertyNames: Sendable {
    let properties: [Int: [String]]
    let values: [Int: [Int: [String]]]
    let propertyByName: [String: Int]
    let valueByName: [Int: [String: Int]]

    @usableFromInline
    package init(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = propertyRootValue(table, locales, kind: kind, name: name)
        var properties: [Int: [String]] = [:], values: [Int: [Int: [String]]] = [:]
        var propertyByName: [String: Int] = [:], valueByName: [Int: [String: Int]] = [:]
        for line in String(decoding: bytes, as: UTF8.self).split(separator: "\n") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            if fields[0] == "P", let number = Int(fields[1]) {
                let names = fields[2].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                properties[number] = names
                for alias in names where !alias.isEmpty { propertyByName[PropertyNames.loose(alias)] = number }
            } else if fields[0] == "V", let number = Int(fields[1]), let value = Int(fields[2]) {
                let names = fields[3].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                values[number, default: [:]][value] = names
                for alias in names where !alias.isEmpty { valueByName[number, default: [:]][PropertyNames.loose(alias)] = value }
            }
        }
        (self.properties, self.values, self.propertyByName, self.valueByName) = (properties, values, propertyByName, valueByName)
    }

    /// UAX44-LM3: without case, spaces, "_", "-" (and an "is" prefix is the caller's business).
    package static func loose(_ name: some StringProtocol) -> String {
        String(String.UnicodeScalarView(name.unicodeScalars.filter { $0 != " " && $0 != "_" && $0 != "-" }.map { scalar in
            scalar.value >= 0x41 && scalar.value <= 0x5A ? Unicode.Scalar(scalar.value + 0x20)! : scalar
        }))
    }

    /// The property of a name ("Alphabetic", "alpha", "gc"); nil for an unknown name.
    public func property(named name: String) -> Property? {
        propertyByName[PropertyNames.loose(name)].map { Property(rawValue: Int32($0))! }
    }

    /// The value of a value name of a property, with ICU4C's numbers ("Lu", "Uppercase_Letter" of the general category:
    /// `GeneralCategory.uppercaseLetter.rawValue`); nil when unknown.
    public func value(named name: String, of property: Property) -> Int? {
        // A binary property's values (Unicode 5.1's aliases, as ICU4C's u_getPropertyValueEnum; found 2026-11-25 by
        // cucdtst.c TestBinaryValues): N, No, F, False and Y, Yes, T, True.
        if property.rawValue < 0x1000 {
            switch PropertyNames.loose(name) {
            case "y", "yes", "t", "true": return 1
            case "n", "no", "f", "false": return 0
            default: return nil
            }
        }
        return valueByName[Int(property.rawValue)]?[PropertyNames.loose(name)]
    }

    /// The names of a property: short name first ("" when it has none), then the long name and the other aliases.
    public func names(of property: Property) -> [String] { properties[Int(property.rawValue)] ?? [] }

    /// The names of a value of a property, short name first.
    public func names(of value: Int, property: Property) -> [String] { values[Int(property.rawValue)]?[value] ?? [] }
}
