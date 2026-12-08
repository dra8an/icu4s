// The parts of ICU4C's rule syntax that only the spelled-out numbers use, out of the engine of RuleNumbers (overnight
// T26): plural texts, fraction rule sets and their numerators, ICU4C's stripWhitespace, and the String entry points. An
// app that writes only numbering systems (which links RuleNumbers and not this product) carries none of it.

import RuleNumbers

/// The spell-out's syntax for the engine: plural texts with the locale's plural rules, fraction rule sets.
package final class SpelloutSyntax: RuleSyntax {
    /// The plural keyword of a number for the plural texts ("one", "few", "other"), cardinal or ordinal, from the locale's
    /// plural rules; nil: "other".
    let pluralKeyword: (@Sendable (_ ordinal: Bool, _ value: Int) -> String)?

    package init(pluralKeyword: (@Sendable (_ ordinal: Bool, _ value: Int) -> String)?) { self.pluralKeyword = pluralKeyword }

    /// "$(cardinal,one{tysiąc}few{tysiące}other{tysięcy})$" (NFRule::extractSubstitutions, then createPluralFormat).
    package func plural(in text: [Unicode.Scalar], at start: Int) -> RuleNumbers.Plural? {
        guard let end = (start + 2..<max(start + 2, text.count - 1)).first(where: { text[$0] == ")" && text[$0 + 1] == "$" }),
              let comma = text[(start + 2)..<end].firstIndex(of: ",") else { return nil }
        let type = String(String.UnicodeScalarView(text[(start + 2)..<comma]))
        guard type.hasPrefix("cardinal") || type.hasPrefix("ordinal") else { return nil }
        var forms: [(keyword: String, text: [Unicode.Scalar])] = []
        var at = comma + 1
        while at < end {
            while at < end && text[at] == " " { at += 1 }
            guard at < end else { break }
            guard let open = text[at..<end].firstIndex(of: "{") else { return nil }
            // The text of a form, with its braces nested ("{...}").
            var depth = 0, close = open
            for i in open..<end {
                if text[i] == "{" { depth += 1 } else if text[i] == "}" { depth -= 1; if depth == 0 { close = i; break } }
            }
            guard depth == 0, close > open else { return nil }
            let keyword = String(String.UnicodeScalarView(text[at..<open].filter { $0 != " " }))
            forms.append((keyword, Array(text[(open + 1)..<close])))
            at = close + 1
        }
        guard forms.contains(where: { $0.keyword == "other" }) else { return nil }
        return RuleNumbers.Plural(start: start, end: end + 2, ordinal: type.hasPrefix("ordinal"), forms: forms)
    }

    /// NFRule::doFormat with a plural text: the form of the value, and a substitution after the plural text moves with it.
    package func assemble(_ rule: RuleNumbers.Rule, _ plural: RuleNumbers.Plural, value pluralValue: Int, into out: inout [Unicode.Scalar],
                          _ substitute: (RuleNumbers.Substitution, inout [Unicode.Scalar]) -> Void) {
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
            substitute(substitution, &out)
            from = position
        }
        out.append(contentsOf: text[from...])
    }

    /// NFRuleSet::findFractionRuleSetRule: the rule whose base makes the fraction closest to a whole number (by their
    /// least common multiple); of 2 rules with the same base, the second for a numerator other than 1.
    package func fractionRule(_ number: Double, _ set: RuleNumbers.RuleSet) -> RuleNumbers.Rule? {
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

    /// NumeratorSubstitution: the fraction times the rule's base, with its zeros first for "<<".
    package func numerator(_ engine: RuleNumbers, _ rule: RuleNumbers.Rule, _ substitution: RuleNumbers.Substitution, _ number: Double,
                           depth: Int, budget: inout Int, into out: inout [Unicode.Scalar]) {
        let value = (number * Double(rule.base)).rounded()
        let whole = RuleNumbers.whole(value)
        let target = substitution.target.setIndex ?? 0
        if substitution.withZeros, !substitution.target.isPattern {
            // ICU4C loops forever on a numerator of 0 (it multiplies 0 by 10); here no zeros are written.
            var n = whole
            while n > 0 {
                n = n.multipliedReportingOverflow(by: 10).partialValue
                guard n < rule.base else { break }
                engine.format(Int64(0), set: target, depth: depth + 1, budget: &budget, into: &out)
                out.append(" ")
            }
        }
        if case .pattern(let pattern) = substitution.target { return engine.decimal(value, pattern, into: &out) }
        if value == Double(whole) { return engine.format(whole, set: target, depth: depth + 1, budget: &budget, into: &out) }
        engine.format(value, set: target, depth: depth + 1, budget: &budget, into: &out)
    }
}

extension RuleNumbers {
    /// Spell-out rules read with ICU4C's whole syntax: white space taken out as ICU4C does, plural texts with the
    /// locale's plural rules, fraction rule sets. nil for a text that cannot be read (`failure` is told why).
    package static func spellout(_ text: String, symbols: Symbols = Symbols(), pluralKeyword: (@Sendable (Bool, Int) -> String)? = nil,
                                 failure: ((String) -> Void)? = nil) -> RuleNumbers? {
        RuleNumbers(stripWhitespace(text), symbols: symbols, syntax: SpelloutSyntax(pluralKeyword: pluralKeyword), failure: failure)
    }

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
        var out: [Unicode.Scalar] = []
        out.reserveCapacity(32)
        var budget = RuleNumbers.stepLimit
        format(number, set: index, depth: 0, budget: &budget, into: &out)
        return RuleNumbers.string(out)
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
}
