// The parser of message patterns, ported from ICU4C 80's common/messagepattern.cpp (decision 139): the parts of a
// MessageFormat pattern (literal text, arguments, plural/select/choice styles, nested messages), with ICU4C's
// apostrophe rules (UMSGPAT_APOS_DOUBLE_OPTIONAL by default) and errors. It works on UTF-16 code units, as ICU4C does.

/// An error of a message pattern or of its formatting (ICU4C's UErrorCode).
public enum MessageFormatError: Error, Sendable, Hashable {
    /// The pattern is not valid at this offset, in UTF-16 code units (U_PATTERN_SYNTAX_ERROR).
    case patternSyntax(offset: Int)
    /// A "{" without its "}", or the other way (U_UNMATCHED_BRACES).
    case unmatchedBraces
    /// A number, a name or a nesting of the pattern is too large (U_INDEX_OUTOFBOUNDS_ERROR).
    case indexOutOfBounds
    /// A plural or select argument has no "other" message (U_DEFAULT_KEYWORD_MISSING).
    case defaultKeywordMissing
    /// An argument's value does not fit its format, as text for a number (U_ILLEGAL_ARGUMENT_ERROR).
    case illegalArgument
    /// What the pattern asks for is not built in icu4s (a unit of measure in a number skeleton, ...); the text says what.
    case notBuilt(String)
}

struct MessagePattern {
    enum PartType: UInt8 {
        case msgStart, msgLimit, skipSyntax, insertChar, replaceNumber, argStart, argLimit, argNumber, argName, argType, argStyle, argSelector, argInt, argDouble
    }

    enum ArgType: Int16 {
        case none = 0, simple, choice, plural, select, selectordinal
        var hasPluralStyle: Bool { self == .plural || self == .selectordinal }
    }

    struct Part {
        var type: PartType
        var index: Int
        var length: Int
        var value: Int
        var limitPartIndex: Int = 0
        var limit: Int { index + length }
        var hasNumericValue: Bool { type == .argInt || type == .argDouble }
        var argType: ArgType { ArgType(rawValue: Int16(value)) ?? .none }
    }

    static let maxLength = 0xFFFF, maxValue = 0x7FFF, maxNestedLevels = 0xFF

    let msg: [UInt16]
    let doubleRequired: Bool
    var parts: [Part] = []
    var numericValues: [Double] = []
    var hasArgNames = false, hasArgNumbers = false

    /// Parses a MessageFormat pattern (MessagePattern::parse).
    init(_ pattern: String, doubleRequired: Bool = false) throws {
        msg = Array(pattern.utf16)
        self.doubleRequired = doubleRequired
        _ = try parseMessage(0, 0, 0, .none)
    }

    func substring(_ part: Part) -> String { String(decoding: msg[part.index..<part.limit], as: UTF16.self) }

    func matches(_ part: Part, _ text: String) -> Bool { msg[part.index..<part.limit].elementsEqual(text.utf16) }

    func numericValue(_ part: Part) -> Double {
        part.type == .argInt ? Double(part.value) : part.type == .argDouble ? numericValues[part.value] : -123456789
    }

    func pluralOffset(_ start: Int) -> Double { parts[start].hasNumericValue ? numericValue(parts[start]) : 0 }

    // ------------------------------------------------------------------------------------------------ parsing

    mutating func addPart(_ type: PartType, _ index: Int, _ length: Int, _ value: Int) {
        parts.append(Part(type: type, index: index, length: length, value: value))
    }

    mutating func addLimitPart(_ start: Int, _ type: PartType, _ index: Int, _ length: Int, _ value: Int) {
        parts[start].limitPartIndex = parts.count
        addPart(type, index, length, value)
    }

    func char(_ i: Int) -> UInt16 { i < msg.count ? msg[i] : 0 }

