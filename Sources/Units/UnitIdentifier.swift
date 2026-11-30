// The identifier of a unit of measure, as CLDR defines it: "meter", "kilometer-per-hour", "square-centimeter",
// "foot-and-inch". Read, put in order and written as ICU4C does (i18n/measunit_extra.cpp, i18n/measunit_impl.h).
// The simple units ("meter") and the old names of units ("metric-ton") are data of the kind units.

import Core

/// A prefix of a unit: kilo is 10 to the power 3, kibi is 1024 to the power 1.
package struct UnitPrefix: Equatable, Sendable {
    let name: String
    package let base: Int
    package let power: Int

    package static let all: [UnitPrefix] = [
        ("quetta", 30), ("ronna", 27), ("yotta", 24), ("zetta", 21), ("exa", 18), ("peta", 15), ("tera", 12), ("giga", 9), ("mega", 6), ("kilo", 3),
        ("hecto", 2), ("deka", 1), ("deci", -1), ("centi", -2), ("milli", -3), ("micro", -6), ("nano", -9), ("pico", -12), ("femto", -15),
        ("atto", -18), ("zepto", -21), ("yocto", -24), ("ronto", -27), ("quecto", -30),
    ].map { UnitPrefix(name: $0.0, base: 10, power: $0.1) } + [
        ("yobi", 8), ("zebi", 7), ("exbi", 6), ("pebi", 5), ("tebi", 4), ("gibi", 3), ("mebi", 2), ("kibi", 1),
    ].map { UnitPrefix(name: $0.0, base: 1024, power: $0.1) }

    /// The key of its pattern in CLDR: "10p3", "1024p1".
    var patternName: String { "\(base)p\(power)" }
}

/// One simple unit with its prefix and its power: "square-kilometer" is meter, kilo, 2. A unit after "per" has a
/// power below 0.
package struct SingleUnit: Sendable {
    var name = ""
    /// The numbers of its quantity and of the unit itself: they give the order of the parts of a compound unit.
    var quantity = 0
    var index = 0
    package var prefix: UnitPrefix?
    package var dimensionality = 1

    /// SingleUnitImpl::compareTo of ICU4C.
    func compare(_ other: SingleUnit) -> Int {
        if dimensionality < 0 && other.dimensionality > 0 { return 1 }
        if dimensionality > 0 && other.dimensionality < 0 { return -1 }
        if quantity != other.quantity { return quantity < other.quantity ? -1 : 1 }
        if index != other.index { return index < other.index ? -1 : 1 }
        // The larger prefix first. A binary prefix counts as 3 powers of 10 for each power.
        let base = prefix?.base ?? 1, otherBase = other.prefix?.base ?? 1
        let power = (prefix?.power ?? 0) * (base == 1024 ? 3 : 1), otherPower = (other.prefix?.power ?? 0) * (otherBase == 1024 ? 3 : 1)
        if power != otherPower { return power < otherPower ? 1 : -1 }
        if base != otherBase { return base < otherBase ? 1 : -1 }
        return 0
    }

    /// The unit with no power: "kilometer".
    var prefixedName: String { (prefix?.name ?? "") + name }

    /// appendNeutralIdentifier of ICU4C: "square-kilometer". nil for a power above 15.
    var identifier: String? {
        let power = abs(dimensionality)
        switch power {
        case 1: return prefixedName
        case 2: return "square-" + prefixedName
        case 3: return "cubic-" + prefixedName
        case 4...15: return "pow\(power)-" + prefixedName
        default: return nil
        }
    }
}

