// Numbers written by rules: the numbering systems of ICU4C that have no digits ("hant": 一千二百三十四, "armn":
// ՌՄԼԴ). A port of the part of ICU4C's rule-based number format that these rules use (i18n/rbnf.cpp, nfrs.cpp,
// nfrule.cpp, nfsubs.cpp): rules with a base value and a divisor, the substitutions << >> >>> and =...=, optional
// text in [ ], the rules for negative numbers and for fractions, calls of other rule sets, and a decimal pattern
// ("=#,##0=", "=#,##0.00="). The rules are data (the kind numbers, set 6 of the system; decision 90).
// A product of its own (decision 91): the data of an app that has such a system refers to `icu4s_rule_numbers_format`,
// and the library calls it through `icu4s_rule_numbers_hook`. An app with no such system does not carry this code.

/// Formats a number with the rules of a numbering system (the C function that the library calls through the hook).
/// `rules`: the text of the rules (UTF-8, ends with 0). `symbols`: the decimal separator, the group separator and the
/// minus sign, with a tab between them. Writes the text and a 0 into `out` when it has room; returns the length of
/// the text in bytes, or -1 for rules that cannot be read.
@_cdecl("icu4s_rule_numbers_format")
@_spi(DataHooks) public func icu4sRuleNumbersFormat(_ rules: UnsafePointer<CChar>, _ symbols: UnsafePointer<CChar>, _ value: Double,
                                   _ out: UnsafeMutablePointer<CChar>?, _ capacity: Int32) -> Int32 {
    let parts = String(cString: symbols).split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    let given = RuleNumbers.Symbols(decimal: parts.count > 0 ? parts[0] : ".", group: parts.count > 1 ? parts[1] : ",", minus: parts.count > 2 ? parts[2] : "-")
    guard let engine = RuleNumbers(String(cString: rules), symbols: given) else { return -1 }
    let text = Array(engine.format(value).utf8)
    if let out, Int(capacity) > text.count {
        for (index, byte) in text.enumerated() { out[index] = CChar(bitPattern: byte) }
        out[text.count] = 0
    }
    return Int32(text.count)
}

/// The rules of one numbering system, read from their text.
struct RuleNumbers: Sendable {
    /// The symbols of the locale for a decimal pattern of a rule: the decimal and group separators, the minus sign.
    struct Symbols: Sendable {
        var decimal = ".", group = ",", minus = "-"
        init(decimal: String = ".", group: String = ",", minus: String = "-") {
            (self.decimal, self.group, self.minus) = (decimal, group, minus)
        }
    }

    enum Target: Sendable {
        case own                // the rule set of the rule
        case set(Int)           // another rule set, by its index
        case pattern(String)    // a decimal pattern ("#,##0")
    }

    enum Kind: Sendable { case multiplier, modulus, same, absolute, integral, fraction }

    struct Substitution: Sendable {
        var kind: Kind
        /// Where the text of the substitution goes in the text of the rule, in Unicode scalars.
        var position: Int
        var target: Target
        var divisor: Int64 = 1
        /// ">>>" in a normal rule: the rule before this one, used directly (an index in the rules of the set).
        var ruleBefore: Int?
        /// ">>" and ">>>" in a fraction rule: the digits one by one; ">>" with a space between them.
        var byDigits = false, spaces = true
    }

    enum RuleKind: Sendable { case normal, negative, improperFraction, properFraction, master }

    struct Rule: Sendable {
        var kind = RuleKind.normal
        var base: Int64 = 0
        var radix: Int64 = 10
        var exponent = 0
        var text: [Unicode.Scalar] = []
        var substitutions: [Substitution] = []

        var divisor: Int64 { RuleNumbers.power(radix, exponent) }

        /// NFRule::shouldRollBack: an exact multiple of the divisor takes the rule before, when this rule's base is not one.
        func rollsBack(_ number: Int64) -> Bool {
            guard radix != 0, substitutions.contains(where: { $0.kind == .modulus }) else { return false }
            let divisor = self.divisor
            return divisor != 0 && number % divisor == 0 && base % divisor != 0
        }
    }

    struct RuleSet: Sendable {
        var name: String
        var rules: [Rule] = []
        var negative: Rule?, improperFraction: Rule?, properFraction: Rule?, master: Rule?
    }

    var sets: [RuleSet] = []
    let symbols: Symbols