    mutating func parseMessage(_ start: Int, _ msgStartLength: Int, _ nestingLevel: Int, _ parentType: ArgType) throws -> Int {
        guard nestingLevel <= MessagePattern.maxNestedLevels else { throw MessageFormatError.indexOutOfBounds }
        let msgStart = parts.count
        addPart(.msgStart, start, msgStartLength, nestingLevel)
        var index = start + msgStartLength
        while index < msg.count {
            let c = msg[index]
            index += 1
            if c == 0x27 {  // '
                if index == msg.count {
                    addPart(.insertChar, index, 0, 0x27)
                } else {
                    let d = msg[index]
                    if d == 0x27 {
                        addPart(.skipSyntax, index, 1, 0)
                        index += 1
                    } else if doubleRequired || d == 0x7B || d == 0x7D || (parentType == .choice && d == 0x7C) || (parentType.hasPluralStyle && d == 0x23) {
                        addPart(.skipSyntax, index - 1, 1, 0)
                        while true {
                            if let next = msg[(index + 1)...].firstIndex(of: 0x27) {
                                index = next
                                if char(index + 1) == 0x27 {
                                    index += 1
                                    addPart(.skipSyntax, index, 1, 0)
                                } else {
                                    addPart(.skipSyntax, index, 1, 0)
                                    index += 1
                                    break
                                }
                            } else {
                                index = msg.count
                                addPart(.insertChar, index, 0, 0x27)
                                break
                            }
                        }
                    } else {
                        addPart(.insertChar, index, 0, 0x27)
                    }
                }
            } else if parentType.hasPluralStyle && c == 0x23 {  // #
                addPart(.replaceNumber, index - 1, 1, 0)
            } else if c == 0x7B {
                index = try parseArg(index - 1, 1, nestingLevel)
            } else if (nestingLevel > 0 && c == 0x7D) || (parentType == .choice && c == 0x7C) {
                let limitLength = parentType == .choice && c == 0x7D ? 0 : 1
                addLimitPart(msgStart, .msgLimit, index - 1, limitLength, nestingLevel)
                return parentType == .choice ? index - 1 : index
            }
        }
        if nestingLevel > 0 && !inTopLevelChoiceMessage(nestingLevel, parentType) { throw MessageFormatError.unmatchedBraces }
        addLimitPart(msgStart, .msgLimit, index, 0, nestingLevel)
        return index
    }

    mutating func parseArg(_ start: Int, _ argStartLength: Int, _ nestingLevel: Int) throws -> Int {
        let argStart = parts.count
        var argType = ArgType.none
        addPart(.argStart, start, argStartLength, Int(argType.rawValue))
        var index = skipWhiteSpace(start + argStartLength)
        let nameIndex = index
        if index == msg.count { throw MessageFormatError.unmatchedBraces }
        index = skipIdentifier(index)
        let number = parseArgNumber(nameIndex, index)
        if number >= 0 {
            let length = index - nameIndex
            if length > MessagePattern.maxLength || number > MessagePattern.maxValue { throw MessageFormatError.indexOutOfBounds }
            hasArgNumbers = true
            addPart(.argNumber, nameIndex, length, number)
        } else if number == -1 {
            let length = index - nameIndex
            if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
            hasArgNames = true
            addPart(.argName, nameIndex, length, 0)
        } else {
            throw MessageFormatError.patternSyntax(offset: nameIndex)
        }
        index = skipWhiteSpace(index)
        if index == msg.count { throw MessageFormatError.unmatchedBraces }
        var c = msg[index]
        if c == 0x7D {
        } else if c != 0x2C {
            throw MessageFormatError.patternSyntax(offset: nameIndex)
        } else {
            index = skipWhiteSpace(index + 1)
            let typeIndex = index
            while index < msg.count && MessagePattern.isArgTypeChar(msg[index]) { index += 1 }
            let length = index - typeIndex
            index = skipWhiteSpace(index)
            if index == msg.count { throw MessageFormatError.unmatchedBraces }
            c = msg[index]
            if length == 0 || (c != 0x2C && c != 0x7D) { throw MessageFormatError.patternSyntax(offset: nameIndex) }
            if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
            argType = .simple
            let typeName = String(decoding: msg[typeIndex..<(typeIndex + length)], as: UTF16.self).lowercased()
            if length == 6 {
                if typeName == "choice" { argType = .choice } else if typeName == "plural" { argType = .plural } else if typeName == "select" { argType = .select }
            } else if length == 13 && typeName == "selectordinal" {
                argType = .selectordinal
            }
            parts[argStart].value = Int(argType.rawValue)
            if argType == .simple { addPart(.argType, typeIndex, length, 0) }
            if c == 0x7D {
                if argType != .simple { throw MessageFormatError.patternSyntax(offset: nameIndex) }
            } else {
                index += 1
                if argType == .simple {
                    index = try parseSimpleStyle(index)
                } else if argType == .choice {
                    index = try parseChoiceStyle(index, nestingLevel)
                } else {
                    index = try parsePluralOrSelectStyle(argType, index, nestingLevel)
                }
            }
        }
        addLimitPart(argStart, .argLimit, index, 1, Int(argType.rawValue))
        return index + 1
    }

    mutating func parseSimpleStyle(_ start: Int) throws -> Int {
        var index = start, nestedBraces = 0
        while index < msg.count {
            let c = msg[index]
            index += 1
            if c == 0x27 {
                guard let close = msg[index...].firstIndex(of: 0x27) else { throw MessageFormatError.patternSyntax(offset: start) }
                index = close + 1
            } else if c == 0x7B {
                nestedBraces += 1
            } else if c == 0x7D {
                if nestedBraces > 0 {
                    nestedBraces -= 1
                } else {
                    index -= 1
                    let length = index - start
                    if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
                    addPart(.argStyle, start, length, 0)
                    return index
                }
            }
        }
        throw MessageFormatError.unmatchedBraces
    }