/// A unit: one simple unit, a compound unit ("meter-per-second"), or a mixed unit ("foot-and-inch").
package struct MeasureUnitImpl: Sendable {
    /// The most dashes in the name of a simple unit or an old name of CLDR ("british-thermal-unit-it",
    /// "meter-per-second-squared"): the parser tries no longer names. MeasureUnitTests reads units.xml and checks it.
    static let dashesInNames = 3

    package var singles: [SingleUnit] = []
    /// The number of "per-100-kilometer". 0: none.
    package var constantDenominator: UInt64 = 0
    package var isMixed = false
    package var isCompound = false

    package init() {}

    /// MeasureUnitImpl::appendSingleUnit of ICU4C: a unit that is already there gets a higher power.
    @discardableResult
    package mutating func append(_ single: SingleUnit) -> Bool {
        if single.dimensionality == 0 { return false }
        if let same = singles.lastIndex(where: { $0.compare(single) == 0 }) {
            singles[same].dimensionality += single.dimensionality
            return false
        }
        singles.append(single)
        if singles.count > 1 && !isMixed { isCompound = true }
        return true
    }

    /// The parts of a compound unit in their one order: by quantity, then by unit; the units after "per" at the end.
    package mutating func normalize() {
        guard isCompound && !isMixed else { return }
        // An insertion sort: the list is short, and the order of ICU4C has no equal parts.
        for index in singles.indices.dropFirst() {
            var place = index
            while place > 0 && singles[place - 1].compare(singles[place]) > 0 {
                singles.swapAt(place - 1, place)
                place -= 1
            }
        }
    }

    /// The identifier in its one form (MeasureUnitImpl::serialize of ICU4C). nil for a unit with a power above 15.
    package func serialized() -> String? {
        var ordered = self
        ordered.normalize()
        var result = "", beforePer = true, constantWritten = false
        for single in ordered.singles {
            var firstAfterPer = false
            if beforePer && single.dimensionality < 0 {
                beforePer = false
                firstAfterPer = true
            }
            if isMixed {
                if !result.isEmpty { result += "-and-" }
            } else if firstAfterPer {
                result += result.isEmpty ? "per-" : "-per-"
                if constantDenominator > 0 {
                    result += MeasureUnitImpl.constantText(constantDenominator) + "-"
                    constantWritten = true
                }
            } else if !result.isEmpty {
                result += "-"
            }
            guard let name = single.identifier else { return nil }
            result += name
        }
        if !constantWritten && constantDenominator > 0 { result += "-per-" + MeasureUnitImpl.constantText(constantDenominator) }
        return result
    }

    /// 1000 is "1000", 1000000 is "1e6".
    static func constantText(_ value: UInt64) -> String {
        let text = String(value)
        if value <= 1000 { return text }
        let zeros = text.utf8.filter { $0 == 48 }.count
        return zeros == text.utf8.count - 1 && text.utf8.first == 49 ? "1e\(zeros)" : text
    }

    /// The units before "per", and the units after it with their powers above 0.
    var numeratorAndDenominator: (numerator: MeasureUnitImpl, denominator: MeasureUnitImpl) {
        var numerator = MeasureUnitImpl(), denominator = MeasureUnitImpl()
        denominator.constantDenominator = constantDenominator
        for var single in singles {
            if single.dimensionality > 0 {
                numerator.append(single)
            } else {
                single.dimensionality = -single.dimensionality
                denominator.append(single)
            }
        }
        return (numerator, denominator)
    }

    /// MeasureUnit::product of ICU4C with the reciprocal of `other`: "meter" and "second" give "meter-per-second".
    /// nil for a mixed unit, or 2 constant denominators.
    func divided(by other: MeasureUnitImpl) -> MeasureUnitImpl? {
        guard !isMixed, !other.isMixed, constantDenominator == 0 || other.constantDenominator == 0 else { return nil }
        var result = self
        for var single in other.singles {
            single.dimensionality = -single.dimensionality
            result.append(single)
        }
        result.constantDenominator = max(constantDenominator, other.constantDenominator)
        if result.singles.count > 1 || (result.singles.first?.dimensionality ?? 1) < 0 || result.constantDenominator != 0 { result.isCompound = true }
        result.normalize()
        return result
    }
}

