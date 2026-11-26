// The rules of a rule-based transliterator and how they match, ported from ICU4C 80 (decision 142): rbt_rule.cpp
// (TransliterationRule), rbt_set.cpp (TransliterationRuleSet), rbt_data.cpp, strmatch.cpp (StringMatcher), quant.cpp
// (Quantifier), strrepl.cpp (StringReplacer), funcrepl.cpp (FunctionReplacer), and UnicodeSet::matches (uniset.cpp).
// As in ICU4C, a pattern holds stand-ins: code points of the variable range (U+F000..U+F8FF by default) that stand for a
// set, a segment, a quantifier or a function. The text is an array of code points, transliterated non-incrementally.

import Core
import UnicodeSets

/// ICU4C's UMatchDegree.
enum MatchDegree {
    case mismatch
    case partial
    case match
}

/// The matches of the segments of the rule being tried (ICU4C keeps them in its StringMatchers): start and limit of each.
struct Segments {
    var bounds: [Int]

    init(_ count: Int) { bounds = Array(repeating: -1, count: 2 * (count + 1)) }

    /// Forgets the matches of the slots of one rule, as ICU4C resets the segments of the rule it tries.
    mutating func reset(_ slots: Range<Int>) { for slot in slots { (bounds[2 * slot], bounds[2 * slot + 1]) = (-1, -1) } }
}

/// What a stand-in stands for (ICU4C's UnicodeFunctor).
enum Functor {
    case set(SetMatcher)
    case string(StringMatcher)
    indirect case quantifier(Functor, minimum: Int, maximum: Int)
    case function(Instance, StringReplacer)

    var isMatcher: Bool { if case .function = self { return false } else { return true } }

    var isReplacer: Bool {
        switch self {
        case .string, .function: return true
        default: return false
        }
    }

    func matches(_ text: [UInt32], _ offset: inout Int, _ limit: Int, _ data: Lookup, _ segments: inout Segments) -> MatchDegree {
        switch self {
        case .set(let set): return set.matches(text, &offset, limit)
        case .string(let matcher): return matcher.matches(text, &offset, limit, data, &segments)
        case .quantifier(let matcher, let minimum, let maximum):
            // Quantifier::matches.
            let start = offset
            var count = 0
            while count < maximum {
                let before = offset
                if matcher.matches(text, &offset, limit, data, &segments) == .match {
                    count += 1
                    if before == offset { break }
                } else {
                    break
                }
            }
            if count >= minimum { return .match }
            offset = start
            return .mismatch
        case .function: return .mismatch
        }
    }

    func matchesIndexValue(_ v: UInt32, _ data: Lookup) -> Bool {
        switch self {
        case .set(let set): return set.matchesIndexValue(v)
        case .string(let matcher): return matcher.matchesIndexValue(v, data)
        case .quantifier(let matcher, let minimum, _): return minimum == 0 || matcher.matchesIndexValue(v, data)
        case .function: return false
        }
    }

    /// The text that a replacer puts in (the matched text of a segment; the transliterated output of a function).
    func replacement(_ text: [UInt32], _ data: Lookup, _ segments: inout Segments) -> [UInt32] {
        switch self {
        case .string(let matcher):
            // StringMatcher::replace: the text that the segment matched.
            let start = segments.bounds[2 * matcher.slot], limit = segments.bounds[2 * matcher.slot + 1]
            return start >= 0 && start != limit ? Array(text[start..<limit]) : []
        case .function(let instance, let replacer):
            // FunctionReplacer::replace: the output of the replacer, transliterated alone.
            var out = replacer.output(text, data, &segments).text
            instance.transliterate(&out)
            return out
        default:
            return []
        }
    }
}

/// A set as a matcher (UnicodeSet::matches, UnicodeFilter::matches); the strings sorted as ICU4C sorts them (UTF-16).
final class SetMatcher: @unchecked Sendable {
    let set: UnicodeSet
    let strings: [[UInt32]]
    let ether: Bool

    init(_ set: UnicodeSet) {
        self.set = set
        strings = set.multiCodePointStrings.map { Array($0.utf16).map(UInt32.init) }.sorted { $0.lexicographicallyPrecedes($1) }
            .map { Chars.codePoints(String(decoding: $0.map(UInt16.init), as: UTF16.self)) }
        ether = set.contains(0xFFFF)
    }

