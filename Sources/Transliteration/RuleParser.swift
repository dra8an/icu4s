// The parser of transliteration rules, ported from ICU4C 80's i18n/rbt_pars.cpp (TransliteratorParser, RuleHalf,
// ParseData; decision 142): variables, sets, segments, quantifiers, functions, contexts, the cursor and its offsets,
// anchors, "::" identifiers and the compound filter, the pragmas, forward, reverse and two-way rules.

import Core
import UnicodeSets

// Decision 159.
/// An error of a transliterator: an identifier that cannot be made, or rules that cannot be read (ICU4C's
/// U_INVALID_ID and parse errors).
public struct TransliterationError: Error, Sendable, Hashable {
    /// What is wrong, in English.
    public let message: String
    /// Where in the rules that the caller gave the error is (`Transliterator(rules:)`); nil for an identifier, and for an
    /// error in the rules of the data or of a transliterator that the rules name.
    public let index: String.Index?
}

/// The error inside: the offset in the Unicode scalars of the rules being read (-1 when none). An error in a rule file
/// of the data has -1, so that an offset is always in the caller's rules. The public initializers turn it into
/// `TransliterationError`.
package struct TransliterationFailure: Error {
    package let message: String
    package let offset: Int

    /// The public error, with the index in the rules that the caller gave, if any.
    package func error(in rules: String?) -> TransliterationError {
        guard let rules, offset >= 0, offset <= rules.unicodeScalars.count else { return TransliterationError(message: message, index: nil) }
        return TransliterationError(message: message, index: rules.unicodeScalars.index(rules.startIndex, offsetBy: offset))
    }
}

private let halfEnders: Set<UInt32> = [0x3D, 0x3E, 0x3C, 0x2192, 0x2190, 0x2194, 0x3B]
private let operators: Set<UInt32> = [0x3D, 0x3E, 0x3C, 0x2192, 0x2190, 0x2194]
private let illegalTop: Set<UInt32> = [0x29]
private let illegalSegment: Set<UInt32> = [0x7B, 0x7D, 0x7C, 0x40]
private let illegalFunction: Set<UInt32> = [0x5E, 0x28, 0x2E, 0x2A, 0x2B, 0x3F, 0x7B, 0x7D, 0x7C, 0x40]
private let quantifierMaximum = 0x7FFF_FFFF

/// The length of a rule buffer in UTF-16 units (a stand-in is one unit, a character above U+FFFF two), as ICU4C counts it.
private func utf16Length(_ buffer: [UInt32]) -> Int {
    var length = buffer.count
    for c in buffer where c > 0xFFFF { length += 1 }
    return length
}

/// The index in a rule buffer of the character at a UTF-16 offset (of the character that holds it, when the offset is
/// inside a character above U+FFFF); -1 for a negative offset.
private func indexOfUTF16Offset(_ offset: Int, in buffer: [UInt32]) -> Int {
    guard offset >= 0 else { return -1 }
    var units = 0
    for (index, c) in buffer.enumerated() {
        units += c > 0xFFFF ? 2 : 1
        if units > offset { return index }
    }
    return buffer.count
}

/// One side of a rule (ICU4C's RuleHalf).
private struct RuleHalf {
    var text: [UInt32] = []
    var cursor = -1
    var ante = -1
    var post = -1
    var cursorOffset = 0
    var cursorOffsetPosition = 0
    var anchorStart = false
    var anchorEnd = false
    var nextSegmentNumber = 1

    mutating func removeContext() {
        if post >= 0 { text.removeSubrange(post...) }
        if ante >= 0 { text.removeSubrange(0..<ante) }
        ante = -1
        post = -1
        anchorStart = false
        anchorEnd = false
    }
}

/// What the parse of rules gives (ICU4C's TransliteratorParser after parse): the blocks of identifiers and of rules.
struct ParsedRules {
    var idBlocks: [String]
    var data: [RuleData]
    var compoundFilter: UnicodeSet?
}

