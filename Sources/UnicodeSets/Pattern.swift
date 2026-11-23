// The patterns of UnicodeSet (decision 133), as ICU4C's applyPattern with its default option (Pattern_White_Space is
// ignored): "[abc]", ranges "a-z", "[^...]" (the code points that are not in the set; it removes the strings, as ICU4C
// since 70), strings "{ab}", nested sets with union (side by side), intersection "&" and difference "-", escapes
// (\uXXXX, \UXXXXXXXX, \x{...}, \xXX, \t and the others), and properties "[:Lu:]", "[:^L:]", "\p{Script=Greek}",
// "\P{Alpha}", resolved as ICU4C's applyPropertyAlias (also [:age=3.0:], the code points assigned in 3.0 or before, and
// the properties of strings, as [:Basic_Emoji:]); an unescaped "$" before "]" is U+FFFF (ICU4C's anchor). Not built:
// \N{name} (character names), case insensitivity (USET_CASE_INSENSITIVE). For other syntaxes (transliteration rules,
// decision 142), a set can be read from the middle of a text with a table of variables (ICU4C's SymbolTable).

/// The variables of a syntax that has sets inside it (ICU4C's SymbolTable): the rules of transliteration.
package protocol UnicodeSetSymbols {
    /// The name of a variable that starts at `at` (after its "$"), and where the name ends; nil when none starts there.
    func parseReference(_ text: [Unicode.Scalar], _ at: Int) -> (name: String, end: Int)?
    /// The set that a variable stands for, when it is a set.
    func lookupSet(_ name: String) -> UnicodeSet?
    /// The text of a variable's value, nil when the variable is not defined.
    func lookup(_ name: String) -> [Unicode.Scalar]?
}

import Core
import UnicodeProperties

/// A pattern that cannot be read: what is wrong, and where in the pattern (decision 152).
public struct UnicodeSetPatternError: Error, Sendable, Hashable {
    public let message: String
    /// The index in the pattern where reading stopped (the pattern's end index when the pattern ends too early).
    public let index: String.Index
}

/// The parser's error: where, as an offset in the Unicode scalars of the text that it reads. The public initializers
/// turn it into `UnicodeSetPatternError`; the rules of transliteration, which read sets inside their own text, take the
/// offset.
package struct PatternFailure: Error {
    package let message: String
    package let offset: Int
}

extension UnicodeSet {
    /// The set of a pattern, with the properties that the data tool gives the app (decision 144): for a pattern written as
    /// a literal, none (the tool ships the set itself); for a pattern made at run time, all of them.
    @_alwaysEmitIntoClient
    public init(pattern: String) throws {
        try self.init(pattern: pattern, resolved: UnicodeSetPatterns.table, properties: PropertySource.shipped)
    }

    /// The set of a pattern: from the sets that the data tool resolved for the app's literal patterns when the data has
    /// it (decision 144), else read with the properties of a source. Only for `init(pattern:)`, which is emitted into the
    /// app (decision 152: not public).
    @usableFromInline
    package init(pattern: String, resolved: UnicodeSetPatterns, properties: PropertySource) throws {
        let reader = TableReader(table: resolved.table, locales: resolved.locales, kind: 52, name: "unicodeset/patterns")
        if let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: TableReader.nameKey(pattern)) {
            let value = String(decoding: reader.largeValue(reference), as: UTF8.self)
            let fields = value.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
            if fields.count == 2, fields[0] == pattern, let set = try? UnicodeSet(pattern: String(fields[1]), properties: PropertySource([])) {
                self = set
                return
            }
        }
        try self.init(pattern: pattern, properties: properties)
    }

    /// The set of a pattern, with the properties of a source.
    public init(pattern: String, properties: PropertySource) throws {
        var parser = PatternParser(Array(pattern.unicodeScalars), properties)
        do {
            self = try parser.parseSet()
            parser.skipWhiteSpace()
            guard parser.at == parser.text.count else { throw parser.error("text after the set") }
        } catch let failure as PatternFailure {
            let index = pattern.unicodeScalars.index(pattern.startIndex, offsetBy: failure.offset)
            throw UnicodeSetPatternError(message: failure.message, index: index)
        }
    }

    /// The set of a pattern that starts at `at` in a longer text, with the variables of a syntax (ICU4C's
    /// UnicodeSet(pattern, ParsePosition, USET_IGNORE_SPACE, symbols)); `at` is moved past the set. A resolver gives
    /// the set of a property expression ("[:Greek:]", "\p{Lu}", by its text) when it has it ready, so that the
    /// properties are not read (transliteration's rules, decision 144).
    package init(pattern text: [Unicode.Scalar], at: inout Int, properties: PropertySource, symbols: (any UnicodeSetSymbols)?,
                 resolver: ((String) -> UnicodeSet?)? = nil) throws {
        var parser = PatternParser(text, properties)
        parser.at = at
        parser.symbols = symbols
        parser.resolver = resolver
        self = try parser.parseSet()
        at = parser.at
    }

    /// True when a set starts at `at` (ICU4C's resemblesPattern): "[" and one more character, "[:", "\\p{", "\\P{".
    package static func resemblesPattern(_ text: [Unicode.Scalar], _ at: Int) -> Bool {
        var parser = PatternParser(text, PropertySource([]))
        parser.at = at
        return (at + 1 < text.count && text[at] == "[") || parser.atProperty()
    }
}