    /// The first UTF-16 code unit of a code point (the order of ICU4C's strings).
    static func unit(_ c: UInt32) -> UInt32 { c <= 0xFFFF ? c : 0xD800 + ((c - 0x10000) >> 10) }

    func matches(_ text: [UInt32], _ offset: inout Int, _ limit: Int) -> MatchDegree {
        if offset == limit { return ether ? .match : .mismatch }
        if !strings.isEmpty {
            let forward = offset < limit
            let first = text[offset]
            var highWater = 0
            for trial in strings where !trial.isEmpty {
                let c = forward ? trial[0] : trial[trial.count - 1]
                if forward && SetMatcher.unit(c) > SetMatcher.unit(first) { break }
                if c != first { continue }
                // matchRest.
                var length: Int
                if forward {
                    length = min(limit - offset, trial.count)
                    for i in 1..<max(length, 1) where text[offset + i] != trial[i] { length = 0; break }
                } else {
                    length = min(offset - limit, trial.count)
                    for i in 1..<max(length, 1) where text[offset - i] != trial[trial.count - 1 - i] { length = 0; break }
                }
                if length == trial.count {
                    if length > highWater { highWater = length }
                    if forward && length < highWater { break }
                }
            }
            if highWater != 0 {
                offset += forward ? highWater : -highWater
                return .match
            }
        }
        if offset < limit && set.contains(text[offset]) {
            offset += 1
            return .match
        }
        if offset > limit && set.contains(text[offset]) {
            offset -= 1
            return .match
        }
        return .mismatch
    }

    func matchesIndexValue(_ v: UInt32) -> Bool {
        for range in set.ranges {
            let low = range.lowerBound, high = range.upperBound
            if low & ~0xFF == high & ~0xFF {
                if low & 0xFF <= v && v <= high & 0xFF { return true }
            } else if low & 0xFF <= v || v <= high & 0xFF {
                return true
            }
        }
        for s in strings where !s.isEmpty && s[0] & 0xFF == v { return true }
        return false
    }
}

/// A sequence of code points and stand-ins (ICU4C's StringMatcher); a segment "( )" when `slot` > 0. The slot is where
/// a match keeps what the segment matched: one of its own in the rule set, as ICU4C keeps it in the segment's object (a
/// segment in a variable's definition does not change the "$1" of a rule that uses the variable; found 2026-11-26 by
/// the rule monkey with MONKEY_SEED=18).
final class StringMatcher: @unchecked Sendable {
    let pattern: [UInt32]
    let slot: Int

    init(_ pattern: [UInt32], slot: Int) { (self.pattern, self.slot) = (pattern, slot) }

    func matches(_ text: [UInt32], _ offset: inout Int, _ limit: Int, _ data: Lookup, _ segments: inout Segments) -> MatchDegree {
        var cursor = offset
        if limit < cursor {
            // Backward (the context before the key).
            for keyChar in pattern.reversed() {
                if let m = data.matcher(keyChar) {
                    let degree = m.matches(text, &cursor, limit, data, &segments)
                    if degree != .match { return degree }
                } else if cursor > limit && keyChar == text[cursor] {
                    cursor -= 1
                } else {
                    return .mismatch
                }
            }
            if slot > 0 && segments.bounds[2 * slot] < 0 {
                segments.bounds[2 * slot] = cursor + 1
                segments.bounds[2 * slot + 1] = offset + 1
            }
        } else {
            for keyChar in pattern {
                if let m = data.matcher(keyChar) {
                    let degree = m.matches(text, &cursor, limit, data, &segments)
                    if degree != .match { return degree }
                } else if cursor < limit && keyChar == text[cursor] {
                    cursor += 1
                } else {
                    return .mismatch
                }
            }
            if slot > 0 {
                segments.bounds[2 * slot] = offset
                segments.bounds[2 * slot + 1] = cursor
            }
        }
        offset = cursor
        return .match
    }

    func matchesIndexValue(_ v: UInt32, _ data: Lookup) -> Bool {
        guard let c = pattern.first else { return true }
        if let m = data.matcher(c) { return m.matchesIndexValue(v, data) }
        return c & 0xFF == v
    }
}

/// The output of a rule or a function (ICU4C's StringReplacer): code points and stand-ins of replacers, and the cursor.
final class StringReplacer: @unchecked Sendable {
    let pattern: [UInt32]
    let cursor: Int
    let hasCursor: Bool