final class RuleParser: UnicodeSetSymbols {
    let engine: Engine
    let direction: TransliterationDirection
    let rule: [UInt32]
    let ruleScalars: [Unicode.Scalar]
    var variables: [Functor?] = []
    var variableNames: [String: [UInt32]] = [:]
    var currentBase: UInt32 = 0xF000
    var currentRules: [TransliterationRule]? = nil
    var finished: [(rules: [TransliterationRule], base: UInt32)] = []
    var idBlocks: [String] = []
    var compoundFilter: UnicodeSet? = nil
    var variableNext: UInt32 = 0xF000
    var variableLimit: UInt32 = 0xF900
    var segmentStandins: [UInt32] = []
    var segmentObjects: [StringMatcher?] = []
    /// The capture slots given out so far (one for each segment of the rule set), and the first of the rule being parsed.
    var captureSlots = 0, ruleSlotStart = 0
    var undefinedVariableName = ""
    var dotStandIn: UInt32? = nil
    var ruleStart = 0

    init(engine: Engine, rules: [UInt32], direction: TransliterationDirection) {
        self.engine = engine
        self.direction = direction
        rule = rules
        ruleScalars = Chars.scalars(rules)
    }

    func error(_ message: String, _ at: Int? = nil) -> TransliterationFailure {
        TransliterationFailure(message: message, offset: at ?? ruleStart)
    }

    // MARK: The symbol table (ICU4C's ParseData).

    func parseReference(_ text: [Unicode.Scalar], _ at: Int) -> (name: String, end: Int)? {
        var i = at
        while i < text.count {
            let c = text[i].value
            if (i == at && !engine.isIDStart(c)) || !engine.isIDPart(c) { break }
            i += 1
        }
        if i == at { return nil }
        return (String(String.UnicodeScalarView(text[at..<i])), i)
    }

    func lookupSet(_ name: String) -> UnicodeSet? {
        guard let value = variableNames[name], value.count == 1 else { return nil }
        let i = Int(value[0]) - Int(currentBase)
        guard i >= 0, i < variables.count, case .set(let set)? = variables[i] else { return nil }
        return set.set
    }

    func lookup(_ name: String) -> [Unicode.Scalar]? { variableNames[name].map(Chars.scalars) }

    func isMatcher(_ c: UInt32) -> Bool {
        let i = Int(c) - Int(currentBase)
        if i >= 0 && i < variables.count { return variables[i]?.isMatcher ?? false }
        return true
    }

    func isReplacer(_ c: UInt32) -> Bool {
        let i = Int(c) - Int(currentBase)
        if i >= 0 && i < variables.count { return variables[i]?.isReplacer ?? false }
        return true
    }

    // MARK: Stand-ins.

    func checkVariableRange(_ c: UInt32) -> Bool { !(c >= currentBase && c < variableLimit) }

    func setVariableRange(_ start: Int, _ end: Int) throws {
        guard start <= end, start >= 0, end <= 0xFFFF else { throw error("a bad variable range") }
        currentBase = UInt32(start)
        if finished.isEmpty {
            variableNext = UInt32(start)
            variableLimit = UInt32(end + 1)
        }
    }

    func generateStandIn(_ functor: Functor) throws -> UInt32 {
        guard variableNext < variableLimit else { throw error("the variable range is used up") }
        variables.append(functor)
        variableNext += 1
        return variableNext - 1
    }

    func segmentStandIn(_ segment: Int) throws -> UInt32 {
        let empty = currentBase - 1
        while segmentStandins.count < segment { segmentStandins.append(empty) }
        var c = segmentStandins[segment - 1]
        if c == empty {
            guard variableNext < variableLimit else { throw error("the variable range is used up") }
            c = variableNext
            variableNext += 1
            variables.append(nil)
            segmentStandins[segment - 1] = c
        }
        return c
    }

    func setSegmentObject(_ segment: Int, _ matcher: StringMatcher) throws {
        while segmentObjects.count < segment { segmentObjects.append(nil) }
        let index = Int(try segmentStandIn(segment)) - Int(currentBase)
        guard segmentObjects[segment - 1] == nil, variables[index] == nil else { throw error("an internal error of segments") }
        segmentObjects[segment - 1] = matcher
        variables[index] = .string(matcher)
    }