    mutating func parseChoiceStyle(_ start: Int, _ nestingLevel: Int) throws -> Int {
        var index = skipWhiteSpace(start)
        if index == msg.count || msg[index] == 0x7D { throw MessageFormatError.patternSyntax(offset: 0) }
        while true {
            let numberIndex = index
            index = skipDouble(index)
            let length = index - numberIndex
            if length == 0 { throw MessageFormatError.patternSyntax(offset: start) }
            if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
            try parseDouble(numberIndex, index, allowInfinity: true)
            index = skipWhiteSpace(index)
            if index == msg.count { throw MessageFormatError.patternSyntax(offset: start) }
            let c = msg[index]
            if !(c == 0x23 || c == 0x3C || c == 0x2264) { throw MessageFormatError.patternSyntax(offset: start) }
            addPart(.argSelector, index, 1, 0)
            index += 1
            index = try parseMessage(index, 0, nestingLevel + 1, .choice)
            if index == msg.count { return index }
            if msg[index] == 0x7D {
                if !inMessageFormatPattern(nestingLevel) { throw MessageFormatError.patternSyntax(offset: start) }
                return index
            }
            index = skipWhiteSpace(index + 1)
        }
    }

    mutating func parsePluralOrSelectStyle(_ argType: ArgType, _ start: Int, _ nestingLevel: Int) throws -> Int {
        var index = start, isEmpty = true, hasOther = false
        while true {
            index = skipWhiteSpace(index)
            let eos = index == msg.count
            if eos || msg[index] == 0x7D {
                if eos == inMessageFormatPattern(nestingLevel) { throw MessageFormatError.patternSyntax(offset: start) }
                if !hasOther { throw MessageFormatError.defaultKeywordMissing }
                return index
            }
            let selectorIndex = index
            if argType.hasPluralStyle && msg[selectorIndex] == 0x3D {  // =
                index = skipDouble(index + 1)
                let length = index - selectorIndex
                if length == 1 { throw MessageFormatError.patternSyntax(offset: start) }
                if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
                addPart(.argSelector, selectorIndex, length, 0)
                try parseDouble(selectorIndex + 1, index, allowInfinity: false)
            } else {
                index = skipIdentifier(index)
                let length = index - selectorIndex
                if length == 0 { throw MessageFormatError.patternSyntax(offset: start) }
                if argType.hasPluralStyle && length == 6 && index < msg.count && msg[selectorIndex..<(selectorIndex + 7)].elementsEqual("offset:".utf16) {
                    if !isEmpty { throw MessageFormatError.patternSyntax(offset: start) }
                    let valueIndex = skipWhiteSpace(index + 1)
                    index = skipDouble(valueIndex)
                    if index == valueIndex { throw MessageFormatError.patternSyntax(offset: start) }
                    if index - valueIndex > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
                    try parseDouble(valueIndex, index, allowInfinity: false)
                    isEmpty = false
                    continue
                } else {
                    if length > MessagePattern.maxLength { throw MessageFormatError.indexOutOfBounds }
                    addPart(.argSelector, selectorIndex, length, 0)
                    if msg[selectorIndex..<(selectorIndex + length)].elementsEqual("other".utf16) { hasOther = true }
                }
            }
            index = skipWhiteSpace(index)
            if index == msg.count || msg[index] != 0x7B { throw MessageFormatError.patternSyntax(offset: selectorIndex) }
            index = try parseMessage(index, 1, nestingLevel + 1, argType)
            isEmpty = false
        }
    }

    /// The number of an argument name: >= 0 a number, -1 a name, -2 not valid.
    func parseArgNumber(_ start: Int, _ limit: Int) -> Int {
        if start >= limit { return -2 }
        var i = start
        let c = msg[i]
        i += 1
        var number: Int, bad: Bool
        if c == 0x30 {
            if i == limit { return 0 }
            number = 0
            bad = true
        } else if 0x31 <= c && c <= 0x39 {
            number = Int(c) - 0x30
            bad = false
        } else {
            return -1
        }
        while i < limit {
            let d = msg[i]
            i += 1
            if 0x30 <= d && d <= 0x39 {
                if number >= Int(Int32.max) / 10 { bad = true } else { number = number * 10 + Int(d) - 0x30 }
            } else {
                return -1
            }
        }
        return bad ? -2 : number
    }