    init(_ pattern: [UInt32], cursor: Int?) { (self.pattern, self.cursor, self.hasCursor) = (pattern, cursor ?? 0, cursor != nil) }

    /// The text to put in, and where the cursor is in it (when the rule's cursor is inside the output).
    func output(_ text: [UInt32], _ data: Lookup, _ segments: inout Segments) -> (text: [UInt32], cursor: Int) {
        var out: [UInt32] = []
        var newStart = 0
        for (i, c) in pattern.enumerated() {
            if i == cursor { newStart = out.count }
            if let r = data.replacer(c) {
                out += r.replacement(text, data, &segments)
            } else {
                out.append(c)
            }
        }
        if pattern.count == cursor { newStart = out.count }
        return (out, newStart)
    }
}

let anchorStartFlag = 1, anchorEndFlag = 2

/// One rule (ICU4C's TransliterationRule): ante context, key, post context, output.
final class TransliterationRule: @unchecked Sendable {
    let pattern: [UInt32]
    let anteContextLength: Int
    let keyLength: Int
    let flags: Int
    let anteContext: StringMatcher?
    let key: StringMatcher?
    let postContext: StringMatcher?
    let output: StringReplacer
    /// The capture slots of the segments of this rule (not those of the variables it uses).
    let firstSlot: Int, slotLimit: Int

    init(_ input: [UInt32], ante: Int, post: Int, output: [UInt32], cursor: Int, cursorOffset: Int, anchorStart: Bool, anchorEnd: Bool,
         slots: Range<Int>) {
        pattern = input
        (firstSlot, slotLimit) = (slots.lowerBound, slots.upperBound)
        anteContextLength = max(ante, 0)
        keyLength = post < 0 ? input.count - anteContextLength : post - anteContextLength
        flags = (anchorStart ? anchorStartFlag : 0) | (anchorEnd ? anchorEndFlag : 0)
        anteContext = anteContextLength > 0 ? StringMatcher(Array(input[0..<anteContextLength]), slot: 0) : nil
        key = keyLength > 0 ? StringMatcher(Array(input[anteContextLength..<(anteContextLength + keyLength)]), slot: 0) : nil
        let postLength = input.count - keyLength - anteContextLength
        postContext = postLength > 0 ? StringMatcher(Array(input[(anteContextLength + keyLength)...]), slot: 0) : nil
        let cursorPosition = cursor < 0 ? output.count : cursor
        self.output = StringReplacer(output, cursor: cursorPosition + cursorOffset)
    }

    func indexValue(_ data: Lookup) -> Int {
        if anteContextLength == pattern.count { return -1 }
        let c = pattern[anteContextLength]
        return data.matcher(c) == nil ? Int(c & 0xFF) : -1
    }

    func matchesIndexValue(_ v: UInt32, _ data: Lookup) -> Bool {
        if let m = key ?? postContext { return m.matchesIndexValue(v, data) }
        return true
    }

    /// TransliterationRule::masks: this rule hides r2.
    func masks(_ r2: TransliterationRule) -> Bool {
        let len = pattern.count, left = anteContextLength, left2 = r2.anteContextLength
        let right = len - left, right2 = r2.pattern.count - left2
        // UnicodeString::compare(start, length, text) with the start and the length pinned to the string.
        let from = min(max(left2 - left, 0), r2.pattern.count)
        let to = min(from + len, r2.pattern.count)
        let same = r2.pattern[from..<to].elementsEqual(pattern)
        if left == left2 && right == right2 && keyLength <= r2.keyLength && same {
            return flags == r2.flags || (flags & anchorStartFlag == 0 && flags & anchorEndFlag == 0)
                || (r2.flags & anchorStartFlag != 0 && r2.flags & anchorEndFlag != 0)
        }
        return left <= left2 && (right < right2 || (right == right2 && keyLength <= r2.keyLength)) && same
    }