    func dotStandInCharacter() throws -> UInt32 {
        if let dotStandIn { return dotStandIn }
        var at = 0
        // ICU4C's DOT_SET: the escapes \r and \n (a backslash and a letter), not the characters, which a set pattern skips
        // as white space.
        // A failure (no properties and no resolved set for it) is the transliterator's error, as in `parseSection` (the
        // code review of 2026-11-29: the package's PatternFailure came out of the public initializers).
        let set: UnicodeSet
        do {
            set = try UnicodeSet(pattern: Array("[^[:Zp:][:Zl:]\\r\\n$]".unicodeScalars), at: &at, properties: engine.properties, symbols: nil, resolver: engine.resolvedSet)
        } catch let e as PatternFailure {
            throw error("a malformed set: \(e.message)")
        }
        let c = try generateStandIn(.set(SetMatcher(set)))
        dotStandIn = c
        return c
    }

    func appendVariableDefinition(_ name: String, _ buffer: inout [UInt32]) throws {
        if let value = variableNames[name] {
            buffer += value
        } else {
            guard undefinedVariableName.isEmpty else { throw error("an undefined variable $\(name)") }
            undefinedVariableName = name
            guard variableNext < variableLimit else { throw error("the variable range is used up") }
            variableLimit -= 1
            buffer.append(variableLimit)
        }
    }

    // MARK: Parsing.

    /// TransliteratorParser::parseRules.
    func parse() throws -> ParsedRules {
        var parsingIDs = true
        var ruleCount = 0
        var idBlockResult = ""
        var compoundFilterOffset = -1
        var pos = 0
        let limit = rule.count
        func finishData() {
            guard let rules = currentRules else { return }
            if direction == .forward { finished.append((rules, currentBase)) } else { finished.insert((rules, currentBase), at: 0) }
            currentRules = nil
        }
        while pos < limit {
            var c = rule[pos]
            pos += 1
            if Chars.isWhiteSpace(c) { continue }
            if c == 0x23 {
                // A comment, to the end of the line.
                guard let newline = rule[pos...].firstIndex(of: 0x0A) else { break }
                pos = newline + 1
                continue
            }
            if c == 0x3B { continue }
            ruleCount += 1
            pos -= 1
            ruleStart = pos
            if pos + 3 <= limit && rule[pos] == 0x3A && rule[pos + 1] == 0x3A {
                pos += 2
                c = rule[pos]
                while Chars.isWhiteSpace(c) && pos < limit {
                    pos += 1
                    if pos < limit { c = rule[pos] }
                }
                var p = pos
                if !parsingIDs {
                    finishData()
                    parsingIDs = true
                }
                let id = engine.parseSingleID(rule, &p, direction)
                if let id, p != pos, Chars.parseChar(rule, &p, 0x3B) {
                    if direction == .forward { idBlockResult += id.canonID + ";" } else { idBlockResult = id.canonID + ";" + idBlockResult }
                } else {
                    var withParens = -1
                    var noCanon: String? = nil
                    if let filter = engine.parseGlobalFilter(rule, &p, direction, &withParens, &noCanon) {
                        if Chars.parseChar(rule, &p, 0x3B) && (direction == .forward) == (withParens == 0) {
                            if compoundFilter != nil { throw error("more than one compound filter") }
                            compoundFilter = filter
                            compoundFilterOffset = ruleCount
                        }
                    } else {
                        throw error("a bad identifier after ::")
                    }
                }
                pos = p
            } else {
                if parsingIDs {
                    if direction == .forward { idBlocks.append(idBlockResult) } else { idBlocks.insert(idBlockResult, at: 0) }
                    idBlockResult = ""
                    parsingIDs = false
                    currentRules = []
                    try setVariableRange(0xF000, 0xF8FF)
                }
                if resemblesPragma(pos, limit) {
                    pos = try parsePragma(pos, limit)
                } else {
                    pos = try parseRule(pos, limit)
                }
            }
        }
        if parsingIDs && !idBlockResult.isEmpty {
            if direction == .forward { idBlocks.append(idBlockResult) } else { idBlocks.insert(idBlockResult, at: 0) }
        } else if !parsingIDs {
            finishData()
        }
        if compoundFilter != nil {
            if (direction == .forward && compoundFilterOffset != 1) || (direction == .reverse && compoundFilterOffset != ruleCount) {
                throw error("a compound filter that is not first (forward) or last (reverse)")
            }
        }
        let shared = Variables(variables, segmentCount: captureSlots)
        let data = try finished.map { try RuleData(rules: $0.rules, variablesBase: $0.base, variables: shared) }
        if idBlocks.count == 1 && idBlocks[0].isEmpty { idBlocks.removeAll() }
        return ParsedRules(idBlocks: idBlocks, data: data, compoundFilter: compoundFilter)
    }