    /// The rules of a system: rule sets "%name:" each with its rules ("10: ժ[>>];"). The first set is the one that
    /// formats. nil for a text that cannot be read.
    init?(_ text: String, symbols: Symbols = Symbols()) {
        self.symbols = symbols
        // The rule sets, and the text of their rules.
        var bodies: [(String, String)] = []
        var rest = Substring(text)
        while let start = rest.firstIndex(of: "%") {
            rest = rest[start...]
            guard let colon = rest.firstIndex(of: ":") else { return nil }
            let name = String(rest[..<colon])
            rest = rest[rest.index(after: colon)...]
            // The rules end where the next rule set starts: a "%" right after a ";".
            var end = rest.endIndex
            var index = rest.startIndex
            while index < rest.endIndex {
                if rest[index] == ";", rest.index(after: index) < rest.endIndex, rest[rest.index(after: index)] == "%" {
                    end = rest.index(after: index)
                    break
                }
                index = rest.index(after: index)
            }
            bodies.append((name, String(rest[..<end])))
            rest = rest[end...]
        }
        guard !bodies.isEmpty else { return nil }
        let names = bodies.map(\.0)
        for (name, body) in bodies {
            var set = RuleSet(name: name)
            for description in body.split(separator: ";", omittingEmptySubsequences: true) {
                guard RuleNumbers.add(String(description), to: &set, names: names) else { return nil }
            }
            sets.append(set)
        }
    }

    // MARK: Reading the rules

    static func power(_ radix: Int64, _ exponent: Int) -> Int64 {
        var result: Int64 = 1
        for _ in 0..<max(0, exponent) { result = result.multipliedReportingOverflow(by: radix).partialValue }
        return result
    }

    /// NFRule::expectedExponent: the largest power of the radix that is not above the base value.
    static func exponent(_ base: Int64, _ radix: Int64) -> Int {
        guard radix > 1, base >= 1 else { return 0 }
        var exponent = 0, value: Int64 = 1
        while true {
            let (next, overflow) = value.multipliedReportingOverflow(by: radix)
            if overflow || next > base { return exponent }
            value = next
            exponent += 1
        }
    }

    /// One rule ("10: ժ[>>]", "x.x: <<点>>>", "10000/1000: <<千[>>]"), as NFRule::makeRules: a rule with optional text
    /// whose base is a multiple of its divisor is 2 rules, the exact multiple without the text, the rest with it.
    static func add(_ description: String, to set: inout RuleSet, names: [String]) -> Bool {
        guard let colon = description.firstIndex(of: ":") else { return false }
        let head = description[..<colon].trimmingCharacters(in: " ")
        // The text after the colon, without the spaces before it (by Unicode scalars: a space and a combining mark
        // after it are one Character), and without an apostrophe that keeps the spaces after it.
        var scalars = Array(description[description.index(after: colon)...].unicodeScalars)
        while scalars.first == " " { scalars.removeFirst() }
        if scalars.first == "'" { scalars.removeFirst() }
        var rule = Rule()
        switch head {
        case "-x": rule.kind = .negative
        case "x.x": rule.kind = .improperFraction
        case "0.x": rule.kind = .properFraction
        case "x.0": rule.kind = .master
        default:
            let parts = head.split(separator: "/")
            guard let base = Int64(parts[0]) else { return false }
            rule.base = base
            if parts.count > 1 { guard let radix = Int64(parts[1]) else { return false }; rule.radix = radix }
            rule.exponent = exponent(base, rule.radix)
        }
        let predecessor = set.rules.isEmpty ? nil : set.rules.count - 1
        if let open = scalars.firstIndex(of: "["), let close = scalars[open...].firstIndex(of: "]"), rule.kind != .negative, rule.kind != .properFraction {
            let without = Array(scalars[..<open]) + Array(scalars[(close + 1)...])
            let with = Array(scalars[..<open]) + Array(scalars[(open + 1)..<close]) + Array(scalars[(close + 1)...])
            if rule.kind == .normal, rule.divisor != 0, rule.base % rule.divisor == 0 {
                var exact = rule
                guard extract(without, into: &exact, names: names, predecessor: predecessor) else { return false }
                set.rules.append(exact)
                rule.base += 1
            }
            guard extract(with, into: &rule, names: names, predecessor: predecessor) else { return false }
        } else {
            guard extract(scalars, into: &rule, names: names, predecessor: predecessor) else { return false }
        }
        switch rule.kind {
        case .normal: set.rules.append(rule)
        case .negative: set.negative = rule
        case .improperFraction: set.improperFraction = rule
        case .properFraction: set.properFraction = rule
        case .master: set.master = rule
        }
        return true
    }

