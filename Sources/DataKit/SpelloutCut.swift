// The cut of the spelled-out numbers by style (overnight T25): the same as cut_spellout of DataBuild/tables.py.

import SpelledOutNumbers

extension Table {
    /// numbers/spellout: in each text, only the rule sets that the styles reach. A style is "cardinal",
    /// "ordinal/feminine", "cardinal/-/genitive" (style, gender, case; "-": none, "*": any); "*" alone keeps all. An exact
    /// style keeps the set that the formatter takes (the first of its chain that the text has); a style with "*" keeps
    /// the style's sets and its variants. Then the sets that the kept ones name, in the order of the text. A text that
    /// keeps no set stays as "" (its locale must not fall back to its parent's rules); a key that no style reads goes.
    public func cutSpellout(_ styles: [String]) -> Table {
        if styles.contains("*") { return self }
        var asked: [Int: [(style: SpelledOutNumberFormatter.Style, gender: String?, grammaticalCase: String?)]] = [:]
        for text in styles {
            let parts = (text.split(separator: "/", omittingEmptySubsequences: false).map(String.init) + ["-", "-"]).prefix(3).map { $0 }
            guard let style = SpelloutStyles.style(named: parts[0]) else { continue }
            asked[style == .digitsOrdinal ? 1 : 0, default: []].append((style, parts[1] == "-" ? nil : parts[1], parts[2] == "-" ? nil : parts[2]))
        }
        var result = Table(kind: kind)
        for (locale, own) in entries {
            var left: [Int: [UInt8]] = [:]
            for (key, text) in own {
                guard let wanted = asked[key], !wanted.isEmpty else { continue }
                let sets = SpelloutStyles.sets(text)
                let names = sets.map(\.name)
                var keep: Set<[UInt8]> = []
                for one in wanted {
                    let gender = one.gender == "*" ? nil : one.gender.flatMap(SpelledOutNumberFormatter.Gender.init(rawValue:))
                    let grammaticalCase = one.grammaticalCase == "*" ? nil : one.grammaticalCase.flatMap(SpelledOutNumberFormatter.GrammaticalCase.init(rawValue:))
                    let chain = one.style.setNames(gender: gender, grammaticalCase: grammaticalCase).map { Array($0.utf8) }
                    if one.gender == "*" || one.grammaticalCase == "*" {
                        let base = Array(one.style.setNames(gender: nil, grammaticalCase: nil)[0].utf8)
                        for name in names where name == base || name.starts(with: base + [UInt8(ascii: "-")]) || chain.contains(name) { keep.insert(name) }
                    } else if let first = chain.first(where: names.contains) {
                        keep.insert(first)
                    }
                }
                var todo = Array(keep)
                while let name = todo.popLast() {
                    for reference in SpelloutStyles.references(sets[names.firstIndex(of: name)!].body) where names.contains(reference) && !keep.contains(reference) {
                        keep.insert(reference)
                        todo.append(reference)
                    }
                }
                left[key] = sets.filter { keep.contains($0.name) }.flatMap { $0.name + [UInt8(ascii: ":")] + $0.body }
            }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }
}

/// The pieces of the spell-out rules that the cut reads.
public enum SpelloutStyles {
    /// The style of a name in a manifest or the configuration ("cardinal", "digitsOrdinal").
    public static func style(named name: String) -> SpelledOutNumberFormatter.Style? {
        switch name {
        case "cardinal": .cardinal
        case "ordinal": .ordinal
        case "year": .year
        case "numbering": .numbering
        case "digitsOrdinal": .digitsOrdinal
        default: nil
        }
    }

    /// Whether a text is a style of a manifest or the configuration: "cardinal", "ordinal/feminine",
    /// "cardinal/-/genitive", "cardinal/*/*" (a gender and a case of the formatter, "-": none, "*": any).
    public static func isValid(_ text: String) -> Bool {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard (1...3).contains(parts.count), style(named: parts[0]) != nil else { return false }
        if parts.count > 1, !["-", "*"].contains(parts[1]), SpelledOutNumberFormatter.Gender(rawValue: parts[1]) == nil { return false }
        if parts.count > 2, !["-", "*"].contains(parts[2]), SpelledOutNumberFormatter.GrammaticalCase(rawValue: parts[2]) == nil { return false }
        return true
    }

    /// The names of the rule sets of a text, in order (for the tests).
    public static func setNames(_ text: [UInt8]) -> [String] { sets(text).map { String(decoding: $0.name, as: UTF8.self) } }

    /// Whether a byte is one of a set's name: [A-Za-z0-9_-] (the regular expression \w of ASCII, and "-").
    static func isNameByte(_ byte: UInt8) -> Bool {
        (byte >= 0x30 && byte <= 0x39) || (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A) || byte == 0x5F || byte == 0x2D
    }

    /// The length of a name "%x" or "%%x" at `start` (0 when there is none).
    static func nameLength(_ text: [UInt8], at start: Int) -> Int {
        guard start < text.count, text[start] == 0x25 else { return 0 }
        var end = start + 1
        if end < text.count && text[end] == 0x25 { end += 1 }
        let first = end
        while end < text.count && isNameByte(text[end]) { end += 1 }
        return end > first ? end - start : 0
    }

    /// The rule sets of a text "%a:rules;%%b:rules;": a set starts at the start or after ";" with a name and ":".
    static func sets(_ text: [UInt8]) -> [(name: [UInt8], body: [UInt8])] {
        var starts: [(at: Int, length: Int)] = []
        for i in text.indices where i == 0 || text[i - 1] == 0x3B {
            let length = nameLength(text, at: i)
            if length > 0 && i + length < text.count && text[i + length] == 0x3A { starts.append((i, length)) }
        }
        return starts.indices.map { n in
            let (at, length) = starts[n]
            let end = n + 1 < starts.count ? starts[n + 1].at : text.count
            return (Array(text[at..<at + length]), Array(text[at + length + 1..<end]))
        }
    }

    /// The names that a set's rules name ("%%tens", "%spellout-cardinal").
    static func references(_ body: [UInt8]) -> [[UInt8]] {
        var out: [[UInt8]] = []
        var i = 0
        while i < body.count {
            let length = body[i] == 0x25 ? nameLength(body, at: i) : 0
            if length > 0 { out.append(Array(body[i..<i + length])); i += length } else { i += 1 }
        }
        return out
    }
}