extension MeasureUnitImpl {
    /// Reads an identifier (the Parser of ICU4C). nil for a text that is no unit identifier.
    package init?(_ identifier: String, data: UnitData) {
        var parser = Parser(source: Array(identifier.utf8), data: data)
        guard !parser.source.isEmpty else { return nil }
        while parser.index < parser.source.count {
            var sawAnd = false
            guard let part = parser.nextSingleUnitOrConstant(&sawAnd) else { return nil }
            switch part {
            case .constant(let value):
                if constantDenominator > 0 { return nil }
                constantDenominator = value
                isCompound = true
            case .unit(let single):
                let added = append(single)
                if sawAnd && !added { return nil }
                if singles.count >= 2 {
                    if singles.count == 2 {
                        isMixed = sawAnd
                        isCompound = !sawAnd
                    } else if isMixed != sawAnd {
                        return nil
                    }
                }
            }
        }
        if singles.isEmpty { return nil }
        normalize()
    }

    private enum Part {
        case unit(SingleUnit)
        case constant(UInt64)
    }

    private enum Token: Sendable {
        case prefix(UnitPrefix)
        case per, times, and
        case initialPer
        case power(Int)
        case simple(name: String, quantity: Int, index: Int)
        case oldName(replacement: String)
        case constant(UInt64)
    }

    /// The prefixes and the fixed tokens of an identifier ("kilo", "-per-", "square-"), their bytes one after the other
    /// (`ends[i]` is where token i's bytes end). Made once; the parser's loop reads only plain numbers.
    private final class FixedTokens: Sendable {
        let bytes: [UInt8], ends: [Int], tokens: [Token]
        init(_ list: [(String, Token)]) {
            var bytes: [UInt8] = [], ends: [Int] = []
            for (text, _) in list {
                bytes += text.utf8
                ends.append(bytes.count)
            }
            (self.bytes, self.ends, tokens) = (bytes, ends, list.map(\.1))
        }
        static let all = FixedTokens(UnitPrefix.all.map { ($0.name, Token.prefix($0)) } + [
            ("-per-", .per), ("-", .times), ("-and-", .and), ("per-", .initialPer), ("square-", .power(2)), ("cubic-", .power(3)),
        ])
    }

    private struct Parser {
        var source: [UInt8]
        let data: UnitData
        var index = 0
        var afterPer = false
        var justSawPer = false

        // The UTF-8 of the text compared in place (S2, 2026-11-25: an array of each of ~50 texts for every token made
        // reading an identifier 15× ICU4C).
        func starts(_ text: String, at start: Int) -> Bool {
            var i = start
            for byte in text.utf8 {
                if i >= source.count || source[i] != byte { return false }
                i += 1
            }
            return true
        }