    /// NFRule::extractSubstitutions: at most 2 substitutions, each taken out of the text.
    static func extract(_ given: [Unicode.Scalar], into rule: inout Rule, names: [String], predecessor: Int?) -> Bool {
        var text = given
        rule.substitutions = []
        for _ in 0..<2 {
            // The first place where a substitution starts (NFRule's RULE_PREFIXES).
            var start: Int?
            for index in text.indices.dropLast() {
                let (a, b) = (text[index], text[index + 1])
                if (a == "<" || a == ">") && (b == a || b == "%" || b == "#" || b == "0") || a == "=" && (b == "%" || b == "#" || b == "0") {
                    start = index
                    break
                }
            }
            guard let start else { break }
            let mark = text[start]
            var end: Int
            if mark == ">", start + 2 < text.count, text[start + 1] == ">", text[start + 2] == ">" {
                end = start + 2
            } else {
                guard let found = text[(start + 1)...].firstIndex(of: mark) else { return false }
                end = found
                if mark == "<", end + 1 < text.count, text[end + 1] == "<" { end += 1 }
            }
            let token = String(String.UnicodeScalarView(text[start...end]))
            let inner = String(token.dropFirst().dropLast())
            var target = Target.own
            if inner.hasPrefix("%") {
                guard let index = names.firstIndex(of: inner) else { return false }
                target = .set(index)
            } else if inner.hasPrefix("#") || inner.hasPrefix("0") {
                target = .pattern(inner)
            }
            var substitution = Substitution(kind: .same, position: start, target: target)
            switch (mark, rule.kind) {
            case ("<", .negative): return false
            case ("<", .improperFraction), ("<", .properFraction), ("<", .master): substitution.kind = .integral
            case ("<", _): substitution.kind = .multiplier; substitution.divisor = rule.divisor
            case (">", .negative): substitution.kind = .absolute
            case (">", .improperFraction), (">", .properFraction), (">", .master):
                substitution.kind = .fraction
                if token == ">>" || token == ">>>" { substitution.byDigits = true; substitution.spaces = token == ">>" }
            case (">", _):
                substitution.kind = .modulus
                substitution.divisor = rule.divisor
                if token == ">>>" { substitution.ruleBefore = predecessor }
            default: substitution.kind = .same
            }
            if substitution.divisor == 0 { return false }
            text.removeSubrange(start...end)
            rule.substitutions.append(substitution)
        }
        rule.text = text
        rule.substitutions.sort { $0.position < $1.position }
        return true
    }

    // MARK: Formatting

    /// A whole number in the first rule set.
    func format(_ number: Int64) -> String { format(number, set: 0, depth: 0) }

    /// A number in the first rule set; a fraction with the fraction rule ("x.x").
    func format(_ number: Double) -> String {
        guard number.isFinite else { return number.isNaN ? "NaN" : (number < 0 ? symbols.minus : "") + "∞" }
        return format(number, set: 0, depth: 0)
    }

    func format(_ number: Int64, set index: Int, depth: Int) -> String {
        // A rule set with no rule for the number writes nothing, as in ICU4C.
        guard depth < 64, let rule = normalRule(number, sets[index]) else { return "" }
        return apply(rule, set: index, int: number, depth: depth)
    }

    func format(_ number: Double, set index: Int, depth: Int) -> String {
        let set = sets[index]
        guard depth < 64 else { return String(number) }
        // NFRuleSet::findDoubleRule.
        if number < 0, let negative = set.negative { return apply(negative, set: index, double: number, depth: depth) }
        if number != number.rounded(.down) {
            if number < 1, let proper = set.properFraction { return apply(proper, set: index, double: number, depth: depth) }
            if let improper = set.improperFraction { return apply(improper, set: index, double: number, depth: depth) }
        }
        if let master = set.master { return apply(master, set: index, double: number, depth: depth) }
        // The rule of the whole number (util64_fromDouble of ICU4C: at most 2^54 - 1); the substitutions get the
        // number itself.
        guard let rule = normalRule(RuleNumbers.whole(number + 0.5), set) else { return "" }
        return apply(rule, set: index, double: number, depth: depth)
    }

    /// NFRuleSet::findNormalRule: the rule with the largest base that is not above the number.
    func normalRule(_ given: Int64, _ set: RuleSet) -> Rule? {
        if given < 0 {
            if let negative = set.negative { return negative }
        }
        let number = given < 0 ? -given : given
        var low = 0, high = set.rules.count
        while low < high {
            let middle = (low + high) / 2
            if set.rules[middle].base == number { return set.rules[middle] }
            if set.rules[middle].base > number { high = middle } else { low = middle + 1 }
        }
        guard high > 0 else { return nil }
        let rule = set.rules[high - 1]
        if rule.rollsBack(number) { return high > 1 ? set.rules[high - 2] : nil }
        return rule
    }