    /// TransliterationRule::matchAndReplace (not incremental).
    func matchAndReplace(_ text: inout [UInt32], _ pos: inout Position, _ data: Lookup, _ segments: inout Segments) -> MatchDegree {
        segments.reset(firstSlot..<slotLimit)
        let anteLimit = pos.contextStart - 1
        var oText = pos.start - 1
        if let anteContext {
            if anteContext.matches(text, &oText, anteLimit, data, &segments) != .match { return .mismatch }
        }
        let minOText = oText + 1
        if flags & anchorStartFlag != 0 && oText != anteLimit { return .mismatch }
        oText = pos.start
        if let key {
            let degree = key.matches(text, &oText, pos.limit, data, &segments)
            if degree != .match { return degree }
        }
        let keyLimit = oText
        if let postContext {
            let degree = postContext.matches(text, &oText, pos.contextLimit, data, &segments)
            if degree != .match { return degree }
        }
        if flags & anchorEndFlag != 0 && oText != pos.contextLimit { return .mismatch }
        // StringReplacer::replace.
        let (out, cursorInOutput) = output.output(text, data, &segments)
        let start = pos.start
        text.replaceSubrange(start..<keyLimit, with: out)
        var newStart = cursorInOutput + start
        if output.hasCursor {
            if output.cursor < 0 {
                newStart = start
                var n = output.cursor
                while n < 0 && newStart > 0 { newStart -= 1; n += 1 }
                newStart += n
            } else if output.cursor > output.pattern.count {
                newStart = start + out.count
                var n = output.cursor - output.pattern.count
                while n > 0 && newStart < text.count { newStart += 1; n -= 1 }
                newStart += n
            }
        }
        let delta = out.count - (keyLimit - start)
        oText += delta
        pos.limit += delta
        pos.contextLimit += delta
        pos.start = max(minOText, min(min(oText, pos.limit), newStart))
        return .match
    }
}

/// The stand-ins of a pass: what each stands for (ICU4C's TransliterationRuleData::lookupMatcher, lookupReplacer).
struct Lookup {
    let base: UInt32
    let variables: Variables

    func matcher(_ c: UInt32) -> Functor? {
        let i = Int(c) - Int(base)
        guard i >= 0, i < variables.functors.count, let f = variables.functors[i], f.isMatcher else { return nil }
        return f
    }

    func replacer(_ c: UInt32) -> Functor? {
        let i = Int(c) - Int(base)
        guard i >= 0, i < variables.functors.count, let f = variables.functors[i], f.isReplacer else { return nil }
        return f
    }
}

/// The rules of one pass (ICU4C's TransliterationRuleData and TransliterationRuleSet).
final class RuleData: @unchecked Sendable {
    let rules: [TransliterationRule]
    /// For each value of the low byte of the first code point: the range of `indexed` to try (ICU4C's index).
    let index: [Int]
    let indexed: [TransliterationRule]
    let lookup: Lookup
    let segmentCount: Int

    init(rules: [TransliterationRule], variablesBase: UInt32, variables: Variables) throws {
        let lookup = Lookup(base: variablesBase, variables: variables)
        // TransliterationRuleSet::freeze.
        let indexValues = rules.map { $0.indexValue(lookup) }
        var index: [Int] = [], indexed: [TransliterationRule] = []
        for x in 0..<256 {
            index.append(indexed.count)
            for (j, r) in rules.enumerated() {
                if indexValues[j] >= 0 {
                    if indexValues[j] == x { indexed.append(r) }
                } else if r.matchesIndexValue(UInt32(x), lookup) {
                    indexed.append(r)
                }
            }
        }
        index.append(indexed.count)
        for x in 0..<256 {
            let lower = index[x], upper = index[x + 1]
            if upper - lower < 2 { continue }
            for j in lower..<(upper - 1) {
                for k in (j + 1)..<upper where indexed[j].masks(indexed[k]) {
                    throw TransliterationFailure(message: "a rule masks a later one", offset: -1)
                }
            }
        }
        (self.rules, self.index, self.indexed, self.lookup, segmentCount) = (rules, index, indexed, lookup, variables.segmentCount)
    }

    /// TransliterationRuleSet::transliterate: tries the rules at the start; false only for a partial match.
    func transliterate(_ text: inout [UInt32], _ pos: inout Position, _ segments: inout Segments) -> Bool {
        let b = Int(text[pos.start] & 0xFF)
        for i in index[b]..<index[b + 1] {
            switch indexed[i].matchAndReplace(&text, &pos, lookup, &segments) {
            case .match: return true
            case .partial: return false
            case .mismatch: break
            }
        }
        pos.start += 1
        return true
    }
}

/// What the stand-ins of a parse stand for: one array for all the passes of a rule file, as in ICU4C.
final class Variables: @unchecked Sendable {
    let functors: [Functor?]
    let segmentCount: Int

    init(_ functors: [Functor?], segmentCount: Int) { (self.functors, self.segmentCount) = (functors, segmentCount) }
}