struct PatternParser {
    let text: [Unicode.Scalar]
    let properties: PropertySource
    var at = 0
    var symbols: (any UnicodeSetSymbols)? = nil
    var resolver: ((String) -> UnicodeSet?)? = nil

    init(_ text: [Unicode.Scalar], _ properties: PropertySource) { (self.text, self.properties) = (text, properties) }

    func error(_ message: String) -> PatternFailure { PatternFailure(message: message, offset: at) }

    func peek(_ offset: Int = 0) -> UInt32? { at + offset < text.count ? text[at + offset].value : nil }

    static func isWhiteSpace(_ c: UInt32) -> Bool {
        (0x09...0x0D).contains(c) || c == 0x20 || c == 0x85 || c == 0x200E || c == 0x200F || c == 0x2028 || c == 0x2029
    }

    mutating func skipWhiteSpace() { while let c = peek(), PatternParser.isWhiteSpace(c) { at += 1 } }

    /// "[:", "\p{", "\P{" (ICU4C's resemblesPropertyPattern).
    func atProperty() -> Bool {
        guard let c = peek(), let d = peek(1) else { return false }
        return (c == 0x5B && d == 0x3A) || (c == 0x5C && (d == 0x70 || d == 0x50) && peek(2) == 0x7B) || (c == 0x5C && d == 0x4E && peek(2) == 0x7B)
    }

    func atSet() -> Bool { peek() == 0x5B || atProperty() }

    enum Element {
        case set(UnicodeSet)
        case character(UInt32)
    }

    /// The variable at "$" (moved past it): a set or one character; nil when no name follows the "$".
    mutating func variableElement() throws -> Element? {
        guard let symbols, let (name, end) = symbols.parseReference(text, at + 1) else { return nil }
        at = end
        if let set = symbols.lookupSet(name) { return .set(set) }
        guard let expression = symbols.lookup(name) else { throw error("an undefined variable $\(name)") }
        var inner = PatternParser(expression, properties)
        inner.resolver = resolver
        inner.skipWhiteSpace()
        if inner.atSet() {
            let value = try inner.parseSet()
            inner.skipWhiteSpace()
            guard inner.at == expression.count else { throw error("a variable that is not one set: $\(name)") }
            return .set(value)
        }
        let character = try inner.parseCharacter()
        inner.skipWhiteSpace()
        guard inner.at == expression.count else { throw error("a variable that is not one element: $\(name)") }
        return .character(character)
    }

    /// A variable of the symbol table ("$name"), which stands for a set or an element.
    func atVariable() -> Bool {
        guard peek() == 0x24, let symbols else { return false }
        return symbols.parseReference(text, at + 1) != nil
    }

    /// An unescaped "$" followed by "]" (after Pattern_White_Space): ICU4C's anchor, U+FFFF.
    func atAnchor() -> Bool {
        guard peek() == 0x24 else { return false }
        var k = 1
        while let c = peek(k), PatternParser.isWhiteSpace(c) { k += 1 }
        return peek(k) == 0x5D
    }