    /// NFRule::doFormat for a whole number.
    func apply(_ rule: Rule, set index: Int, int number: Int64, depth: Int) -> String {
        assemble(rule) { substitution in
            switch substitution.kind {
            case .multiplier: return self.write(number / substitution.divisor, substitution.target, set: index, depth: depth)
            case .modulus:
                let rest = number % substitution.divisor
                if let before = substitution.ruleBefore { return self.apply(self.sets[index].rules[before], set: index, int: rest, depth: depth + 1) }
                return self.write(rest, substitution.target, set: index, depth: depth)
            case .absolute: return self.write(number < 0 ? -number : number, substitution.target, set: index, depth: depth)
            case .same, .integral: return self.write(number, substitution.target, set: index, depth: depth)
            case .fraction: return ""
            }
        }
    }

    /// NFRule::doFormat for a number that may have a fraction.
    func apply(_ rule: Rule, set index: Int, double number: Double, depth: Int) -> String {
        assemble(rule) { substitution in
            switch substitution.kind {
            case .multiplier:
                let divisor = Double(substitution.divisor)
                let value = substitution.target.isPattern ? number / divisor : (number / divisor).rounded(.down)
                return self.write(value, substitution.target, set: index, depth: depth)
            case .modulus:
                let value = number.truncatingRemainder(dividingBy: Double(substitution.divisor))
                if let before = substitution.ruleBefore { return self.apply(self.sets[index].rules[before], set: index, double: value, depth: depth + 1) }
                return self.write(value, substitution.target, set: index, depth: depth)
            case .absolute: return self.write(abs(number), substitution.target, set: index, depth: depth)
            case .same: return self.write(number, substitution.target, set: index, depth: depth)
            case .integral: return self.write(number.rounded(.down), substitution.target, set: index, depth: depth)
            case .fraction:
                guard substitution.byDigits else { return self.write(number - number.rounded(.down), substitution.target, set: index, depth: depth) }
                // FractionalPartSubstitution: the digits after the decimal point of the number, one by one.
                let digits = RuleNumbers.fractionDigits(number)
                let target = substitution.target.setIndex ?? index
                if digits.isEmpty { return self.format(Int64(0), set: target, depth: depth + 1) }
                return digits.map { self.format(Int64($0), set: target, depth: depth + 1) }.joined(separator: substitution.spaces ? " " : "")
            }
        }
    }

    /// The text of a rule with the text of each substitution at its place.
    func assemble(_ rule: Rule, _ value: (Substitution) -> String) -> String {
        var out = String.UnicodeScalarView()
        var from = 0
        for substitution in rule.substitutions {
            out.append(contentsOf: rule.text[from..<substitution.position])
            out.append(contentsOf: value(substitution).unicodeScalars)
            from = substitution.position
        }
        out.append(contentsOf: rule.text[from...])
        return String(out)
    }

    func write(_ number: Int64, _ target: Target, set index: Int, depth: Int) -> String {
        switch target {
        case .own: return format(number, set: index, depth: depth + 1)
        case .set(let other): return format(number, set: other, depth: depth + 1)
        case .pattern(let pattern): return decimal(Double(number), pattern)
        }
    }

    func write(_ number: Double, _ target: Target, set index: Int, depth: Int) -> String {
        // NFSubstitution::doSubstitution(double): a whole number takes the rules for whole numbers.
        if case .pattern(let pattern) = target { return decimal(number, pattern) }
        let set = target.setIndex ?? index
        // A whole number takes the rules for whole numbers, at most 2^54 - 1 (util64_fromDouble of ICU4C).
        if number == number.rounded(.down) { return format(RuleNumbers.whole(number), set: set, depth: depth + 1) }
        return format(number, set: set, depth: depth + 1)
    }

    /// util64_fromDouble of ICU4C: the whole part of a number, within ±(2^54 - 1).
    static func whole(_ number: Double) -> Int64 {
        let largest = 18_014_398_509_481_983.0
        let clamped = Swift.min(Swift.max(number, -largest), largest)
        return clamped < 0 ? -Int64((-clamped).rounded(.down)) : Int64(clamped.rounded(.down))
    }