    /// ICU_Utility::parsePattern: "~" optional white space, " " white space, "#" an integer, others the character.
    func parsePattern(_ pos: Int, _ limit: Int, _ pattern: String, _ numbers: inout [Int]) -> Int {
        var pos = pos
        for cpat in pattern.unicodeScalars.map(\.value) {
            switch cpat {
            case 0x20, 0x7E:
                if cpat == 0x20 {
                    if pos >= limit { return -1 }
                    let c = rule[pos]
                    pos += 1
                    if !Chars.isWhiteSpace(c) { return -1 }
                }
                Chars.skipWhiteSpace(rule, &pos)
            case 0x23:
                var p = pos
                numbers.append(parseInteger(&p, limit))
                if p == pos { return -1 }
                pos = p
            default:
                if pos >= limit { return -1 }
                var c = rule[pos]
                pos += 1
                if (0x41...0x5A).contains(c) { c += 0x20 }
                if c != cpat { return -1 }
            }
        }
        return pos
    }

    /// ICU_Utility::parseInteger: decimal, 0x hexadecimal or 0 octal.
    func parseInteger(_ pos: inout Int, _ limit: Int) -> Int {
        var count = 0, value = 0, p = pos, radix = 10
        if p < limit && rule[p] == 0x30 {
            if p + 1 < limit && (rule[p + 1] == 0x78 || rule[p + 1] == 0x58) {
                p += 2
                radix = 16
            } else {
                p += 1
                count = 1
                radix = 8
            }
        }
        while p < limit {
            guard let d = engine.digit(rule[p], radix) else { break }
            p += 1
            count += 1
            let v = value * radix + d
            if v <= value || v > Int(Int32.max) { return 0 }
            value = v
        }
        if count > 0 { pos = p }
        return value
    }

    func resemblesPragma(_ pos: Int, _ limit: Int) -> Bool {
        var numbers: [Int] = []
        return parsePattern(pos, limit, "use ", &numbers) >= 0
    }

    func parsePragma(_ pos: Int, _ limit: Int) throws -> Int {
        let pos = pos + 4
        var numbers: [Int] = []
        var p = parsePattern(pos, limit, "~variable range # #~;", &numbers)
        if p >= 0 {
            try setVariableRange(numbers[0], numbers[1])
            return p
        }
        numbers = []
        p = parsePattern(pos, limit, "~maximum backup #~;", &numbers)
        if p >= 0 { return p }
        numbers = []
        p = parsePattern(pos, limit, "~nfd rules~;", &numbers)
        if p >= 0 { return p }
        p = parsePattern(pos, limit, "~nfc rules~;", &numbers)
        if p >= 0 { return p }
        throw error("a bad pragma")
    }