    mutating func parseSet() throws -> UnicodeSet {
        skipWhiteSpace()
        if atProperty() { return try parseProperty() }
        guard peek() == 0x5B else { throw error("a set must start with [") }
        at += 1
        skipWhiteSpace()
        var invert = false
        if peek() == 0x5E { invert = true; at += 1 }
        var set = UnicodeSet()
        var pending: UInt32? = nil          // a code point that may start a range
        var operation: UInt32? = nil        // "&" or "-" before a set
        var lastWasSet = false
        var items = 0
        while true {
            skipWhiteSpace()
            guard let c = peek() else { throw error("no ] at the end of the set") }
            if c == 0x5D {
                at += 1
                if let p = pending { set.insert(p...p) }
                if operation == 0x2D { set.insert(0x2D...0x2D) } else if operation != nil { throw error("& without a set after it") }
                break
            }
            var variable: UnicodeSet? = nil
            if c == 0x24, symbols != nil, let element = try variableElement() {
                // A variable: a set, or one element (ICU4C's Lexer::evaluateVariable).
                switch element {
                case .set(let value):
                    variable = value
                case .character(let character):
                    if let p = pending { set.insert(p...p) }
                    pending = character
                    lastWasSet = false
                    items += 1
                    continue
                }
            }
            if variable != nil || atSet() {
                let nested = try variable ?? parseSet()
                if let p = pending { set.insert(p...p); pending = nil }
                switch operation {
                case 0x26: set.formIntersection(nested)
                case 0x2D: set.subtract(nested)
                default:
                    if operation != nil { throw error("an operator") }
                    set.formUnion(nested)
                }
                operation = nil
                lastWasSet = true
                items += 1
                continue
            }
            if c == 0x26 {
                // "&" between 2 sets.
                at += 1
                skipWhiteSpace()
                guard lastWasSet, pending == nil, operation == nil, atSet() || atVariable() else { throw error("& must stand between 2 sets") }
                operation = 0x26
                continue
            }
            if c == 0x2D {
                at += 1
                skipWhiteSpace()
                let save = at
                var variableEnd: UInt32? = nil
                if pending != nil, atVariable(), case .character(let character)? = try variableElement() { variableEnd = character } else { at = save }
                if let p = pending, variableEnd != nil || (peek() != nil && peek() != 0x5D && !atSet() && !atVariable()) {
                    // A range (its end may be a variable of one character).
                    if variableEnd == nil && atAnchor() { throw error("a range to the anchor $") }
                    let end = try variableEnd ?? parseCharacter()
                    guard p <= end else { throw error("a range from a higher to a lower code point") }
                    set.insert(p...end)
                    pending = nil
                    lastWasSet = false
                    items += 1
                    continue
                }
                if lastWasSet && pending == nil && operation == nil && (atSet() || atVariable()) {
                    operation = 0x2D
                    continue
                }
                if items == 0 && pending == nil || peek() == 0x5D {
                    // A "-" at the start or at the end is the character.
                    if let p = pending { set.insert(p...p); pending = nil }
                    if peek() == 0x5D { operation = 0x2D } else { pending = 0x2D }
                    items += 1
                    continue
                }
                throw error("a - that is neither a range nor between 2 sets")
            }
            if operation != nil { throw error("an operator must be followed by a set") }
            if c == 0x7B {
                // A string.
                at += 1
                var string = String.UnicodeScalarView()
                while true {
                    guard let d = peek() else { throw error("no } at the end of the string") }
                    if d == 0x7D { at += 1; break }
                    if PatternParser.isWhiteSpace(d) { at += 1; continue }
                    guard let scalar = Unicode.Scalar(try parseCharacter()) else { throw error("a surrogate code point in a string") }
                    string.append(scalar)
                }
                if let p = pending { set.insert(p...p); pending = nil }
                set.insert(String(string))
                lastWasSet = false
                items += 1
                continue
            }
            if c == 0x5E || c == 0x5B {
                throw error("an unescaped syntax character")
            }
            let character: UInt32
            if atAnchor() {
                at += 1
                character = 0xFFFF
            } else {
                character = try parseCharacter()
            }
            if let p = pending { set.insert(p...p) }
            pending = character
            lastWasSet = false
            items += 1
        }
        if invert {
            set.complement()
            set.removeAllStrings()
        }
        return set
    }