        /// The longest token at the place (ICU4C has one trie for all tokens). nil: no token.
        mutating func nextToken() -> Token? {
            let start = index
            var best: (length: Int, token: Token)?
            // The prefixes and the fixed tokens whose first byte is the one here (S2, 2026-11-28: all 30 texts were
            // tried at every place).
            if start < source.count {
                let fixed = FixedTokens.all
                var tokenStart = 0, found = -1, foundLength = 0
                for (i, tokenEnd) in fixed.ends.enumerated() {
                    let length = tokenEnd - tokenStart
                    if fixed.bytes[tokenStart] == source[start], length > foundLength, source.count - start >= length {
                        var k = 1
                        while k < length, source[start + k] == fixed.bytes[tokenStart + k] { k += 1 }
                        if k == length { (found, foundLength) = (i, length) }
                    }
                    tokenStart = tokenEnd
                }
                if found >= 0 { best = (foundLength, fixed.tokens[found]) }
            }
            // "pow2-" to "pow15-", read by their digits (not 14 texts made for each token).
            if starts("pow", at: start) {
                var i = start + 3, power = 0
                while i < source.count, i < start + 5, source[i] >= 48, source[i] <= 57 { power = power * 10 + Int(source[i] - 48); i += 1 }
                if i > start + 3, i < source.count, source[i] == 45, (2...15).contains(power), source[start + 3] != 48, i - start + 1 > (best?.length ?? 0) {
                    best = (i - start + 1, .power(power))
                }
            }
            // A simple unit or an old name: the longest text up to a "-" or the end that the data has. The names of CLDR
            // have at most `MeasureUnitImpl.dashesInNames` dashes, so only the ends up to the one after that many are tried
            // (S2, 2026-11-28: every "-" of the rest was tried, two lookups each, 4.6× ICU4C, which has one trie).
            // No name starts with "-" (MeasureUnitTests checks it): at a "-" only the fixed tokens are tried.
            // The ends in a buffer on the stack: at most one for each dash and the end (S2, 2026-11-29: an array for each
            // token).
            best = withUnsafeTemporaryAllocation(of: Int.self, capacity: MeasureUnitImpl.dashesInNames + 2) { ends -> (length: Int, token: Token)? in
                var best = best, count = 0, dashes = 0
                var place = start + 1
                while place < source.count, source[start] != 45, dashes <= MeasureUnitImpl.dashesInNames {
                    if source[place] == 45 { ends[count] = place; count += 1; dashes += 1 }
                    place += 1
                }
                if place == source.count, start < source.count, source[start] != 45, dashes <= MeasureUnitImpl.dashesInNames {
                    ends[count] = source.count
                    count += 1
                }
                var k = count
                while k > 0 {
                    k -= 1
                    let end = ends[k]
                    guard end - start > (best?.length ?? 0) else { continue }
                    let name = source[start..<end]
                    let number = UnitData.number(bytes: name)
                    if let found = data.text(UnitData.key(number, 1, UnitData.simple)), let (quantity, place) = UnitData.simpleFields(found, name: name) {
                        best = (end - start, .simple(name: String(decoding: name, as: UTF8.self), quantity: quantity, index: place))
                        break
                    }
                    if let found = data.text(UnitData.key(number, 1, UnitData.oldName)), let replacement = UnitData.oldNameReplacement(found, name: name) {
                        best = (end - start, .oldName(replacement: replacement))
                        break
                    }
                }
                return best
            }
            if let best {
                index = start + best.length
                return best.token
            }
            // A number: "100", "1e6".
            let end = source[start...].firstIndex(of: 45) ?? source.count
            guard end > start, source[start..<end].allSatisfy({ ($0 >= 48 && $0 <= 57) || $0 == 101 || $0 == 69 || $0 == 46 }),
                  let value = Double(String(decoding: source[start..<end], as: UTF8.self)), value >= 1, value <= 9.2e18,
                  abs(value - Double(UInt64(value))) <= 1e-9 else { return nil }
            index = end
            return .constant(UInt64(value))
        }

        /// The new name takes the place of the old one and of all before it.
        mutating func replace(_ replacement: String) {
            source = Array(replacement.utf8) + source[index...]
            index = 0
        }

        mutating func nextSingleUnitOrConstant(_ sawAnd: inout Bool) -> Part? {
            var single = SingleUnit()
            var state = 0
            let atStart = index == 0
            guard var token = nextToken() else { return nil }
            if case .oldName(let replacement) = token {
                replace(replacement)
                guard let next = nextToken() else { return nil }
                token = next
            }
            justSawPer = false
            if atStart {
                if case .initialPer = token {
                    afterPer = true
                    justSawPer = true
                    single.dimensionality = -1
                    guard let next = nextToken() else { return nil }
                    token = next
                }
            } else {
                switch token {
                case .per:
                    if sawAnd { return nil }
                    afterPer = true
                    justSawPer = true
                    single.dimensionality = -1
                case .times:
                    if afterPer { single.dimensionality = -1 }
                case .and:
                    if afterPer { return nil }
                    sawAnd = true
                default:
                    return nil
                }
                guard let next = nextToken() else { return nil }
                token = next
            }
            if case .constant(let value) = token {
                return justSawPer ? .constant(value) : nil
            }
            while true {
                switch token {
                case .power(let power):
                    if state > 0 { return nil }
                    single.dimensionality *= power
                    state = 1
                case .prefix(let prefix):
                    if state > 1 { return nil }
                    single.prefix = prefix
                    state = 2
                case .simple(let name, let quantity, let place):
                    single.name = name
                    single.quantity = quantity
                    single.index = place
                    return .unit(single)
                case .oldName(let replacement):
                    replace(replacement)
                default:
                    return nil
                }
                guard index < source.count, let next = nextToken() else { return nil }
                token = next
            }
        }
    }
}
