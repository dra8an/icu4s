// The plural rules of a locale: which form of a word goes with a number ("1 day", "2 days";
// "1st", "2nd", "3rd"). The kind "plurals" (see DataBuild/kind_plurals.py).
// The rules are read and applied as ICU4C does it (i18n/plurrule.cpp). A module of its own (decision 123): a formatter
// that chooses no text by the plural form of a number does not carry the rules.

import CData
import Core
import PluralDigits

extension PluralRules: @unchecked @retroactive Sendable {}

/// Which plural rules: for counts, or for places in an order.
public enum PluralType: Int, Sendable {
    /// For a count: "1 day", "2 days".
    case cardinal = 0
    /// For a place in an order: "1st", "2nd".
    case ordinal = 1
}

extension PluralOperands {
    package init(_ value: Int) {
        self = Array(String(value.magnitude).utf8).map { $0 - 48 }.withUnsafeBufferPointer { PluralOperands(digits: $0, scale: 0, visibleFraction: 0) }
    }

    /// A number in decimal notation, with the digits after the decimal point as they are written: "1.50" has 2.
    /// nil when the text is not a number.
    package init?(decimal text: String) {
        var bytes = Array(text.utf8)
        if bytes.first == UInt8(ascii: "-") || bytes.first == UInt8(ascii: "+") { bytes.removeFirst() }
        var digits: [UInt8] = [], fraction = 0, seenPoint = false, exponent = 0, index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte >= 48 && byte <= 57 {
                digits.append(byte - 48)
                if seenPoint { fraction += 1 }
            } else if byte == UInt8(ascii: "."), !seenPoint {
                seenPoint = true
            } else if byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E") {
                guard let value = Int(String(decoding: bytes[(index + 1)...], as: UTF8.self)) else { return nil }
                exponent = value
                break
            } else {
                return nil
            }
            index += 1
        }
        guard !digits.isEmpty else { return nil }
        let scale = exponent - fraction
        // No zeros at the start; the zeros at the end stay in `visibleFraction` only.
        var significant = Array(digits.drop { $0 == 0 })
        var shift = 0
        while let last = significant.last, last == 0 { significant.removeLast(); shift += 1 }
        self = significant.withUnsafeBufferPointer { PluralOperands(digits: $0, scale: scale + shift, visibleFraction: max(0, -scale)) }
    }

    /// A Double, with its shortest digits and no zeros at the end.
    package init(_ value: Double) {
        if value.isNaN || value.isInfinite {
            self.init(digits: UnsafeBufferPointer(start: nil, count: 0), scale: 0, visibleFraction: 0)
            n = value.magnitude
        } else {
            self.init(decimal: "\(value.magnitude)")!
            v = w
            f = t
        }
    }
}