    /// One character, with ICU4C's escapes; 😀 is one code point.
    mutating func parseCharacter() throws -> UInt32 {
        guard let c = peek() else { throw error("the end of the pattern") }
        at += 1
        guard c == 0x5C else { return c }
        guard let e = peek() else { throw error("a \\ at the end") }
        at += 1
        func hex(_ minimum: Int, _ maximum: Int) throws -> UInt32 {
            var value: UInt32 = 0, count = 0
            while count < maximum, let d = peek(), let digit = Int(String(Unicode.Scalar(d)!), radix: 16) {
                value = value << 4 | UInt32(digit)
                count += 1
                at += 1
            }
            guard count >= minimum else { throw error("a bad escape") }
            return value
        }
        var value: UInt32
        switch e {
        case 0x75: value = try hex(4, 4)
        case 0x55: value = try hex(8, 8)
        case 0x78:
            if peek() == 0x7B {
                at += 1
                value = try hex(1, 8)
                guard peek() == 0x7D else { throw error("no } after \\x{") }
                at += 1
            } else {
                value = try hex(1, 2)
            }
        case 0x61: value = 0x07
        case 0x62: value = 0x08
        case 0x65: value = 0x1B
        case 0x66: value = 0x0C
        case 0x6E: value = 0x0A
        case 0x72: value = 0x0D
        case 0x74: value = 0x09
        case 0x76: value = 0x0B
        default: value = e
        }
        guard value <= 0x10FFFF else { throw error("a code point above U+10FFFF") }
        // A lead surrogate followed by an escaped trail surrogate is one code point.
        if (0xD800...0xDBFF).contains(value), peek() == 0x5C, peek(1) == 0x75 {
            let save = at
            at += 2
            if let trail = try? hex(4, 4), (0xDC00...0xDFFF).contains(trail) {
                return 0x10000 + ((value - 0xD800) << 10) + (trail - 0xDC00)
            }
            at = save
        }
        return value
    }

    /// "[:name:]", "[:name=value:]", "[:^...:]", "\p{...}", "\P{...}".
    mutating func parseProperty() throws -> UnicodeSet {
        let start = at
        var invert = false
        var closing: [UInt32]
        if peek() == 0x5B {
            at += 2
            if peek() == 0x5E { invert = true; at += 1 }
            closing = [0x3A, 0x5D]
        } else {
            if peek(1) == 0x4E { throw error("character names (\\N{...}) are not built") }
            invert = peek(1) == 0x50
            at += 3
            closing = [0x7D]
        }
        var name = String.UnicodeScalarView(), value = String.UnicodeScalarView()
        var inValue = false
        while true {
            guard let c = peek() else { throw error("a property without its end") }
            if c == closing[0] && (closing.count == 1 || peek(1) == closing[1]) { at += closing.count; break }
            at += 1
            if c == 0x3D && !inValue { inValue = true; continue }
            if inValue { value.append(Unicode.Scalar(c)!) } else { name.append(Unicode.Scalar(c)!) }
        }
        if let resolver, let set = resolver(String(String.UnicodeScalarView(text[start..<at]))) { return set }
        var set = try propertySet(String(name), inValue ? String(value) : nil)
        if invert {
            set.complement()
            set.removeAllStrings()
        }
        return set
    }

