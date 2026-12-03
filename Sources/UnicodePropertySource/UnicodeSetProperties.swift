// The sets of the property queries of UnicodeSet's patterns ("[:Lu:]", "\\p{Script=Greek}", "[:age=3.0:]"): ICU4C's
// applyPropertyAlias and applyIntPropertyValue, with the properties of a source. Moved here from UnicodeSets' parser
// (the review of 2026-12-02, overnight T13): the parser reaches them through `UnicodeSetPropertyEvaluator` and a hook
// of the app's data, so that an app whose patterns are all literals does not carry this module.

import Core
import CData
import UnicodeProperties
import UnicodePropertyNames
import UnicodeSets
import CharacterNameRegistry
internal import Synchronization

/// The inversion list of an enumerated property's value, made once (see `PropertySource.values`). Found by the address
/// of the property's data: the library's data stays where it is for the life of the program (the app's data symbols, and
/// TestSupport's LoadedData, which never frees its copies), as every value of the library that points into it assumes,
/// so an address is never another data's (the code review of 2026-11-29 asked).
final class KeptList: Sendable {
    let data: Int, property: Int, value: Int
    let list: [UInt32]
    init(data: Int, property: Int, value: Int, list: [UInt32]) { (self.data, self.property, self.value, self.list) = (data, property, value, list) }
    static let all = Mutex<[KeptList]>([])
}

extension UnicodeSet {
    /// The set of a pattern, with the properties of a source (`PropertySource.all`, or `.shipped`: those that the
    /// data tool gave the app).
    public init(pattern: String, properties: PropertySource) throws {
        try self.init(pattern: pattern, evaluator: properties)
    }
}

/// The hook of the app's data names this when the app links UnicodePropertySource: the property source of the app's
/// data, for `UnicodeSet(pattern:)` with a pattern made at run time.
@_cdecl("icu4s_unicodeset_properties")
public func icu4sUnicodeSetProperties() -> UnsafeRawPointer {
    UnsafeRawPointer(Unmanaged.passUnretained(PropertySource.shipped).toOpaque())
}

extension PropertySource: UnicodeSetPropertyEvaluator {
    @usableFromInline
    package func set(property name: String, value: String?) throws(PropertyQueryError) -> UnicodeSet {
        try propertySet(name, value)
    }

    /// A number as ICU4C reads one in a property query (uprv_strtod): white space before it, none after it.
    static func number(_ text: String) -> Double? {
        Double(String(text.drop { $0 == " " || ("\t"..."\r").contains($0) }))
    }

    /// ICU4C's applyPropertyAlias and applyIntPropertyValue.
    func propertySet(_ name: String, _ value: String?) throws(PropertyQueryError) -> UnicodeSet {
        guard let names = self.names else { throw PropertyQueryError("no names of properties in the data") }
        let generalCategoryMask = Int(Property.generalCategoryMask.rawValue), script = Int(Property.script.rawValue)
        let scriptExtensions = Int(Property.scriptExtensions.rawValue), numericValue = Int(Property.numericValue.rawValue)
        let generalCategory = Int(Property.generalCategory.rawValue), age = Int(Property.age.rawValue)
        // The names data works with properties as Property; this parser with their numbers (ranges of UProperty).
        func valueNumber(_ name: String, of property: Int) -> Int? { names.value(named: name, of: Property(rawValue: Int32(property))!) }
        var property: Int
        var wanted: Int
        if let value {
            guard let p = names.property(named: name).map({ Int($0.rawValue) }) else { throw PropertyQueryError("an unknown property: \(name)") }
            property = p == generalCategory ? generalCategoryMask : p
            switch property {
            case 0..<0x1000:
                // A binary property: yes or no (the names of PropertyNames).
                guard let v = valueNumber(value, of: property) else { throw PropertyQueryError("a value of a binary property: \(value)") }
                wanted = v
            case 0x1000..<0x2000, generalCategoryMask:
                if let v = valueNumber(value, of: property) {
                    wanted = v
                } else if [0x1002, 0x1010, 0x1011].contains(property), let v = PropertySource.number(value), v >= 0, v <= 255, v == v.rounded() {
                    wanted = Int(v)   // a combining class as a number
                } else {
                    throw PropertyQueryError("an unknown value \(value) of \(name)")
                }
            case 0x4005:
                // Name (decision 177): the character of a name or a name alias (ICU4C's getCharacterByName).
                guard let names = installedCharacterNames else { throw PropertyQueryError("no character names: CharacterNames().install() (module UnicodeNames)") }
                guard let c = names.codePoint(value) else { throw PropertyQueryError("an unknown character name: \(value)") }
                return UnicodeSet(c...c)
            case numericValue:
                guard let number = PropertySource.number(value) else { throw PropertyQueryError("a numeric value: \(value)") }
                guard let numbers = self.numericValues else { throw PropertyQueryError("no numeric values in the data") }
                var set = UnicodeSet()
                var start: UInt32? = nil
                for c in UInt32(0)...0x110000 {
                    let inside = c <= 0x10FFFF && numbers.value(c) == number
                    if inside, start == nil { start = c }
                    if !inside, let s = start { set.insert(s...(c - 1)); start = nil }
                }
                return set
            case scriptExtensions:
                guard let v = valueNumber(value, of: script) else { throw PropertyQueryError("an unknown script: \(value)") }
                wanted = v
            case age:
                // Age: the code points assigned in that version or before (ICU4C's versionFilter). The version is read as
                // ICU4C's u_versionFromString: numbers separated by ".", up to the first that is not one ("x" is 0.0).
                guard let ages = self.ages else { throw PropertyQueryError("no ages in the data") }
                var numbers: [Int] = []
                for part in value.split(separator: ".", omittingEmptySubsequences: false) {
                    let digits = part.prefix { $0.isASCII && $0.isNumber }
                    numbers.append(Int(digits) ?? 0)
                    if digits.count != part.count || numbers.count == 4 { break }
                }
                while numbers.count < 4 { numbers.append(0) }
                let version = numbers[0] << 24 | numbers[1] << 16 | numbers[2] << 8 | numbers[3]
                var set = UnicodeSet()
                var start: UInt32? = nil
                for c in UInt32(0)...0x110000 {
                    var inside = false
                    if c <= 0x10FFFF, let age = ages.age(c) { inside = (age.major << 24 | age.minor << 16) <= version }
                    if inside, start == nil { start = c }
                    if !inside, let s = start { set.insert(s...(c - 1)); start = nil }
                }
                return set
            default:
                throw PropertyQueryError("the property \(name) is not built")
            }
        } else {
            // A value of the general category mask, of the script, a binary property, or Any, ASCII, Assigned.
            if let v = valueNumber(name, of: generalCategoryMask) {
                (property, wanted) = (generalCategoryMask, v)
            } else if let v = valueNumber(name, of: script) {
                (property, wanted) = (script, v)
            } else if let p = names.property(named: name).map({ Int($0.rawValue) }), p < 0x1000 {
                (property, wanted) = (p, 1)
            } else {
                switch PropertyNames.loose(name) {
                case "any": return UnicodeSet(0...0x10FFFF)
                case "ascii": return UnicodeSet(0...0x7F)
                case "assigned":
                    var set = try propertySet("gc", "Cn")
                    set.complement()
                    return set
                default: throw PropertyQueryError("an unknown property: \(name)")
                }
            }
        }
        return try values(property, wanted)
    }

