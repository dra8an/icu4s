// Numbers written by rules: the numbering systems of ICU4C that have no digits ("hant": 一千二百三十四, "armn":
// ՌՄԼԴ). A port of the part of ICU4C's rule-based number format that these rules use (i18n/rbnf.cpp, nfrs.cpp,
// nfrule.cpp, nfsubs.cpp): rules with a base value and a divisor, the substitutions << >> >>> and =...=, optional
// text in [ ], the rules for negative numbers and for fractions, calls of other rule sets, and a decimal pattern
// ("=#,##0=", "=#,##0.00="). The rules are data (the kind numbers, set 6 of the system; decision 90).
// A product of its own (decision 91): the data of an app that has such a system refers to `icu4s_rule_numbers_format`,
// and the library calls it through `icu4s_rule_numbers_hook`. An app with no such system does not carry this code.

internal import Synchronization
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Formats a number with the rules of a numbering system (the C function that the library calls through the hook).
/// `rules`: the text of the rules (UTF-8, ends with 0). `symbols`: the decimal separator, the group separator and the
/// minus sign, with a tab between them. Writes the text and a 0 into `out` when it has room, else only a 0 (an empty
/// text); returns the length of the text in bytes, or -1 for rules that cannot be read.

@_cdecl("icu4s_rule_numbers_format")
@_spi(DataHooks) public func icu4sRuleNumbersFormat(_ rules: UnsafePointer<CChar>, _ symbols: UnsafePointer<CChar>, _ value: Double,
                                   _ out: UnsafeMutablePointer<CChar>?, _ capacity: Int32) -> Int32 {
    guard let engine = PreparedRuleNumbers.engine(rules, symbols) else { return -1 }
    // The UTF-8 of the scalars, written straight into `out` (and counted past its end).
    var count = 0
    for scalar in engine.scalars(value) {
        for byte in UTF8.encode(scalar)! {
            if let out, count + 1 < Int(capacity) { out[count] = CChar(bitPattern: byte) }
            count += 1
        }
    }
    // The text and its 0; when they do not fit, an empty text instead of its first bytes (the code review of
    // 2026-11-29: a C caller could read a text cut short, with no 0).
    if let out, capacity > 0 { out[count < Int(capacity) ? count : 0] = 0 }
    return Int32(count)
}

/// The engines of the rules that have been read, kept for the life of the process (a few: one for each numbering system
/// and set of symbols an app uses). Reading the rules was 90% of the time of a number (S2, 2026-11-28: zh-u-nu-hant
/// was 127× ICU4C, which keeps its RuleBasedNumberFormat in the formatter). Found by the bytes of the rules and the
/// symbols, as the hook gets them.
enum PreparedRuleNumbers {
    final class Entry: Sendable {
        let rules: [UInt8], symbols: [UInt8]
        let engine: RuleNumbers?
        init(rules: [UInt8], symbols: [UInt8], engine: RuleNumbers?) { (self.rules, self.symbols, self.engine) = (rules, symbols, engine) }
    }

    static let entries = Mutex<[Entry]>([])

    /// The bytes of a C string, without its 0.
    static func bytes(_ text: UnsafePointer<CChar>) -> UnsafeBufferPointer<UInt8> {
        UnsafeBufferPointer(start: UnsafeRawPointer(text).assumingMemoryBound(to: UInt8.self), count: strlen(text))
    }

    /// Whether the bytes are the same (memcmp: the rules are a few KB, compared for every number).
    static func same(_ kept: [UInt8], _ given: UnsafeBufferPointer<UInt8>) -> Bool {
        kept.count == given.count && kept.withUnsafeBufferPointer { memcmp($0.baseAddress!, given.baseAddress!, given.count) == 0 }
    }

    /// The engine of the rules with the symbols (nil for rules that cannot be read), read once.
    static func engine(_ rules: UnsafePointer<CChar>, _ symbols: UnsafePointer<CChar>) -> RuleNumbers? {
        let rulesBytes = bytes(rules), symbolsBytes = bytes(symbols)
        if let entry = entries.withLock({ list in list.first { same($0.rules, rulesBytes) && same($0.symbols, symbolsBytes) } }) {
            return entry.engine
        }
        let parts = String(decoding: symbolsBytes, as: UTF8.self).split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        let given = RuleNumbers.Symbols(decimal: parts.count > 0 ? parts[0] : ".", group: parts.count > 1 ? parts[1] : ",", minus: parts.count > 2 ? parts[2] : "-")
        let entry = Entry(rules: Array(rulesBytes), symbols: Array(symbolsBytes), engine: RuleNumbers(String(decoding: rulesBytes, as: UTF8.self), symbols: given))
        // A bound on the list, for rules that an app makes by itself (never more than a few in the data).
        entries.withLock { list in if list.count < 32 { list.append(entry) } }
        return entry.engine
    }
}