    /// TransliteratorParser::parseRule.
    func parseRule(_ start: Int, _ limit: Int) throws -> Int {
        segmentStandins = []
        segmentObjects = []
        ruleSlotStart = captureSlots
        var left = RuleHalf(), right = RuleHalf()
        undefinedVariableName = ""
        var pos = try parseHalf(&left, start, limit)
        // As ICU4C: the left half must end before the limit, so an operator that is the last character of the rules
        // ("a >", "<", ":: Null ; >") is a missing operator too (found 2026-11-26 by the rule monkey, seeds 30, 33, 46).
        guard pos < limit else { throw error("a rule without an operator") }
        pos -= 1
        guard pos >= start, operators.contains(rule[pos]) else { throw error("a rule without an operator") }
        var op = rule[pos]
        pos += 1
        if op == 0x3C && pos < limit && rule[pos] == 0x3E {
            pos += 1
            op = 0x7E
        }
        switch op {
        case 0x2192: op = 0x3E
        case 0x2190: op = 0x3C
        case 0x2194: op = 0x7E
        default: break
        }
        pos = try parseHalf(&right, pos, limit)
        if pos < limit {
            pos -= 1
            if rule[pos] == 0x3B { pos += 1 } else { throw error("an unquoted special character") }
        }
        if op == 0x3D {
            guard !undefinedVariableName.isEmpty else { throw error("a bad variable definition") }
            guard left.text.count == 1, left.text[0] == variableLimit else { throw error("a malformed variable definition") }
            guard !left.anchorStart, !left.anchorEnd, !right.anchorStart, !right.anchorEnd else { throw error("a malformed variable definition") }
            variableNames[undefinedVariableName] = right.text
            variableLimit += 1
            return pos
        }
        guard undefinedVariableName.isEmpty else { throw error("an undefined variable $\(undefinedVariableName)") }
        guard segmentStandins.count <= segmentObjects.count else { throw error("an undefined segment reference") }
        guard segmentObjects.allSatisfy({ $0 != nil }) else { throw error("an internal error of segments") }
        if op != 0x7E && (direction == .forward) != (op == 0x3E) { return pos }
        if direction == .reverse { swap(&left, &right) }
        if op == 0x7E {
            right.removeContext()
            left.cursor = -1
            left.cursorOffset = 0
        }
        if left.ante < 0 { left.ante = 0 }
        if left.post < 0 { left.post = left.text.count }
        if right.ante >= 0 || right.post >= 0 || left.cursor >= 0 || (right.cursorOffset != 0 && right.cursor < 0) || right.anchorStart
            || right.anchorEnd || !left.text.allSatisfy(isMatcher) || !right.text.allSatisfy(isReplacer) || left.ante > left.post {
            throw error("a malformed rule")
        }
        // TransliterationRule's checks of ICU4C (U_ILLEGAL_ARGUMENT_ERROR): a context or a cursor past the end of its half.
        // A quantifier can collapse more of the pattern than the context marks saw ("$v+ c } (a)+" when the length after
        // the segment is that of the variable's end again); it was a trap (found 2026-11-25 by the rule monkey).
        if left.ante > left.text.count || left.post > left.text.count || right.cursor > right.text.count {
            throw error("a malformed rule")
        }
        currentRules!.append(TransliterationRule(left.text, ante: left.ante, post: left.post, output: right.text, cursor: right.cursor,
                                                 cursorOffset: right.cursorOffset, anchorStart: left.anchorStart, anchorEnd: left.anchorEnd,
                                                 slots: (ruleSlotStart + 1)..<(captureSlots + 1)))
        return pos
    }

    /// RuleHalf::parse.
    private func parseHalf(_ half: inout RuleHalf, _ pos: Int, _ limit: Int) throws -> Int {
        half.text = []
        var text: [UInt32] = []
        let end = try parseSection(&half, pos, limit, &text, illegalTop, isSegment: false)
        half.text = text
        if half.cursorOffset > 0 && half.cursor != half.cursorOffsetPosition { throw error("a misplaced cursor offset") }
        return end
    }