/// The rules of one locale for one type, ready to apply.
package struct CompiledPluralRules: Sendable {
    struct Relation: Sendable {
        var operand: UInt8 = UInt8(ascii: "n")
        var modulus: Double?
        var negated = false
        var integerOnly = true
        var ranges: [(low: Double, high: Double)] = []
    }

    /// For each category with a rule: conditions joined by "or", each of them relations joined by "and". In the order
    /// ICU4C tries them, by the names of the categories ("few", "many", "one", ...: its resource tables sort their keys),
    /// which decides where two rules overlap: French 1E-7 (i = 0, e = -7) is "many" (e != 0..5) before "one" (i = 0,1).
    let rules: [(category: PluralCategory, conditions: [[Relation]])]
    /// The categories in the order of the rules' text (CLDR's), with "other".
    package let categories: [PluralCategory]

    /// "one:i = 1 and v = 0;few:n % 10 = 2..4". A rule that the reader cannot read never applies.
    package init(_ text: String) {
        var rules: [(PluralCategory, [[Relation]])] = []
        for part in text.split(separator: ";") {
            let pair = part.split(separator: ":", maxSplits: 1)
            guard pair.count == 2, let category = PluralCategory(rawValue: String(pair[0])) else { continue }
            var conditions: [[Relation]] = []
            var readable = true
            // The words of the rule: "or" between the conditions, "and" between the relations of a condition.
            let words = pair[1].split(separator: " ").map(String.init)
            for condition in words.split(separator: "or", omittingEmptySubsequences: false) {
                var relations: [Relation] = []
                for relation in condition.split(separator: "and", omittingEmptySubsequences: false) {
                    guard let parsed = CompiledPluralRules.relation(Array(relation)) else { readable = false; break }
                    relations.append(parsed)
                }
                conditions.append(relations)
            }
            if readable { rules.append((category, conditions)) }
        }
        self.categories = rules.map(\.0) + [.other]
        // By a fixed list of the names in order, not a sort (a sort brings its generic code into every app: +7 KB).
        var ordered: [(PluralCategory, [[Relation]])] = []
        for category in [PluralCategory.few, .many, .one, .other, .two, .zero] {
            for rule in rules where rule.0 == category { ordered.append(rule) }
        }
        self.rules = ordered
    }

    /// "n % 100 != 11..14,20": the operand, a modulus, the relation, the values and ranges.
    private static func relation(_ tokens: [String]) -> Relation? {
        var tokens = tokens[...]
        guard let operand = tokens.popFirst(), operand.utf8.count == 1, "nifvwtec".utf8.contains(operand.utf8.first!) else { return nil }
        var result = Relation(operand: operand.utf8.first!)
        if tokens.first == "%" || tokens.first == "mod" {
            tokens.removeFirst()
            guard let value = tokens.popFirst().flatMap(Double.init) else { return nil }
            result.modulus = value
        }
        guard var word = tokens.popFirst() else { return nil }
        if word == "is" || word == "not" {
            // "is", "is not", "not in", "not within": the older words of CLDR.
            if word == "is", tokens.first == "not" { tokens.removeFirst(); result.negated = true }
            if word == "not" {
                result.negated = true
                guard let next = tokens.popFirst() else { return nil }
                word = next
            }
        }
        switch word {
        case "=", "in", "is": break
        case "!=": result.negated = true
        case "within": result.integerOnly = false
        default: return nil
        }
        guard tokens.count == 1, let list = tokens.first else { return nil }
        for range in list.split(separator: ",") {
            // "3", or "3..10": a "." alone is a part of a number ("0.5").
            var ends = [String(range)]
            let bytes = Array(range.utf8)
            if let at = bytes.indices.dropLast().first(where: { bytes[$0] == 46 && bytes[$0 + 1] == 46 }) {
                ends = [String(decoding: bytes[..<at], as: UTF8.self), String(decoding: bytes[(at + 2)...], as: UTF8.self)]
            }
            guard let low = Double(ends[0]), let high = Double(ends[ends.count - 1]) else { return nil }
            result.ranges.append((low, high))
        }
        return result.ranges.isEmpty ? nil : result
    }


    package func category(_ operands: PluralOperands) -> PluralCategory {
        for (category, conditions) in rules {
            for relations in conditions where relations.allSatisfy({ CompiledPluralRules.holds($0, operands) }) {
                return category
            }
        }
        return .other
    }

    private static func holds(_ relation: Relation, _ operands: PluralOperands) -> Bool {
        var value: Double
        switch relation.operand {
        case UInt8(ascii: "i"): value = Double(operands.i)
        case UInt8(ascii: "f"): value = Double(operands.f)
        case UInt8(ascii: "t"): value = Double(operands.t)
        case UInt8(ascii: "v"): value = Double(operands.v)
        case UInt8(ascii: "w"): value = Double(operands.w)
        case UInt8(ascii: "e"), UInt8(ascii: "c"): value = Double(operands.e)
        default: value = operands.n
        }
        var result = false
        if !(relation.integerOnly && value != value.rounded(.down)) {
            if let modulus = relation.modulus { value = value.truncatingRemainder(dividingBy: modulus) }
            result = relation.ranges.contains { $0.low <= value && value <= $0.high }
        }
        return relation.negated ? !result : result
    }
}

/// The plural rules of one locale.
public struct PluralRuleSet: Sendable {
    package let rules: CompiledPluralRules
    /// The locale that the caller asked for, in canonical form.
    package let requestedLocale: String
    /// True when the data has the rules that the full data has for the locale.
    package let isComplete: Bool

    /// The categories that the locale has, "other" last.
    public var categories: [PluralCategory] { rules.categories }

    /// The plural category of a whole number.
    public func category(for value: Int) -> PluralCategory { rules.category(PluralOperands(value)) }

    /// A Double has no zeros at its end: 1.0 is as 1. For "1.0" as it is written, see `category(forDecimal:)`.
    public func category(for value: Double) -> PluralCategory { rules.category(PluralOperands(value)) }

    /// A number as it is written: "1.0" is not as "1" in English ("1.0 days"). nil when the text is not a number.
    public func category(forDecimal text: String) -> PluralCategory? { PluralOperands(decimal: text).map(rules.category) }
}

extension PluralRules {
    /// The rules of a locale that the code names.
    @usableFromInline
    package func rules(_ type: PluralType = .cardinal, in locale: LocaleIdentifier) -> PluralRuleSet {
        resolve(type, String(cString: locale.identifier))
    }

    /// The rules of a locale that is known only at run time.
    @usableFromInline
    package func rules(_ type: PluralType = .cardinal, inLocaleIdentifier identifier: String) -> PluralRuleSet {
        resolve(type, identifier)
    }

    func resolve(_ type: PluralType, _ locale: String) -> PluralRuleSet {
        let table = TableReader(table: self.table, locales: self.locales, kind: 7, name: "plurals")
        let place = LocaleStart(table: table, kind: "plurals", identifier: locale)
        let text = table.find(from: place.start, key: type.rawValue).map { table.string($0.reference) } ?? ""
        return PluralRuleSet(rules: CompiledPluralRules(text), requestedLocale: place.requested, isComplete: place.isComplete)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's types are
// `package`, the initializers are the API).
extension PluralRuleSet {
    /// The plural rules of a locale that the code names (`.ru`): the data tool gives the app that locale's rules.
    @_alwaysEmitIntoClient
    public init(_ type: PluralType = .cardinal, locale: LocaleIdentifier) {
        self = PluralRules.table.rules(type, in: locale)
    }

    /// The plural rules of a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(_ type: PluralType = .cardinal, locale: String) {
        self = PluralRules.table.rules(type, inLocaleIdentifier: locale)
    }
}