    /// ICU4C's applyPropertyAlias and applyIntPropertyValue.
    func propertySet(_ name: String, _ value: String?) throws -> UnicodeSet {
        guard let names = properties.names else { throw error("no names of properties in the data") }
        let generalCategoryMask = Int(Property.generalCategoryMask.rawValue), script = Int(Property.script.rawValue)
        let scriptExtensions = Int(Property.scriptExtensions.rawValue), numericValue = Int(Property.numericValue.rawValue)
        let generalCategory = Int(Property.generalCategory.rawValue), age = Int(Property.age.rawValue)
        // The names data works with properties as Property; this parser with their numbers (ranges of UProperty).
        func valueNumber(_ name: String, of property: Int) -> Int? { names.value(named: name, of: Property(rawValue: Int32(property))!) }
        var property: Int
        var wanted: Int
        if let value {
            guard let p = names.property(named: name).map({ Int($0.rawValue) }) else { throw error("an unknown property: \(name)") }
            property = p == generalCategory ? generalCategoryMask : p
            switch property {
            case 0..<0x1000:
                // A binary property: yes or no.
                switch PropertyNames.loose(value) {
                case "y", "yes", "t", "true": wanted = 1
                case "n", "no", "f", "false": wanted = 0
                default: throw error("a value of a binary property: \(value)")
                }
            case 0x1000..<0x2000, generalCategoryMask:
                if let v = valueNumber(value, of: property) {
                    wanted = v
                } else if [0x1002, 0x1010, 0x1011].contains(property), let v = Double(value), v >= 0, v <= 255, v == v.rounded() {
                    wanted = Int(v)   // a combining class as a number
                } else {
                    throw error("an unknown value \(value) of \(name)")
                }
            case numericValue:
                guard let number = Double(value) else { throw error("a numeric value: \(value)") }
                guard let numbers = properties.numericValues else { throw error("no numeric values in the data") }
                var set = UnicodeSet()
                var start: UInt32? = nil
                for c in UInt32(0)...0x110000 {
                    let inside = c <= 0x10FFFF && numbers.value(c) == number
                    if inside, start == nil { start = c }
                    if !inside, let s = start { set.insert(s...(c - 1)); start = nil }
                }
                return set
            case scriptExtensions:
                guard let v = valueNumber(value, of: script) else { throw error("an unknown script: \(value)") }
                wanted = v
            case age:
                // Age: the code points assigned in that version or before (ICU4C's versionFilter). The version is read as
                // ICU4C's u_versionFromString: numbers separated by ".", up to the first that is not one ("x" is 0.0).
                guard let ages = properties.ages else { throw error("no ages in the data") }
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
                throw error("the property \(name) is not built")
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
                default: throw error("an unknown property: \(name)")
                }
            }
        }
        return try values(property, wanted)
    }

    /// The code points whose value of a property is the wanted one.
    func values(_ property: Int, _ wanted: Int) throws -> UnicodeSet {
        let generalCategoryMask = 0x2000, scriptExtensions = 0x7000
        if property < 0x1000 {
            guard let set = properties.set(property) else { throw error("no data for the property \(property)") }
            var result = UnicodeSet(list: set.ranges.flatMap { [$0.lowerBound, $0.upperBound + 1] })
            for string in set.strings { result.insert(string) }
            if wanted == 0 {
                result.complement()
                result.removeAllStrings()
            }
            return result
        }
        let map: CodePointMap
        let test: (Int) -> Bool
        if property == generalCategoryMask {
            guard let m = properties.map(0x1005) else { throw error("no data for the general category") }
            map = m
            test = { wanted & (1 << $0) != 0 }
        } else if property == scriptExtensions {
            guard let m = properties.map(0x100A), let extensions = properties.scriptExtensions else { throw error("no data for the script extensions") }
            var set = UnicodeSet()
            var start: UInt32? = nil
            for c in UInt32(0)...0x110000 {
                var inside = false
                if c <= 0x10FFFF {
                    if let scripts = extensions.scriptCodes(c) { inside = scripts.contains(wanted) } else { inside = m.value(c) == wanted }
                }
                if inside, start == nil { start = c }
                if !inside, let s = start { set.insert(s...(c - 1)); start = nil }
            }
            return set
        } else {
            guard let m = properties.map(property) else { throw error("no data for the property \(property)") }
            map = m
            test = { $0 == wanted }
        }
        var list: [UInt32] = []
        var inside = false
        for c in UInt32(0)...0x10FFFF where test(map.value(c)) != inside {
            list.append(c)
            inside.toggle()
        }
        if inside { list.append(0x110000) }
        return UnicodeSet(list: list)
    }
}