    /// RuleHalf::parseSection.
    private func parseSection(_ half: inout RuleHalf, _ pos: Int, _ limit: Int, _ buffer: inout [UInt32], _ illegal: Set<UInt32>,
                              isSegment: Bool) throws -> Int {
        var pos = pos
        var quoteStart = -1, quoteLimit = -1
        // The ends of the last quote and variable as ICU4C keeps them: in UTF-16 units of the buffer. A quantifier takes
        // that quote or variable when the buffer ends there; ICU4C never clears them, so a later piece that brings the
        // buffer back to the same length takes the old range again. Counted in code points, a character above U+FFFF
        // before the quantifier made that happen where ICU4C's count differs (found 2026-11-26 by the rule monkey with
        // MONKEY_SEED=17: "$x1* ... } \x{1F600} [abc]+" collapsed the whole pattern, and the rule set was refused).
        var quoteStartUTF16 = -1, quoteLimitUTF16 = -1, variableStartUTF16 = -1, variableLimitUTF16 = -1
        let bufferStart = buffer.count
        var done = false
        while pos < limit && !done {
            let c = rule[pos]
            pos += 1
            if Chars.isWhiteSpace(c) { continue }
            if halfEnders.contains(c) {
                if isSegment { throw error("an unclosed segment") }
                break
            }
            if half.anchorEnd { throw error("a malformed variable reference") }
            if UnicodeSet.resemblesPattern(ruleScalars, pos - 1) {
                var at = pos - 1
                let set: UnicodeSet
                do {
                    set = try UnicodeSet(pattern: ruleScalars, at: &at, properties: engine.properties, symbols: self, resolver: engine.resolvedSet)
                } catch let e as PatternFailure {
                    throw error("a malformed set: \(e.message)", e.offset)
                }
                buffer.append(try generateStandIn(.set(SetMatcher(set))))
                pos = at
                continue
            }
            if c == 0x5C {
                guard pos < limit else { throw error("a backslash at the end") }
                guard let escaped = Chars.unescape(rule, &pos) else { throw error("a malformed escape") }
                guard checkVariableRange(escaped) else { throw error("a character in the variable range") }
                buffer.append(escaped)
                continue
            }
            if c == 0x27 {
                var iq = rule[pos...].firstIndex(of: 0x27) ?? -1
                if iq == pos {
                    buffer.append(c)
                    pos += 1
                } else {
                    quoteStart = buffer.count
                    quoteStartUTF16 = utf16Length(buffer)
                    while true {
                        guard iq >= 0 else { throw error("an unterminated quote") }
                        buffer += rule[pos..<iq]
                        pos = iq + 1
                        if pos < limit && rule[pos] == 0x27 {
                            iq = rule[(pos + 1)...].firstIndex(of: 0x27) ?? -1
                        } else {
                            break
                        }
                    }
                    quoteLimit = buffer.count
                    quoteLimitUTF16 = utf16Length(buffer)
                    for q in quoteStart..<quoteLimit where !checkVariableRange(buffer[q]) {
                        throw error("a character in the variable range")
                    }
                }
                continue
            }
            guard checkVariableRange(c) else { throw error("a character in the variable range") }
            if illegal.contains(c) { throw error("an illegal character") }
            switch c {
            case 0x5E:
                guard buffer.isEmpty && !half.anchorStart else { throw error("a misplaced ^") }
                half.anchorStart = true
            case 0x28:
                let segmentStart = buffer.count
                let segment = half.nextSegmentNumber
                half.nextSegmentNumber += 1
                pos = try parseSection(&half, pos, limit, &buffer, illegalSegment, isSegment: true)
                captureSlots += 1
                let matcher = StringMatcher(Array(buffer[segmentStart...]), slot: captureSlots)
                try setSegmentObject(segment, matcher)
                buffer.removeSubrange(segmentStart...)
                buffer.append(try segmentStandIn(segment))
            case 0x26, 0x2206:
                var iref = pos
                guard let single = engine.parseFilterID(rule, &iref), Chars.parseChar(rule, &iref, 0x28) else {
                    throw error("a bad function")
                }
                let instance: Instance
                do { instance = try engine.createSingle(single) } catch { throw self.error("a bad function: \(single.basicID)") }
                let segmentStart = buffer.count
                pos = try parseSection(&half, iref, limit, &buffer, illegalFunction, isSegment: true)
                let output = Array(buffer[segmentStart...])
                buffer.removeSubrange(segmentStart...)
                buffer.append(try generateStandIn(.function(instance, StringReplacer(output, cursor: nil))))
            case 0x24:
                if pos == limit {
                    half.anchorEnd = true
                    break
                }
                if let r = engine.digit(rule[pos], 10), r >= 1 {
                    var n = 0
                    while pos < limit, let d = engine.digit(rule[pos], 10) {
                        n = n * 10 + d
                        guard n <= Int(Int32.max) else { throw error("an undefined segment reference") }
                        pos += 1
                    }
                    buffer.append(try segmentStandIn(n))
                } else {
                    guard let (name, end) = parseReference(ruleScalars, pos), end <= limit else {
                        half.anchorEnd = true
                        break
                    }
                    pos = end
                    variableStartUTF16 = utf16Length(buffer)
                    try appendVariableDefinition(name, &buffer)
                    variableLimitUTF16 = utf16Length(buffer)
                }
            case 0x2E:
                buffer.append(try dotStandInCharacter())
            case 0x2A, 0x2B, 0x3F:
                if isSegment && buffer.count == bufferStart { throw error("a misplaced quantifier") }
                let qStart: Int, qLimit: Int
                // As ICU4C: from the start of the quote or variable (its UTF-16 offset, which may be stale) to the end of
                // the buffer.
                let length = utf16Length(buffer)
                if length == quoteLimitUTF16 {
                    (qStart, qLimit) = (indexOfUTF16Offset(quoteStartUTF16, in: buffer), buffer.count)
                } else if length == variableLimitUTF16 {
                    (qStart, qLimit) = (indexOfUTF16Offset(variableStartUTF16, in: buffer), buffer.count)
                } else {
                    (qStart, qLimit) = (buffer.count - 1, buffer.count)
                }
                // A quantifier with nothing before it (at the start of a half or of a context: "* 'a b' >") quantifies the
                // empty text, as ICU4C (which takes the range -1..<0, pinned to an empty pattern, and keeps the buffer);
                // found 2026-11-26 by the rule monkey with MONKEY_SEED=19, the library refused it.
                let matcher = Functor.string(StringMatcher(qStart < 0 ? [] : Array(buffer[qStart..<qLimit]), slot: 0))
                let (minimum, maximum) = c == 0x2B ? (1, quantifierMaximum) : c == 0x3F ? (0, 1) : (0, quantifierMaximum)
                if qStart >= 0 { buffer.removeSubrange(qStart...) }
                buffer.append(try generateStandIn(.quantifier(matcher, minimum: minimum, maximum: maximum)))
            case 0x29:
                done = true
            case 0x7B:
                guard half.ante < 0 else { throw error("more than one ante context") }
                half.ante = buffer.count
            case 0x7D:
                guard half.post < 0 else { throw error("more than one post context") }
                half.post = buffer.count
            case 0x7C:
                guard half.cursor < 0 else { throw error("more than one cursor") }
                half.cursor = buffer.count
            case 0x40:
                if half.cursorOffset < 0 {
                    guard buffer.isEmpty else { throw error("a misplaced cursor offset") }
                    half.cursorOffset -= 1
                } else if half.cursorOffset > 0 {
                    guard buffer.count == half.cursorOffsetPosition, half.cursor < 0 else { throw error("a misplaced cursor offset") }
                    half.cursorOffset += 1
                } else {
                    if half.cursor == 0 && buffer.isEmpty {
                        half.cursorOffset = -1
                    } else if half.cursor < 0 {
                        half.cursorOffsetPosition = buffer.count
                        half.cursorOffset = 1
                    } else {
                        throw error("a misplaced cursor offset")
                    }
                }
            default:
                if c >= 0x21 && c <= 0x7E && !((0x30...0x39).contains(c) || (0x41...0x5A).contains(c) || (0x61...0x7A).contains(c)) {
                    throw error("an unquoted special character")
                }
                buffer.append(c)
            }
        }
        return pos
    }
}