    /// The code points whose value of a property is the wanted one.
    func values(_ property: Int, _ wanted: Int) throws(PropertyQueryError) -> UnicodeSet {
        let generalCategoryMask = 0x2000, scriptExtensions = 0x7000
        if property < 0x1000 {
            guard let set = self.set(property) else { throw PropertyQueryError("no data for the property \(property)") }
            var result = UnicodeSet(list: set.ranges.flatMap { [$0.lowerBound, $0.upperBound + 1] })
            for string in set.strings { result.insert(string) }
            if wanted == 0 {
                result.complement()
                result.removeAllStrings()
            }
            return result
        }
        // The list of an enumerated property's value is made once for each data (S2, 2026-11-28: it was made from the
        // property's trie for every pattern, 10× ICU4C, which keeps the set of each property and value after its first
        // use: CharacterProperties). Found by the address of the property's data, the property and the value.
        let data = self.tableAddress(property == generalCategoryMask ? 0x1005 : property == scriptExtensions ? 0x100A : property)
        if let data, let list = KeptList.all.withLock({ $0.first { $0.data == data && $0.property == property && $0.value == wanted }?.list }) {
            return UnicodeSet(list: list)
        }
        guard let list = listOfValue(property, wanted) else {
            throw PropertyQueryError(property == generalCategoryMask ? "no data for the general category"
                        : property == scriptExtensions ? "no data for the script extensions" : "no data for the property \(property)")
        }
        // A bound, for patterns made at run time with many values (a few dozen in the patterns of an app).
        if let data { KeptList.all.withLock { if $0.count < 512 { $0.append(KeptList(data: data, property: property, value: wanted, list: list)) } } }
        return UnicodeSet(list: list)
    }

    /// The inversion list of the code points whose value of an enumerated property is the wanted one (nil: no data).
    func listOfValue(_ property: Int, _ wanted: Int) -> [UInt32]? {
        let generalCategoryMask = 0x2000, scriptExtensions = 0x7000
        let map: CodePointMap
        let test: (Int) -> Bool
        if property == generalCategoryMask {
            guard let m = self.map(0x1005) else { return nil }
            map = m
            test = { wanted & (1 << $0) != 0 }
        } else if property == scriptExtensions {
            guard let m = self.map(0x100A), let extensions = self.scriptExtensions else { return nil }
            var list: [UInt32] = []
            var inside = false
            for c in UInt32(0)...0x110000 {
                var now = false
                if c <= 0x10FFFF {
                    if let scripts = extensions.scriptCodes(c) { now = scripts.contains(wanted) } else { now = m.value(c) == wanted }
                }
                if now != inside {
                    list.append(c)
                    inside = now
                }
            }
            return list
        } else {
            guard let m = self.map(property) else { return nil }
            map = m
            test = { $0 == wanted }
        }
        // By runs of one value (S2, 2026-11-24: a lookup of every code point, 15 ms for a set).
        var list: [UInt32] = []
        var inside = false
        map.forEachRun { first, _, value in
            if test(value) != inside {
                list.append(first)
                inside.toggle()
            }
        }
        if inside { list.append(0x110000) }
        return list
    }
}