    mutating func parseDouble(_ start: Int, _ limit: Int, allowInfinity: Bool) throws {
        var value = 0, isNegative = 0
        var index = start
        var c = msg[index]
        index += 1
        failure: do {
            if c == 0x2D {
                isNegative = 1
                if index == limit { break failure }
                c = msg[index]; index += 1
            } else if c == 0x2B {
                if index == limit { break failure }
                c = msg[index]; index += 1
            }
            if c == 0x221E {
                if allowInfinity && index == limit {
                    addArgDouble(isNegative != 0 ? -.infinity : .infinity, start, limit - start)
                    return
                }
                break failure
            }
            while 0x30 <= c && c <= 0x39 {
                value = value * 10 + Int(c) - 0x30
                if value > MessagePattern.maxValue + isNegative { break }
                if index == limit {
                    addPart(.argInt, start, limit - start, isNegative != 0 ? -value : value)
                    return
                }
                c = msg[index]; index += 1
            }
            let length = limit - start
            if length >= 128 { break failure }
            let text = String(decoding: msg[start..<limit], as: UTF16.self)
            guard text.unicodeScalars.allSatisfy({ $0.isASCII }), let number = MessagePattern.strtod(text) else { break failure }
            addArgDouble(number, start, length)
            return
        }
        throw MessageFormatError.patternSyntax(offset: start)
    }

    /// What C's strtod reads of the whole text (the characters that skipDouble lets through: digits, signs, ".", "e").
    static func strtod(_ text: String) -> Double? {
        let lowered = text.lowercased()
        if lowered.hasPrefix("+") ? lowered.dropFirst().hasPrefix("in") || lowered.dropFirst().hasPrefix("na") : lowered.hasPrefix("in") || lowered.hasPrefix("-in") || lowered.hasPrefix("na") || lowered.hasPrefix("-na") {
            return nil
        }
        return Double(text.hasPrefix("+") ? String(text.dropFirst()) : text)
    }

    mutating func addArgDouble(_ value: Double, _ start: Int, _ length: Int) {
        numericValues.append(value)
        addPart(.argDouble, start, length, numericValues.count - 1)
    }

    static func isPatternWhiteSpace(_ c: UInt16) -> Bool { (0x09...0x0D).contains(c) || c == 0x20 || c == 0x85 || c == 0x200E || c == 0x200F || c == 0x2028 || c == 0x2029 }

    /// Pattern_Syntax (Unicode's PropList; the property does not change).
    static func isPatternSyntax(_ c: UInt16) -> Bool {
        switch c {
        case 0x21...0x2F, 0x3A...0x40, 0x5B...0x5E, 0x60, 0x7B...0x7E, 0xA1...0xA7, 0xA9, 0xAB, 0xAC, 0xAE, 0xB0, 0xB1, 0xB6, 0xBB, 0xBF, 0xD7, 0xF7,
             0x2010...0x2027, 0x2030...0x203E, 0x2041...0x2053, 0x2055...0x205E, 0x2190...0x245F, 0x2500...0x2775, 0x2794...0x2BFF,
             0x2E00...0x2E7F, 0x3001...0x3003, 0x3008...0x3020, 0x3030, 0xFD3E, 0xFD3F, 0xFE45, 0xFE46: return true
        default: return false
        }
    }

    func skipWhiteSpace(_ start: Int) -> Int {
        var i = start
        while i < msg.count && MessagePattern.isPatternWhiteSpace(msg[i]) { i += 1 }
        return i
    }

    /// PatternProps::skipIdentifier: up to Pattern_Syntax or Pattern_White_Space.
    func skipIdentifier(_ start: Int) -> Int {
        var i = start
        while i < msg.count && !MessagePattern.isPatternSyntax(msg[i]) && !MessagePattern.isPatternWhiteSpace(msg[i]) { i += 1 }
        return i
    }

    func skipDouble(_ start: Int) -> Int {
        var i = start
        while i < msg.count {
            let c = msg[i]
            if (c < 0x30 && c != 0x2B && c != 0x2D && c != 0x2E) || (c > 0x39 && c != 0x65 && c != 0x45 && c != 0x221E) { break }
            i += 1
        }
        return i
    }

    static func isArgTypeChar(_ c: UInt16) -> Bool { (0x61...0x7A).contains(c) || (0x41...0x5A).contains(c) }

    func inMessageFormatPattern(_ nestingLevel: Int) -> Bool { nestingLevel > 0 || parts[0].type == .msgStart }

    func inTopLevelChoiceMessage(_ nestingLevel: Int, _ parentType: ArgType) -> Bool {
        nestingLevel == 1 && parentType == .choice && parts[0].type != .msgStart
    }
}