/// The rules of one numbering system, read from their text.
/// The rules of a numbering system, read once (made by `PreparedRuleNumbers`, kept for the process): a final class
/// with only constants, as the project's rule for read-only state (S2, 2026-11-28: as a struct, each engine, rule set and
/// rule that was read was copied, with its arrays retained).
package final class RuleNumbers: Sendable {
    /// The symbols of the locale for a decimal pattern of a rule: the decimal and group separators, the minus sign.
    package final class Symbols: Sendable {
        let decimal: String, group: String, minus: String
        /// The digits 0 to 9 of the locale's numbering system for the decimal patterns of rules; empty: ASCII.
        let digits: [Unicode.Scalar]
        package init(decimal: String = ".", group: String = ",", minus: String = "-", digits: [Unicode.Scalar] = []) {
            (self.decimal, self.group, self.minus) = (decimal, group, minus)
            self.digits = digits.count == 10 ? digits : []
        }
    }

    enum Target: Sendable {
        case own                // the rule set of the rule
        case set(Int)           // another rule set, by its index
        case pattern(DecimalPattern)    // a decimal pattern ("#,##0")
    }

    /// A decimal pattern of a rule, read when the rules are read: "#,##0", "#,##,##0" (another size for the groups
    /// after the first), "#,##0.00" (2 fraction digits).
    struct DecimalPattern: Sendable {
        /// The most fraction digits, and the fewest ("#,##0.0#": 2 and 1; a "#" digit is left out when it is 0).
        var fractionDigits = 0, minimumFractionDigits = 0, primary = 0, secondary = 0
        /// "#,##0.": the decimal separator is written even with no fraction digits (DecimalFormat's
        /// decimalSeparatorAlwaysShown).
        var alwaysPoint = false
        init(_ pattern: String) {
            let parts = pattern.split(separator: ".", omittingEmptySubsequences: false)
            fractionDigits = parts.count > 1 ? parts[1].count : 0
            minimumFractionDigits = parts.count > 1 ? parts[1].filter { $0 == "0" }.count : 0
            alwaysPoint = parts.count > 1 && parts[1].isEmpty
            let groups = parts[0].split(separator: ",").map(\.count)
            primary = groups.count > 1 ? groups[groups.count - 1] : 0
            secondary = groups.count > 2 ? groups[groups.count - 2] : primary
        }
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
        /// "<%name<<" in a fraction rule set (NumeratorSubstitution's withZeros): the zeros after the decimal point
        /// before the numerator are written as words too.
        var withZeros = false
    }

    enum RuleKind: Sendable { case normal, negative, improperFraction, properFraction, master, infinity, notANumber }

    /// A plural text of a rule ("$(cardinal,one{tysiąc}few{tysiące}other{tysięcy})$"): where it is in the rule's text
    /// (the scalars from `start` to `end`, "$(" to ")$"), the kind of plural rules, and the text of each form
    /// (NFRule's rulePatternFormat, a PluralFormat).
    struct Plural: Sendable {
        var start: Int, end: Int
        var ordinal: Bool
        var forms: [(keyword: String, text: [Unicode.Scalar])]
    }

    /// A rule while the rules are read.
    struct RuleDraft {
        var kind = RuleKind.normal
        var base: Int64 = 0
        var radix: Int64 = 10
        var exponent = 0
        var text: [Unicode.Scalar] = []
        var substitutions: [Substitution] = []
        var plural: Plural?
        /// A fraction rule with "," as its decimal point ("x,x"): for the locales with a decimal comma.
        var comma = false

        var divisor: Int64 { RuleNumbers.power(radix, exponent) }
    }

    /// A rule set while the rules are read (a class: a struct of this many arrays and optionals had 6 KB of copy code).
    final class RuleSetDraft {
        let name: String
        init(name: String) { self.name = name }
        var rules: [RuleDraft] = []
        var negative: RuleDraft?, improperFraction: RuleDraft?, properFraction: RuleDraft?, master: RuleDraft?
        var infinity: RuleDraft?, notANumber: RuleDraft?
        /// The fraction rules with "," ("x,x", "0,x", "x,0"), used when the decimal separator is ",".
        var commaImproper: RuleDraft?, commaProper: RuleDraft?, commaMaster: RuleDraft?
    }

    /// A rule, read.
    final class Rule: Sendable {
        let kind: RuleKind, base: Int64, radix: Int64, exponent: Int, divisor: Int64
        let text: [Unicode.Scalar]
        let substitutions: [Substitution]
        let plural: Plural?

        init(_ draft: RuleDraft) {
            (kind, base, radix, exponent, divisor) = (draft.kind, draft.base, draft.radix, draft.exponent, draft.divisor)
            (text, substitutions, plural) = (draft.text, draft.substitutions, draft.plural)
        }

        /// NFRule::shouldRollBack: an exact multiple of the divisor takes the rule before, when this rule's base is not one.
        func rollsBack(_ number: Int64) -> Bool {
            guard radix != 0, substitutions.contains(where: { $0.kind == .modulus }) else { return false }
            return divisor != 0 && number % divisor == 0 && base % divisor != 0
        }
    }

    /// A rule set, read.
    package final class RuleSet: Sendable {
        package let name: String
        /// A fraction rule set: a fraction substitution (">%%spellout-fraction>") names it; its rule is the one whose
        /// base fits the fraction best and its "<<" is the numerator (NFRuleSet::makeIntoFractionRuleSet).
        let isFraction: Bool
        let rules: [Rule]
        let negative: Rule?, improperFraction: Rule?, properFraction: Rule?, master: Rule?
        let infinity: Rule?, notANumber: Rule?
        /// The bases of `rules`, in their order, for the search of a number's rule.
        let bases: [Int64]

        /// The fraction rules for a decimal point ("." or ","): of that point, else of the other (NFRuleSet keeps the
        /// rule of the symbols' decimal point).
        init(_ draft: RuleSetDraft, comma: Bool, isFraction: Bool) {
            (name, rules, self.isFraction) = (draft.name, draft.rules.map(Rule.init), isFraction)
            bases = draft.rules.map(\.base)
            negative = draft.negative.map(Rule.init)
            improperFraction = ((comma ? draft.commaImproper : nil) ?? draft.improperFraction ?? draft.commaImproper).map(Rule.init)
            properFraction = ((comma ? draft.commaProper : nil) ?? draft.properFraction ?? draft.commaProper).map(Rule.init)
            master = ((comma ? draft.commaMaster : nil) ?? draft.master ?? draft.commaMaster).map(Rule.init)
            (infinity, notANumber) = (draft.infinity.map(Rule.init), draft.notANumber.map(Rule.init))
        }
    }

    package let sets: [RuleSet]
    let symbols: Symbols
    /// The plural keyword of a number for the plural texts of the rules ("one", "few", "other"), cardinal or ordinal,
    /// from the locale's plural rules; nil: "other" (the numbering systems have no plural texts).
    let pluralKeyword: (@Sendable (_ ordinal: Bool, _ value: Int) -> String)?

    /// The rules of a system: rule sets "%name:" each with its rules ("10: ժ[>>];"). The first set is the one that
    /// formats. nil for a text that cannot be read.
    /// `failure`: told the rule set and the rule that could not be read, or a description of what is wrong.
    package init?(_ text: String, symbols: Symbols = Symbols(), pluralKeyword: (@Sendable (Bool, Int) -> String)? = nil,
                  failure: ((String) -> Void)? = nil) {
        self.symbols = symbols
        self.pluralKeyword = pluralKeyword
        // The rule sets, and the text of their rules. Rules that do not start with a set's name are the one set
        // "%default" (RuleBasedNumberFormat::init).
        var bodies: [(String, String)] = []
        var rest = Substring(RuleNumbers.stripWhitespace(text))
        if let first = rest.first, first != "%" {
            bodies.append(("%default", String(rest)))
            rest = rest[rest.endIndex...]
        }
        while let start = rest.firstIndex(of: "%") {
            rest = rest[start...]
            guard let colon = rest.firstIndex(of: ":") else { failure?("a rule set's name without \":\""); return nil }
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
        guard !bodies.isEmpty else { failure?("no rule set (a name such as \"%spellout:\")"); return nil }
        let names = bodies.map(\.0)
        var drafts: [RuleSetDraft] = []
        for (name, body) in bodies {
            var set = RuleSetDraft(name: name)
            for description in body.split(separator: ";", omittingEmptySubsequences: true) {
                guard RuleNumbers.add(String(description), to: &set, names: names) else {
                    failure?(name + ": " + String(description))
                    return nil
                }
            }
            drafts.append(set)
        }
        let comma = symbols.decimal == ","
        var isFraction = [Bool](repeating: false, count: drafts.count)

        for draft in drafts {
            for rule in draft.rules + [draft.improperFraction, draft.properFraction, draft.master, draft.commaImproper,
                                       draft.commaProper, draft.commaMaster].compactMap({ $0 }) {
                for substitution in rule.substitutions where substitution.kind == .fraction && !substitution.byDigits {
                    if case .set(let index) = substitution.target { isFraction[index] = true }
                }
            }
        }
        // NFRuleSet::parseRules: a rule without a base (or with 0) takes the one after the rule before it (the same in a
        // fraction set); bases out of order are an error.
        for (index, draft) in drafts.enumerated() {
            var next: Int64 = 0
            for i in draft.rules.indices {
                if draft.rules[i].base == 0 {
                    draft.rules[i].base = next
                    draft.rules[i].exponent = RuleNumbers.exponent(next, draft.rules[i].radix)
                    let divisor = draft.rules[i].divisor
                    for k in draft.rules[i].substitutions.indices where draft.rules[i].substitutions[k].kind == .multiplier
                        || draft.rules[i].substitutions[k].kind == .modulus {
                        draft.rules[i].substitutions[k].divisor = divisor
                    }
                } else if draft.rules[i].base < next {
                    failure?(draft.name + ": the rule of " + String(draft.rules[i].base) + " is after a larger one")
                    return nil
                }
                next = draft.rules[i].base
                if !isFraction[index] {
                    guard next < Int64.max else { failure?(draft.name + ": a base too large"); return nil }
                    next += 1
                }
            }
        }
        sets = drafts.indices.map { RuleSet(drafts[$0], comma: comma, isFraction: isFraction[$0]) }
    }

    // MARK: Reading the rules

    /// RuleBasedNumberFormat::stripWhitespace: the pattern white space and empty rules at the start of the text and
    /// after each ";" taken out (so that ";\n%name:" starts a rule set, and an indented rule reads as one that is not).
    static func stripWhitespace(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        var out = String.UnicodeScalarView()
        var i = 0
        while i < scalars.count {
            while i < scalars.count, scalars[i].properties.isPatternWhitespace || scalars[i] == ";" { i += 1 }
            while i < scalars.count {
                out.append(scalars[i])
                i += 1
                if scalars[i - 1] == ";" { break }
            }
        }
        return String(out)
    }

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
    static func add(_ description: String, to set: inout RuleSetDraft, names: [String]) -> Bool {
        // A rule without ":" has no base: the base after the rule before it (NFRule::parseRuleDescriptor; see init).
        let colon = description.firstIndex(of: ":") ?? description.startIndex
        let head = colon == description.startIndex ? "0" : description[..<colon].trimmingCharacters(in: " ")
        // The text after the colon, without the spaces before it (by Unicode scalars: a space and a combining mark
        // after it are one Character), and without an apostrophe that keeps the spaces after it.
        var scalars = Array(description[(colon == description.startIndex && description.first != ":" ? colon : description.index(after: colon))...].unicodeScalars)
        while let first = scalars.first, first.properties.isPatternWhitespace { scalars.removeFirst() }
        if scalars.first == "'" { scalars.removeFirst() }
        var rule = RuleDraft()
        // NFRule::parseRuleDescriptor: a base (its digits may have "," "." and spaces between them), "/radix", and ">"
        // marks that lower the exponent; "-x"; "0?x", "x?x", "x?0" with the decimal point "?"; "Inf", "NaN"; anything
        // else is a rule without a base.
        let h = Array(head.unicodeScalars)
        if let first = h.first, first.properties.numericType == .decimal, first.value < 0x80, h.last != "x" {
            var value: Int64 = 0, radix: Int64 = 10, i = 0, sawRadix = false, lower = 0
            func digits() -> Bool {
                var number: Int64 = 0
                while i < h.count, h[i] != "/", h[i] != ">" {
                    let c = h[i]
                    if c >= "0" && c <= "9" {
                        let (times, o1) = number.multipliedReportingOverflow(by: 10)
                        let (sum, o2) = times.addingReportingOverflow(Int64(c.value - 0x30))
                        guard !o1, !o2 else { return false }
                        number = sum
                    } else if !(c.properties.isPatternWhitespace || c == "," || c == ".") {
                        return false
                    }
                    i += 1
                }
                if sawRadix { radix = number } else { value = number }
                return true
            }
            guard digits() else { return false }
            if i < h.count, h[i] == "/" { i += 1; sawRadix = true; guard digits(), radix != 0 else { return false } }
            while i < h.count { guard h[i] == ">" else { return false }; lower += 1; i += 1 }
            (rule.base, rule.radix) = (value, radix)
            rule.exponent = exponent(value, radix)
            guard lower <= rule.exponent else { return false }
            rule.exponent -= lower
        } else if head.hasPrefix("-x") {
            rule.kind = .negative
        } else if h.count == 3, h[0] == "0", h[2] == "x" {
            (rule.kind, rule.comma) = (.properFraction, h[1] == ",")
        } else if h.count == 3, h[0] == "x", h[2] == "x" {
            (rule.kind, rule.comma) = (.improperFraction, h[1] == ",")
        } else if h.count == 3, h[0] == "x", h[2] == "0" {
            (rule.kind, rule.comma) = (.master, h[1] == ",")
        } else if head == "NaN" {
            rule.kind = .notANumber
        } else if head == "Inf" {
            rule.kind = .infinity
        }
        let predecessor = set.rules.isEmpty ? nil : set.rules.count - 1
        if let open = scalars.firstIndex(of: "["), let close = scalars[open...].firstIndex(of: "]"), rule.kind != .negative, rule.kind != .properFraction {
            // "[a|b]": a in the rule with the text, b in the rule of the exact multiple (NFRule::makeRules, orElseOp).
            let bar = scalars[open..<close].firstIndex(of: "|")
            let without = Array(scalars[..<open]) + (bar.map { Array(scalars[($0 + 1)..<close]) } ?? []) + Array(scalars[(close + 1)...])
            let with = Array(scalars[..<open]) + Array(scalars[(open + 1)..<(bar ?? close)]) + Array(scalars[(close + 1)...])
            if rule.kind == .normal, rule.base > 0, rule.divisor != 0, rule.base % rule.divisor == 0 {
                var exact = rule
                guard extract(without, into: &exact, names: names, predecessor: predecessor) else { return false }
                set.rules.append(exact)
                guard rule.base < Int64.max else { return false }
                rule.base += 1
            } else if rule.kind == .improperFraction || rule.kind == .master {
                // "x.x: [a ]b" is also the proper fraction rule "0.x: b"; "x.0: [a ]b" is the improper fraction rule
                // "x.x: a b" and the master rule "x.0: b".
                var other = rule
                if rule.kind == .improperFraction { other.kind = .properFraction } else { rule.kind = .improperFraction }
                guard extract(without, into: &other, names: names, predecessor: predecessor) else { return false }
                register(other, in: &set)
            }
            guard extract(with, into: &rule, names: names, predecessor: predecessor) else { return false }
        } else {
            guard extract(scalars, into: &rule, names: names, predecessor: predecessor) else { return false }
        }
        register(rule, in: &set)
        return true
    }

    /// A rule in its place in its set: a normal rule in the list, a special rule in its slot.
    static func register(_ rule: RuleDraft, in set: inout RuleSetDraft) {
        switch rule.kind {
        case .normal: set.rules.append(rule)
        case .negative: set.negative = rule
        case .improperFraction: if rule.comma { set.commaImproper = rule } else { set.improperFraction = rule }
        case .properFraction: if rule.comma { set.commaProper = rule } else { set.properFraction = rule }
        case .master: if rule.comma { set.commaMaster = rule } else { set.master = rule }
        case .infinity: set.infinity = rule
        case .notANumber: set.notANumber = rule
        }
    }

    /// NFRule::extractSubstitutions: at most 2 substitutions, each taken out of the text.
    static func extract(_ given: [Unicode.Scalar], into rule: inout RuleDraft, names: [String], predecessor: Int?) -> Bool {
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
            // "<%name<<" (NFRule's special case; NumeratorSubstitution's fixdesc takes one "<" away).
            let numeratorWithZeros = mark == "<" && token.count > 3 && token.hasSuffix("<<")
            let inner = String(numeratorWithZeros ? token.dropFirst().dropLast(2) : token.dropFirst().dropLast())
            var target = Target.own
            if inner.hasPrefix("%") {
                guard let index = names.firstIndex(of: inner) else { return false }
                target = .set(index)
            } else if inner.hasPrefix("#") || inner.hasPrefix("0") {
                target = .pattern(DecimalPattern(inner))
            }
            var substitution = Substitution(kind: .same, position: start, target: target)
            substitution.withZeros = numeratorWithZeros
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
        // A substitution taken out before another that came earlier in the text can point past the end (malformed rules
        // such as "=0/0:=#,##0.#="); ICU4C's insert clamps the position to the text, as here.
        for i in rule.substitutions.indices { rule.substitutions[i].position = min(rule.substitutions[i].position, text.count) }
        rule.substitutions.sort { $0.position < $1.position }
        // A plural text, "$(cardinal,one{...}other{...})$" (NFRule::extractSubstitutions, then createPluralFormat).
        if let start = (0..<max(0, text.count - 1)).first(where: { text[$0] == "$" && text[$0 + 1] == "(" }) {
            guard let end = (start + 2..<max(start + 2, text.count - 1)).first(where: { text[$0] == ")" && text[$0 + 1] == "$" }),
                  let comma = text[(start + 2)..<end].firstIndex(of: ",") else { return false }
            let type = String(String.UnicodeScalarView(text[(start + 2)..<comma]))
            guard type.hasPrefix("cardinal") || type.hasPrefix("ordinal") else { return false }
            var forms: [(keyword: String, text: [Unicode.Scalar])] = []
            var at = comma + 1
            while at < end {
                while at < end && text[at] == " " { at += 1 }
                guard at < end else { break }
                guard let open = text[at..<end].firstIndex(of: "{") else { return false }
                // The text of a form, with its braces nested ("{...}").
                var depth = 0, close = open
                for i in open..<end {
                    if text[i] == "{" { depth += 1 } else if text[i] == "}" { depth -= 1; if depth == 0 { close = i; break } }
                }
                guard depth == 0, close > open else { return false }
                let keyword = String(String.UnicodeScalarView(text[at..<open].filter { $0 != " " }))
                forms.append((keyword, Array(text[(open + 1)..<close])))
                at = close + 1
            }
            guard forms.contains(where: { $0.keyword == "other" }) else { return false }
            rule.plural = Plural(start: start, end: end + 2, ordinal: type.hasPrefix("ordinal"), forms: forms)
        }
        return true
    }

    // MARK: Formatting

    /// The most rules that one number may apply (a guard for the caller's rules: a rule that calls its own set twice
    /// would apply 2^64 rules within ICU4C's depth limit of 64). CLDR's rules take fewer than 100.
    static let stepLimit = 20_000


    /// A number in a rule set: a whole number below 2^63 by the rules of whole numbers, else as a Double.
    package func text(_ number: Int64, set index: Int) -> String {
        // ICU4C's RuleBasedNumberFormat cannot negate the smallest Int64 and writes it with the locale's decimal format
        // instead; here: the minus sign and the digits in groups of 3 with the group separator.
        if number == .min {
            var out: [Unicode.Scalar] = []
            place(Array("9223372036854775808".utf8), negative: true, DecimalPattern("#,##0"), into: &out)
            return RuleNumbers.string(out)
        }
        var out: [Unicode.Scalar] = []
        out.reserveCapacity(64)
        var budget = RuleNumbers.stepLimit
        format(number, set: index, depth: 0, budget: &budget, into: &out)
        return RuleNumbers.string(out)
    }

    package func text(_ number: Double, set index: Int) -> String {
        RuleNumbers.string(scalars(number, set: index))
    }

    /// A String of Unicode scalars, its UTF-8 written straight into the String's storage (T23: the standard library's
    /// String(String.UnicodeScalarView(_:)) took an unspecialized path with an allocation for each scalar, 78% of the
    /// time of a spelled-out number).
    static func string(_ scalars: [Unicode.Scalar]) -> String {
        var count = 0
        for scalar in scalars {
            let v = scalar.value
            count += v < 0x80 ? 1 : v < 0x800 ? 2 : v < 0x10000 ? 3 : 4
        }
        return String(unsafeUninitializedCapacity: count) { buffer in
            var i = 0
            for scalar in scalars {
                let v = scalar.value
                if v < 0x80 {
                    buffer[i] = UInt8(v); i += 1
                } else if v < 0x800 {
                    buffer[i] = UInt8(0xC0 | v >> 6); buffer[i + 1] = UInt8(0x80 | v & 0x3F); i += 2
                } else if v < 0x10000 {
                    buffer[i] = UInt8(0xE0 | v >> 12); buffer[i + 1] = UInt8(0x80 | v >> 6 & 0x3F)
                    buffer[i + 2] = UInt8(0x80 | v & 0x3F); i += 3
                } else {
                    buffer[i] = UInt8(0xF0 | v >> 18); buffer[i + 1] = UInt8(0x80 | v >> 12 & 0x3F)
                    buffer[i + 2] = UInt8(0x80 | v >> 6 & 0x3F); buffer[i + 3] = UInt8(0x80 | v & 0x3F); i += 4
                }
            }
            return i
        }
    }

    /// A whole number in the first rule set.
    func format(_ number: Int64) -> String {
        var out: [Unicode.Scalar] = []
        var budget = RuleNumbers.stepLimit
        format(number, set: 0, depth: 0, budget: &budget, into: &out)
        return RuleNumbers.string(out)
    }

    /// A number in the first rule set; a fraction with the fraction rule ("x.x").
    func format(_ number: Double) -> String {
        RuleNumbers.string(scalars(number))
    }

    /// The text of a number as Unicode scalars (what `format` writes).
    func scalars(_ number: Double, set index: Int = 0) -> [Unicode.Scalar] {
        var out: [Unicode.Scalar] = []
        out.reserveCapacity(32)
        var budget = RuleNumbers.stepLimit
        format(number, set: index, depth: 0, budget: &budget, into: &out)
        return out
    }

    // The steps below append to one array of scalars, as ICU4C's rules write into one UnicodeString (S2, 2026-11-28:
    // each step made a String of its own, and the allocations were most of the time of a number; a slice of a rule's
    // text is copied into the array, where a String took it scalar by scalar).

    func format(_ number: Int64, set index: Int, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        // A rule set with no rule for the number writes nothing, as in ICU4C. Past the budget of steps nothing more.
        budget -= 1
        guard depth < 64, budget > 0, let rule = normalRule(number, sets[index]) else { return }
        apply(rule, set: index, int: number, depth: depth, budget: &budget, into: &out)
    }

    func format(_ number: Double, set index: Int, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        let set = sets[index]
        budget -= 1
        guard budget > 0 else { return }
        guard depth < 64 else { out.append(contentsOf: String(number).unicodeScalars); return }
        if set.isFraction, let rule = fractionRule(number, set) { return apply(rule, set: index, double: number, depth: depth, budget: &budget, into: &out) }
        // NFRuleSet::findDoubleRule: NaN, a negative number, an infinity (the rule of the set, else the symbol).
        if number.isNaN {
            if let rule = set.notANumber { return apply(rule, set: index, double: number, depth: depth, budget: &budget, into: &out) }
            return out.append(contentsOf: "NaN".unicodeScalars)
        }
        if number < 0, let negative = set.negative { return apply(negative, set: index, double: number, depth: depth, budget: &budget, into: &out) }
        // Without a rule for negative numbers, the rule is chosen as for the positive number (the rule then gets the
        // number itself).
        let magnitude = abs(number)
        if magnitude.isInfinite {
            if let rule = set.infinity { return apply(rule, set: index, double: number, depth: depth, budget: &budget, into: &out) }
            return out.append("∞")
        }
        if magnitude != magnitude.rounded(.down) {
            if magnitude < 1, let proper = set.properFraction { return apply(proper, set: index, double: number, depth: depth, budget: &budget, into: &out) }
            if let improper = set.improperFraction { return apply(improper, set: index, double: number, depth: depth, budget: &budget, into: &out) }
        }
        if let master = set.master { return apply(master, set: index, double: number, depth: depth, budget: &budget, into: &out) }
        // The rule of the whole number (util64_fromDouble of ICU4C: at most 2^54 - 1); the substitutions get the
        // number itself.
        guard let rule = normalRule(RuleNumbers.whole(magnitude + 0.5), set) else { return }
        apply(rule, set: index, double: number, depth: depth, budget: &budget, into: &out)
    }

    /// NFRuleSet::findFractionRuleSetRule: the rule whose base makes the fraction closest to a whole number (by their
    /// least common multiple); of 2 rules with the same base, the second for a numerator other than 1.
    func fractionRule(_ number: Double, _ set: RuleSet) -> Rule? {
        guard let first = set.rules.first else { return nil }
        func gcd(_ a: Int64, _ b: Int64) -> Int64 { b == 0 ? a : gcd(b, a % b) }
        var lcm = first.base
        for rule in set.rules.dropFirst() where rule.base > 0 {
            let divisor = gcd(lcm, rule.base)
            lcm = divisor == 0 ? lcm : (lcm / divisor).multipliedReportingOverflow(by: rule.base).partialValue
        }
        guard lcm > 0 else { return nil }
        let numerator = RuleNumbers.whole(number * Double(lcm) + 0.5)
        var difference = Int64.max, winner = 0
        for (i, rule) in set.rules.enumerated() {
            var temp = numerator.multipliedReportingOverflow(by: rule.base).partialValue % lcm
            if lcm - temp < temp { temp = lcm - temp }
            if temp < difference {
                (difference, winner) = (temp, i)
                if difference == 0 { break }
            }
        }
        if winner + 1 < set.rules.count, set.rules[winner + 1].base == set.rules[winner].base {
            let n = Double(set.rules[winner].base) * number
            if n < 0.5 || n >= 2 { winner += 1 }
        }
        return set.rules[winner]
    }

    /// NFRuleSet::findNormalRule: the rule with the largest base that is not above the number.
    func normalRule(_ given: Int64, _ set: RuleSet) -> Rule? {
        if set.isFraction { return fractionRule(Double(given), set) }
        if given < 0 {
            if let negative = set.negative { return negative }
        }
        // A set with no rules for whole numbers: its "x.0" rule.
        if set.rules.isEmpty { return set.master }
        let number = given < 0 ? -given : given
        // The search runs over the bases, a plain array (T23: through the rules' references it was 18% of the time).
        let bases = set.bases
        var low = 0, high = bases.count
        while low < high {
            let middle = (low + high) / 2
            if bases[middle] == number { return set.rules[middle] }
            if bases[middle] > number { high = middle } else { low = middle + 1 }
        }
        guard high > 0 else { return nil }
        let rule = set.rules[high - 1]
        if rule.rollsBack(number) { return high > 1 ? set.rules[high - 2] : nil }
        return rule
    }

    /// NFRule::doFormat for a whole number.
    func apply(_ rule: Rule, set index: Int, int number: Int64, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        let pluralValue = rule.plural == nil ? 0 : Int(truncatingIfNeeded: Int32(truncatingIfNeeded: number / RuleNumbers.power(rule.radix, rule.exponent)))
        assemble(rule, pluralValue: pluralValue, into: &out) { substitution, out in
            switch substitution.kind {
            case .multiplier: self.write(number / substitution.divisor, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .modulus:
                let rest = number % substitution.divisor
                if let before = substitution.ruleBefore { return self.apply(self.sets[index].rules[before], set: index, int: rest, depth: depth + 1, budget: &budget, into: &out) }
                self.write(rest, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .absolute:
                // ICU4C compares the number before its absolute value with 2^53 - 1: a negative number goes to a
                // pattern as a Double.
                if case .pattern(let pattern) = substitution.target { return self.decimal(Double(number).magnitude, pattern, into: &out) }
                self.write(number < 0 ? -number : number, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .same, .integral: self.write(number, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .fraction: break
            }
        }
    }

    /// NFRule::doFormat for a number that may have a fraction.
    func apply(_ rule: Rule, set index: Int, double number: Double, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        var pluralValue = 0
        if rule.plural != nil {
            let power = Double(RuleNumbers.power(rule.radix, rule.exponent))
            let value = 0 <= number && number < 1 ? (number * power).rounded() : number / power
            pluralValue = value.isFinite && abs(value) < 2_147_483_648 ? Int(value) : 0
        }
        assemble(rule, pluralValue: pluralValue, into: &out) { substitution, out in
            switch substitution.kind {
            case .multiplier where self.sets[index].isFraction:
                // NumeratorSubstitution: the fraction times the rule's base, with its zeros first for "<<".
                let value = (number * Double(rule.base)).rounded()
                let whole = RuleNumbers.whole(value)
                let target = substitution.target.setIndex ?? 0
                if substitution.withZeros, !substitution.target.isPattern {
                    // ICU4C loops forever on a numerator of 0 (it multiplies 0 by 10); here no zeros are written.
                    var n = whole
                    while n > 0 {
                        n = n.multipliedReportingOverflow(by: 10).partialValue
                        guard n < rule.base else { break }
                        self.format(Int64(0), set: target, depth: depth + 1, budget: &budget, into: &out)
                        out.append(" ")
                    }
                }
                if case .pattern(let pattern) = substitution.target { return self.decimal(value, pattern, into: &out) }
                if value == Double(whole) { return self.format(whole, set: target, depth: depth + 1, budget: &budget, into: &out) }
                self.format(value, set: target, depth: depth + 1, budget: &budget, into: &out)
            case .multiplier:
                let divisor = Double(substitution.divisor)
                let value = substitution.target.isPattern ? number / divisor : (number / divisor).rounded(.down)
                self.write(value, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .modulus:
                let value = number.truncatingRemainder(dividingBy: Double(substitution.divisor))
                if let before = substitution.ruleBefore { return self.apply(self.sets[index].rules[before], set: index, double: value, depth: depth + 1, budget: &budget, into: &out) }
                self.write(value, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .absolute: self.write(abs(number), substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .same: self.write(number, substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .integral: self.write(number.rounded(.down), substitution.target, set: index, depth: depth, budget: &budget, into: &out)
            case .fraction:
                guard substitution.byDigits else { return self.write(number - number.rounded(.down), substitution.target, set: index, depth: depth, budget: &budget, into: &out) }
                // FractionalPartSubstitution: the digits after the decimal point of the number, one by one.
                let digits = RuleNumbers.fractionDigits(number)
                let target = substitution.target.setIndex ?? index
                if digits.isEmpty { return self.format(Int64(0), set: target, depth: depth + 1, budget: &budget, into: &out) }
                for (i, digit) in digits.enumerated() {
                    if i > 0 && substitution.spaces { out.append(" ") }
                    self.format(Int64(digit), set: target, depth: depth + 1, budget: &budget, into: &out)
                }
            }
        }
    }

    /// The text of a rule with the text of each substitution at its place, and its plural text in the form of
    /// `pluralValue` (NFRule::doFormat: a substitution after the plural text moves with it).
    func assemble(_ rule: Rule, pluralValue: Int = 0, into out: inout [Unicode.Scalar],
                  _ value: (Substitution, inout [Unicode.Scalar]) -> Void) {
        guard let plural = rule.plural else {
            var from = 0
            for substitution in rule.substitutions {
                out.append(contentsOf: rule.text[from..<substitution.position])
                value(substitution, &out)
                from = substitution.position
            }
            out.append(contentsOf: rule.text[from...])
            return
        }
        let keyword = pluralKeyword?(plural.ordinal, pluralValue) ?? "other"
        let form = plural.forms.first(where: { $0.keyword == "=" + String(pluralValue) })?.text
            ?? plural.forms.first(where: { $0.keyword == keyword })?.text ?? plural.forms.first(where: { $0.keyword == "other" })!.text
        let text = Array(rule.text[..<plural.start]) + form + Array(rule.text[plural.end...])
        let shift = form.count - (plural.end - plural.start)
        var from = 0
        for substitution in rule.substitutions {
            // A position inside the plural text (malformed rules) goes after its form; positions stay in order.
            var position = substitution.position > plural.start ? Swift.max(substitution.position + shift, plural.start + form.count) : substitution.position
            position = Swift.min(Swift.max(position, from), text.count)
            out.append(contentsOf: text[from..<position])
            value(substitution, &out)
            from = position
        }
        out.append(contentsOf: text[from...])
    }

    func write(_ number: Int64, _ target: Target, set index: Int, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        switch target {
        case .own: format(number, set: index, depth: depth + 1, budget: &budget, into: &out)
        case .set(let other): format(number, set: other, depth: depth + 1, budget: &budget, into: &out)
        case .pattern(let pattern):
            // NFSubstitution::doSubstitution(int64_t): a number up to 2^53 - 1 (negative numbers too) as a Double, a
            // larger one with its exact digits.
            if number <= 9_007_199_254_740_991 { return decimal(Double(number), pattern, into: &out) }
            var digits = Array(String(number.magnitude).utf8)
            if pattern.fractionDigits > 0 { digits += Array(repeating: UInt8(ascii: "0"), count: pattern.fractionDigits) }
            place(digits, negative: number < 0, pattern, into: &out)
        }
    }

    func write(_ number: Double, _ target: Target, set index: Int, depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        // NFSubstitution::doSubstitution(double): a whole number takes the rules for whole numbers.
        if case .pattern(let pattern) = target { return decimal(number, pattern, into: &out) }
        let set = target.setIndex ?? index
        // A whole number takes the rules for whole numbers, at most 2^54 - 1 (util64_fromDouble of ICU4C).
        if number.isFinite, number == number.rounded(.down) { return format(RuleNumbers.whole(number), set: set, depth: depth + 1, budget: &budget, into: &out) }
        format(number, set: set, depth: depth + 1, budget: &budget, into: &out)
    }

    /// util64_fromDouble of ICU4C: the whole part of a number, within ±(2^54 - 1).
    static func whole(_ number: Double) -> Int64 {
        let largest = 18_014_398_509_481_983.0
        guard !number.isNaN else { return 0 }
        let clamped = Swift.min(Swift.max(number, -largest), largest)
        return clamped < 0 ? -Int64((-clamped).rounded(.down)) : Int64(clamped.rounded(.down))
    }

    /// The digits after the decimal point of the shortest decimal form of a number, rounded to 20 digits.
    static func fractionDigits(_ number: Double) -> [Int] {
        // On the UTF-8 of the shortest form ("1234.5", "1e-05", "1.5e+20"), not its Characters (S2, 2026-11-28: a
        // Character's digit value is a Unicode property lookup, a third of the time of a number of zh-hant).
        let text = Array("\(abs(number))".utf8)
        var end = text.count, exponent = 0
        if let e = text.firstIndex(where: { $0 == UInt8(ascii: "e") || $0 == UInt8(ascii: "E") }) {
            exponent = Int(String(decoding: text[(e + 1)...], as: UTF8.self)) ?? 0
            end = e
        }
        let dot = text[..<end].firstIndex(of: UInt8(ascii: "."))
        let wholeCount = dot ?? end
        var digits = Array(text[..<wholeCount])
        if let dot { digits += text[(dot + 1)..<end] }
        var point = wholeCount + exponent
        if point < 0 { digits = Array(repeating: UInt8(ascii: "0"), count: -point) + digits; point = 0 }
        var after = point < digits.count ? Array(digits[point...]) : []
        while after.last == UInt8(ascii: "0") { after.removeLast() }
        return after.prefix(20).compactMap { $0 >= 0x30 && $0 <= 0x39 ? Int($0 - 0x30) : nil }
    }

    /// A number in a decimal pattern of a rule (rounded half even to its fraction digits). Latin digits, the
    /// separators of the locale.
    func decimal(_ number: Double, _ pattern: DecimalPattern, into out: inout [Unicode.Scalar]) {
        let fractionDigits = pattern.fractionDigits, primary = pattern.primary, secondary = pattern.secondary
        // A whole number below 2^53 with no fraction digits: its digits as they are (the shortest form of the Double is
        // the number itself); else the decimal digits of the Double, rounded.
        var digits: [UInt8]
        if fractionDigits == 0, number == number.rounded(.down), abs(number) < 9_007_199_254_740_992 {
            digits = Array(String(Int64(abs(number))).utf8)
        } else {
            digits = RuleNumbers.scaledDigits(number, fraction: fractionDigits)
        }
        place(digits, negative: number < 0, pattern, into: &out)
    }

    /// The digits of a number times 10^fractionDigits in a decimal pattern: the sign, the groups, the fraction
    /// without the zeros at its end that the pattern may leave out.
    func place(_ given: [UInt8], negative: Bool, _ pattern: DecimalPattern, into out: inout [Unicode.Scalar]) {
        let fractionDigits = pattern.fractionDigits, primary = pattern.primary, secondary = pattern.secondary
        var digits = given
        if digits.count <= fractionDigits { digits = Array(repeating: UInt8(ascii: "0"), count: fractionDigits - digits.count + 1) + digits }
        if negative { out.append(contentsOf: symbols.minus.unicodeScalars) }
        let integerCount = digits.count - fractionDigits
        var end = digits.count
        while end > integerCount + pattern.minimumFractionDigits && digits[end - 1] == UInt8(ascii: "0") { end -= 1 }
        for index in 0..<integerCount {
            let left = integerCount - index
            if index > 0, primary > 0 {
                if left == primary || (left > primary && (left - primary) % secondary == 0) { out.append(contentsOf: symbols.group.unicodeScalars) }
            }
            out.append(digit(digits[index]))
        }
        if end > integerCount || pattern.alwaysPoint {
            out.append(contentsOf: symbols.decimal.unicodeScalars)
            for index in integerCount..<end { out.append(digit(digits[index])) }
        }
    }

    /// An ASCII digit in the digits of the symbols.
    func digit(_ ascii: UInt8) -> Unicode.Scalar {
        symbols.digits.isEmpty ? Unicode.Scalar(ascii) : symbols.digits[Int(ascii - UInt8(ascii: "0"))]
    }

    /// The digits of |number| × 10^fraction, rounded half to even, as ICU4C's DecimalFormat rounds: on the shortest
    /// decimal digits that give the Double back, not in binary (found 2026-11-25 by the rule number monkey with another
    /// seed: 65538.275 is "65,538.28", 39.005 is "39.00"; and above 2^53 "…712,830" for 147453316292712832, not "…832").
    /// On the UTF-8 bytes of the shortest form, which are the result (S2, 2026-11-29: splits, Substrings and Strings
    /// of it were a fifth of an Armenian number).
    static func scaledDigits(_ number: Double, fraction: Int) -> [UInt8] {
        let value = abs(number)
        guard value.isFinite, value > 0 else { return [UInt8(ascii: "0")] }
        let text = Array("\(value)".utf8)
        // "1.5e-07": the digits before "e" without the point, the place of the point, the exponent.
        var end = text.count, exponent = 0
        if let e = text.firstIndex(where: { $0 == UInt8(ascii: "e") || $0 == UInt8(ascii: "E") }) {
            end = e
            var k = e + 1, negative = false
            if k < text.count, text[k] == UInt8(ascii: "-") || text[k] == UInt8(ascii: "+") { negative = text[k] == UInt8(ascii: "-"); k += 1 }
            while k < text.count { exponent = exponent * 10 + Int(text[k] - UInt8(ascii: "0")); k += 1 }
            if negative { exponent = -exponent }
        }
        var digits: [UInt8] = []
        digits.reserveCapacity(end)
        var integerCount = end
        for k in 0..<end {
            if text[k] == UInt8(ascii: ".") { integerCount = k } else { digits.append(text[k]) }
        }
        // The number of digits before the point of the scaled value.
        let point = integerCount + exponent + fraction
        guard point >= 0 else { return [UInt8(ascii: "0")] }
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
        let start = kept.firstIndex { $0 != UInt8(ascii: "0") } ?? kept.count
        return start == kept.count ? [UInt8(ascii: "0")] : Array(kept[start...])
    }
}

extension RuleNumbers.Target {
    var isPattern: Bool { if case .pattern = self { return true } else { return false } }
    var setIndex: Int? { if case .set(let index) = self { return index } else { return nil } }
}

private extension Substring {
    func trimmingCharacters(in set: Character) -> String {
        var text = self
        // The character, and pattern white space (ICU4C skips PatternProps::isWhiteSpace around a descriptor).
        func skipped(_ c: Character) -> Bool { c == set || c.unicodeScalars.allSatisfy(\.properties.isPatternWhitespace) }
        while let first = text.first, skipped(first) { text = text.dropFirst() }
        while let last = text.last, skipped(last) { text = text.dropLast() }
        return String(text)
    }
}