    /// The digits after the decimal point of the shortest decimal form of a number, rounded to 20 digits.
    static func fractionDigits(_ number: Double) -> [Int] {
        var text = "\(abs(number))"
        var exponent = 0
        if let e = text.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            exponent = Int(text[text.index(after: e)...]) ?? 0
            text = String(text[..<e])
        }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let whole = Array(parts[0]), fraction = parts.count > 1 ? Array(parts[1]) : []
        var digits = whole + fraction
        var point = whole.count + exponent
        if point < 0 { digits = Array(repeating: "0", count: -point) + digits; point = 0 }
        var after = point < digits.count ? Array(digits[point...]) : []
        while after.last == "0" { after.removeLast() }
        return after.prefix(20).compactMap { $0.wholeNumberValue }
    }

    /// A number in a decimal pattern of a rule: "#,##0", "#,##,##0" (another size for the groups after the first),
    /// "#,##0.00" (2 fraction digits, rounded half even). Latin digits, the separators of the locale.
    func decimal(_ number: Double, _ pattern: String) -> String {
        let parts = pattern.split(separator: ".", omittingEmptySubsequences: false)
        let fractionDigits = parts.count > 1 ? parts[1].count : 0
        let groups = parts[0].split(separator: ",").map(\.count)
        let primary = groups.count > 1 ? groups[groups.count - 1] : 0
        let secondary = groups.count > 2 ? groups[groups.count - 2] : primary
        var digits = RuleNumbers.scaledDigits(number, fraction: fractionDigits)
        if digits.count <= fractionDigits { digits = String(repeating: "0", count: fractionDigits - digits.count + 1) + digits }
        let integer = Array(digits.dropLast(fractionDigits)), fraction = String(digits.suffix(fractionDigits))
        var out = ""
        for (index, digit) in integer.enumerated() {
            let left = integer.count - index
            if index > 0, primary > 0 {
                if left == primary || (left > primary && (left - primary) % secondary == 0) { out += symbols.group }
            }
            out.append(digit)
        }
        if fractionDigits > 0 { out += symbols.decimal + fraction }
        return (number < 0 ? symbols.minus : "") + out
    }

    /// The digits of |number| × 10^fraction, rounded half to even, as ICU4C's DecimalFormat rounds: on the shortest
    /// decimal digits that give the Double back, not in binary (found 2026-11-25 by the rule number monkey with another
    /// seed: 65538.275 is "65,538.28", 39.005 is "39.00"; and above 2^53 "…712,830" for 147453316292712832, not "…832").
    static func scaledDigits(_ number: Double, fraction: Int) -> String {
        let value = abs(number)
        guard value.isFinite, value > 0 else { return "0" }
        var text = "\(value)"
        var exponent = 0
        if let e = text.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            exponent = Int(text[text.index(after: e)...]) ?? 0
            text = String(text[..<e])
        }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        var digits = Array((String(parts[0]) + (parts.count > 1 ? String(parts[1]) : "")).utf8)
        // The number of digits before the point of the scaled value.
        let point = parts[0].count + exponent + fraction
        guard point >= 0 else { return "0" }
        if digits.count < point { digits += Array(repeating: UInt8(ascii: "0"), count: point - digits.count) }
        var kept = Array(digits[..<point])
        let rest = digits[point...]
        // Half to even: up when the rest is above a half, or a half exactly and the last kept digit is odd.
        if let first = rest.first, first >= UInt8(ascii: "5") {
            let above = first > UInt8(ascii: "5") || rest.dropFirst().contains { $0 != UInt8(ascii: "0") }
            let odd = (kept.last.map { ($0 - UInt8(ascii: "0")) % 2 == 1 }) ?? false
            if above || odd {
                var index = kept.count - 1
                while index >= 0 && kept[index] == UInt8(ascii: "9") { kept[index] = UInt8(ascii: "0"); index -= 1 }
                if index >= 0 { kept[index] += 1 } else { kept.insert(UInt8(ascii: "1"), at: 0) }
            }
        }
        let result = String(decoding: kept.drop { $0 == UInt8(ascii: "0") }, as: UTF8.self)
        return result.isEmpty ? "0" : result
    }
}

extension RuleNumbers.Target {
    var isPattern: Bool { if case .pattern = self { return true } else { return false } }
    var setIndex: Int? { if case .set(let index) = self { return index } else { return nil } }
}

private extension Substring {
    func trimmingCharacters(in set: Character) -> String {
        var text = self
        while text.first == set { text = text.dropFirst() }
        while text.last == set { text = text.dropLast() }
        return String(text)
    }
}
