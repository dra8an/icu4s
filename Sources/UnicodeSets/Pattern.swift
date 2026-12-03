// The patterns of UnicodeSet (decision 133; the parser of ICU4C 80 and UTS #61 since decision 162), as ICU4C's applyPattern
// with its default option (Pattern_White_Space is ignored): "[abc]", ranges "a-z", "[^...]" (the code points that are not in the set; it removes the strings, as ICU4C
// since 70), strings "{ab}", nested sets with union (side by side), intersection "&" and difference "-", escapes
// (\uXXXX, \UXXXXXXXX, \x{...}, \xXX, \t and the others), and properties "[:Lu:]", "[:^L:]", "\p{Script=Greek}",
// "\P{Alpha}", resolved as ICU4C's applyPropertyAlias (also [:age=3.0:], the code points assigned in 3.0 or before, and
// the properties of strings, as [:Basic_Emoji:]); an unescaped "$" before "]" is U+FFFF (ICU4C's anchor). Not built:
// \N{name} (character names), case insensitivity (USET_CASE_INSENSITIVE). ICU4C 80's rules are in the parser below: "≠"
// in property queries, ranges first < last, at most 100 levels, no spaces in strings, the rules between elements. For other syntaxes (transliteration rules,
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

internal import Synchronization
import Core
import UnicodeProperties
import UnicodePropertyNames
import UnicodePropertySource
import CharacterNameRegistry

// Decision 152.
/// A pattern that cannot be read: what is wrong, and where in the pattern.
public struct UnicodeSetPatternError: Error, Sendable, Hashable {
    /// What is wrong, in English.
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

/// The inversion list of an enumerated property's value, made once (see `PatternParser.values`). Found by the address
/// of the property's data: the library's data stays where it is for the life of the program (the app's data symbols, and
/// TestSupport's LoadedData, which never frees its copies), as every value of the library that points into it assumes,
/// so an address is never another data's (the code review of 2026-11-29 asked).
final class KeptList: Sendable {
    let data: Int, property: Int, value: Int
    let list: [UInt32]
    init(data: Int, property: Int, value: Int, list: [UInt32]) { (self.data, self.property, self.value, self.list) = (data, property, value, list) }
    static let all = Mutex<[KeptList]>([])
}

extension UnicodeSet {
    // Decision 144.
    /// The set of a pattern, with the properties that the data tool gives the app: for a pattern written as
    /// a literal, none (the tool ships the set itself); for a pattern made at run time, all of them.
    @_alwaysEmitIntoClient
    public init(pattern: String) throws {
        try self.init(pattern: pattern, resolved: UnicodeSetPatterns.table, properties: PropertySource.shipped)
    }

    // Decisions 144 and 152 (not public).
    /// The set of a pattern: from the sets that the data tool resolved for the app's literal patterns when the data has
    /// it, else read with the properties of a source. Only for `init(pattern:)`, which is emitted into the app.
    @usableFromInline
    package init(pattern: String, resolved: UnicodeSetPatterns, properties: PropertySource) throws {
        let reader = TableReader(table: resolved.table, locales: resolved.locales, kind: 52, name: "unicodeset/patterns")
        if let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: TableReader.nameKey(pattern)) {
            let value = String(decoding: reader.largeValue(reference), as: UTF8.self)
            let fields = value.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
            // The pattern itself, by its bytes: patterns that differ only by normalization are other sets (code review,
            // 2026-11-29: String's == is canonical equivalence).
            if fields.count == 2, fields[0].utf8.elementsEqual(pattern.utf8),
               let set = try? UnicodeSet(pattern: String(fields[1]), properties: PropertySource([])) {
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

    // Decision 144.
    /// The set of a pattern that starts at `at` in a longer text, with the variables of a syntax (ICU4C's
    /// UnicodeSet(pattern, ParsePosition, USET_IGNORE_SPACE, symbols)); `at` is moved past the set. A resolver gives
    /// the set of a property expression ("[:Greek:]", "\p{Lu}", by its text) when it has it ready, so that the
    /// properties are not read (transliteration's rules).
    package init(pattern text: [Unicode.Scalar], at: inout Int, properties: PropertySource, symbols: (any UnicodeSetSymbols)?,
                 resolver: ((String) -> UnicodeSet?)? = nil) throws {
        var parser = PatternParser(text, properties)
        parser.at = at
        parser.symbols = symbols
        parser.resolver = resolver
        self = try parser.parseSet()
        at = parser.at
    }

    /// True when a set starts at `at` (ICU4C's resemblesPattern): "[" and one more character; or, with at least 5
    /// characters from `at`, "[:", "\\p", "\\P" or "\\N" (the set's parser then refuses "\\pL": a transliteration rule
    /// with it is an error, as in ICU4C; found 2026-11-25 by the rule monkey).
    package static func resemblesPattern(_ text: [Unicode.Scalar], _ at: Int) -> Bool {
        guard at + 1 < text.count else { return false }
        if text[at] == "[" { return true }
        guard at + 5 <= text.count, text[at] == "\\" else { return false }
        return text[at + 1] == "p" || text[at + 1] == "P" || text[at + 1] == "N"
    }
}

// Decision 162.
/// The parser of patterns, a port of ICU4C 80's (common/uniset_props.cpp: UnicodeSet::Lexer, parseUnicodeSet,
/// parseContent, parseMutation, parseSetOperations, parseElements; the grammar of UTS #61), so that the patterns that
/// it accepts and refuses are ICU4C 80's: at most 100 levels of nested sets, the property queries with
/// "≠", a range from a lower to a higher code point only, the lexical rules between elements, the string literals
/// without spaces, the escapes of u_unescapeAt in 12 UTF-16 units. Not built: named elements (\N{...}, question 4).
struct PatternParser {
    let text: [Unicode.Scalar]
    let properties: PropertySource
    /// The position: after the last token that the parser took.
    var at = 0
    var symbols: (any UnicodeSetSymbols)? = nil
    var resolver: ((String) -> UnicodeSet?)? = nil
    /// ICU4C's lexer: the token before `at`, the next one and the one after it.
    var behind: Token? = nil
    var ahead: Token? = nil
    var ahead2: Token? = nil
    /// The values of tokens that are not plain numbers, which the tokens name by index, so that a token is plain
    /// values (no copy code for it: the rule of CLAUDE.md).
    var sets: [UnicodeSet] = []
    var strings: [[Unicode.Scalar]] = []
    var failures: [PatternFailure] = []

    /// ICU4C's MAX_DEPTH.
    static let maximumDepth = 100

    init(_ text: [Unicode.Scalar], _ properties: PropertySource) { (self.text, self.properties) = (text, properties) }

    func error(_ message: String) -> PatternFailure { PatternFailure(message: message, offset: at) }
    func error(_ message: String, at offset: Int) -> PatternFailure { PatternFailure(message: message, offset: offset) }

    func peek(_ offset: Int = 0) -> UInt32? { at + offset < text.count ? text[at + offset].value : nil }

    /// Pattern_White_Space.
    static func isWhiteSpace(_ c: UInt32) -> Bool {
        (0x09...0x0D).contains(c) || c == 0x20 || c == 0x85 || c == 0x200E || c == 0x200F || c == 0x2028 || c == 0x2029
    }

    mutating func skipWhiteSpace() { while let c = peek(), PatternParser.isWhiteSpace(c) { at += 1 } }

    /// "[:", "\p{", "\P{", "\N{" (ICU4C's resemblesPropertyPattern), for resemblesPattern.
    func atProperty() -> Bool {
        guard let c = peek(), let d = peek(1) else { return false }
        return (c == 0x5B && d == 0x3A) || (c == 0x5C && (d == 0x70 || d == 0x50) && peek(2) == 0x7B) || (c == 0x5C && d == 0x4E && peek(2) == 0x7B)
    }

    // MARK: The lexer (ICU4C's UnicodeSet::Lexer; UTS #61's lexical elements).

    /// A token: plain values only. A set, a string or an error is an index into the parser's arrays.
    struct Token {
        enum Kind: UInt8 {
            /// [ ] - & ^ $ (ICU4C makes $ a set operator for its extensions); `value` is the character.
            case setOperator
            case literal
            case escaped
            /// A string literal of one code point ("{z}"): an element, also at the end of a range.
            case bracketed
            // Decision 177.
            /// A named element ("\N{LATIN SMALL LETTER A}"): an element, also at the end of a range.
            case named
            /// `value` is the index of the string in `strings`.
            case string
            /// A property query or a variable whose value is a set; `value` is the index in `sets`.
            case set
            case end
        }
        var kind: Kind
        var value: UInt32 = 0
        /// Where the token starts (after the white space before it) and where it ends in the text.
        var start: Int
        var end: Int
        /// An escape: the length of its text ("\x4" is 3) and the character after the "\", for the rules between
        /// elements; for a variable, its name's.
        var sourceLength = 0
        var sourceKind: UInt32 = 0
        /// An ill-formed token: 1 + the index of its error in `failures`, the error if the parser takes it.
        var failure = 0
        /// A variable's token: the rules between elements do not apply to it (ICU4C makes it "separated").
        var isVariable = false

        var isWellFormed: Bool { failure == 0 }

        func isSetOperator(_ c: UInt32) -> Bool { failure == 0 && kind == .setOperator && value == c }

        /// The code point of an element that can be the end of a range.
        var codePoint: UInt32? {
            guard failure == 0, kind == .literal || kind == .escaped || kind == .bracketed || kind == .named else { return nil }
            return value
        }
    }

    func set(of token: Token) -> UnicodeSet? { token.failure == 0 && token.kind == .set ? sets[Int(token.value)] : nil }
    func string(of token: Token) -> [Unicode.Scalar]? { token.failure == 0 && token.kind == .string ? strings[Int(token.value)] : nil }

    /// A token for an error.
    mutating func failed(_ message: String, at offset: Int, start: Int, end: Int) -> Token {
        failures.append(error(message, at: offset))
        return Token(kind: .end, start: start, end: end, failure: failures.count)
    }

    mutating func failed(_ failure: PatternFailure, start: Int, end: Int) -> Token {
        failures.append(failure)
        return Token(kind: .end, start: start, end: end, failure: failures.count)
    }

    mutating func lookahead() -> Token {
        if ahead == nil { ahead = nextToken(from: at, preceding: behind) }
        return ahead!
    }

    mutating func lookahead2() -> Token {
        if ahead2 == nil { ahead2 = nextToken(from: lookahead().end, preceding: ahead) }
        return ahead2!
    }

    mutating func advance() {
        at = lookahead().end
        behind = ahead
        ahead = ahead2
        ahead2 = nil
    }

    mutating func accept(_ c: UInt32) -> Bool {
        guard lookahead().isSetOperator(c) else { return false }
        advance()
        return true
    }

    /// The failure of the next token, else an error at it.
    mutating func unexpected(_ wanted: String) -> PatternFailure {
        let token = lookahead()
        return token.failure > 0 ? failures[token.failure - 1] : error("\(wanted) expected", at: token.start)
    }

    /// The value of a hexadecimal digit (not Int(_:radix:), whose generic code is 2 KB in an app).
    func hexValue(_ c: UInt32) -> UInt32? {
        switch c {
        case 0x30...0x39: return c - 0x30
        case 0x41...0x46: return c - 0x37
        case 0x61...0x66: return c - 0x57
        default: return nil
        }
    }

    func isHexDigit(_ c: UInt32) -> Bool { hexValue(c) != nil }

    /// The next token from a position (ICU4C's Lexer::nextToken), with the rules between a token and the one before it
    /// when no white space separates them (Implicit_Directional_Marks do not separate).
    mutating func nextToken(from position: Int, preceding: Token?) -> Token {
        var i = position
        var separated = false
        while i < text.count, PatternParser.isWhiteSpace(text[i].value) {
            if text[i].value != 0x200E && text[i].value != 0x200F { separated = true }
            i += 1
        }
        guard i < text.count else { return Token(kind: .end, start: i, end: i) }
        let token = scanToken(at: i)
        guard token.failure == 0, !separated, !token.isVariable, let preceding else { return token }
        let c = token.value
        if preceding.isSetOperator(0x5B) && token.kind == .literal && c == 0x3A {
            return failed("a [ before a : that does not start a property query", at: i, start: token.start, end: token.end)
        }
        if preceding.kind == .escaped {
            if (0xD800...0xDBFF).contains(preceding.value) && token.kind == .escaped && (0xDC00...0xDFFF).contains(c) {
                return failed("an escaped trail surrogate right after an escaped lead surrogate", at: i, start: token.start, end: token.end)
            }
            if preceding.sourceLength <= 3 && preceding.sourceLength >= 2 && token.kind == .literal {
                let kind = preceding.sourceKind
                if kind == 0x78 && isHexDigit(c) {
                    return failed("a hexadecimal digit right after a short \\x escape", at: i, start: token.start, end: token.end)
                }
                if (0x30...0x37).contains(kind) && (0x30...0x37).contains(c) {
                    return failed("an octal digit right after a short octal escape", at: i, start: token.start, end: token.end)
                }
            }
        }
        return token
    }

    /// One token at a position where no white space is.
    mutating func scanToken(at i: Int) -> Token {
        let first = text[i].value
        if (first == 0x5B || first == 0x5C) && i + 1 < text.count {
            let second = text[i + 1].value
            if first == 0x5C && second == 0x4E {
                // A named element (decision 177).
                switch scanNamedElement(at: i) {
                case .success(let (value, end)): return Token(kind: .named, value: value, start: i, end: end)
                case .failure(let failure): return failed(failure, start: i, end: min(i + 2, text.count))
                }
            }
            if (first == 0x5B && second == 0x3A) || (first == 0x5C && (second == 0x70 || second == 0x50)) {
                return scanPropertyQuery(at: i)
            }
        }
        if first == 0x24, let symbols, let (name, end) = symbols.parseReference(text, i + 1) {
            var token = variable(name, start: i, end: end, symbols: symbols)
            token.isVariable = true
            return token
        }
        switch first {
        case 0x5B, 0x26, 0x2D, 0x5D, 0x5E, 0x24:
            return Token(kind: .setOperator, value: first, start: i, end: i + 1)
        case 0x5C:
            guard let (value, end) = unescape(at: i + 1) else { return failed("a malformed escape", at: i, start: i, end: min(i + 2, text.count)) }
            return Token(kind: .escaped, value: value, start: i, end: end, sourceLength: end - i, sourceKind: i + 1 < end ? text[i + 1].value : 0)
        case 0x7B:
            return scanString(at: i)
        default:
            return Token(kind: .literal, value: first, start: i, end: i + 1)
        }
    }

    // Decision 177.
    /// A named element at "\\N" (ICU4C 80's scanNamedElementBrackets): "{name}", or with the code point in
    /// hexadecimal and the character before it, which must agree ("{0041:A:LATIN CAPITAL LETTER A}"). The name is a
    /// character name or a name alias (ICU4C's getCharacterByName), in invariant characters.
    func scanNamedElement(at i: Int) -> Result<(UInt32, Int), PatternFailure> {
        var j = i + 2
        guard j < text.count, text[j].value == 0x7B else { return .failure(error("\\N without {", at: i)) }
        j += 1
        var start = j
        var hex: UInt32? = nil, literal: UInt32? = nil
        while j < text.count {
            let c = text[j].value
            j += 1
            if c == 0x3A {
                if hex == nil {
                    guard j - 1 > start else { return .failure(error("\\N{:...} with no code point", at: i)) }
                    var value: UInt32 = 0
                    for k in start..<(j - 1) {
                        guard let digit = hexValue(text[k].value) else { return .failure(error("\\N{...} with a code point that is not hexadecimal", at: i)) }
                        value = value << 4 + digit
                        if value > 0x10FFFF { return .failure(error("\\N{...} with a code point above 10FFFF", at: i)) }
                    }
                    hex = value
                } else if literal == nil {
                    guard j - 1 - start == 1 else { return .failure(error("\\N{...} whose character is not one code point", at: i)) }
                    literal = text[start].value
                } else {
                    return .failure(error("\\N{...} with too many parts", at: i))
                }
                start = j
            } else if c == 0x7D {
                let name = text[start..<(j - 1)]
                guard name.allSatisfy({ PatternParser.isInvariant($0.value) }) else { return .failure(error("\\N{...} with a character that is not invariant", at: i)) }
                guard let names = installedCharacterNames else { return .failure(error("no character names: CharacterNames().install() (module UnicodeNames)", at: i)) }
                guard let found = names.codePoint(String(String.UnicodeScalarView(name))),
                      hex == nil || hex == found, literal == nil || literal == found else {
                    return .failure(error("an unknown character name", at: i))
                }
                return .success((found, j))
            }
        }
        return .failure(error("\\N{ without its end", at: i))
    }

    /// ICU4C's invariant characters (uinvchar.h): the letters, digits, space and " % & ' ( ) * + , - . / : ; < = > ? _.
    static func isInvariant(_ c: UInt32) -> Bool {
        (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A) || (c >= 0x30 && c <= 0x39) || [0x20, 0x22, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A,
         0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F, 0x5F].contains(c)
    }

    /// A variable of the symbol table ("$name", ICU4C's Lexer with symbols and evaluateVariable): a set, or the one
    /// lexical element of its text; variables are not expanded inside a variable.
    mutating func variable(_ name: String, start: Int, end: Int, symbols: any UnicodeSetSymbols) -> Token {
        let source = (end - start, end - start >= 2 ? text[start + 1].value : 0)
        if let set = symbols.lookupSet(name) {
            sets.append(set)
            return Token(kind: .set, value: UInt32(sets.count - 1), start: start, end: end, sourceLength: source.0, sourceKind: source.1)
        }
        guard let expression = symbols.lookup(name) else { return failed("an undefined variable $\(name)", at: start, start: start, end: end) }
        var inner = PatternParser(expression, properties)
        inner.resolver = resolver
        let first = inner.lookahead()
        if first.isSetOperator(0x5B) {
            do {
                let value = try inner.parseUnicodeSet(depth: 0)
                inner.skipWhiteSpace()
                guard inner.at == expression.count else { return failed("a variable that is not one set: $\(name)", at: start, start: start, end: end) }
                sets.append(value)
                return Token(kind: .set, value: UInt32(sets.count - 1), start: start, end: end, sourceLength: source.0, sourceKind: source.1)
            } catch {
                // A failure inside the variable's own text is placed at the variable here: its offset counts in that
                // text, not in this pattern (code review, 2026-11-29: "$v = '['; abc [$v] > q;" pointed into "$v =").
                let message = (error as? PatternFailure)?.message ?? "$\(name)"
                return failed(PatternFailure(message: message, offset: start), start: start, end: end)
            }
        }
        inner.advance()
        inner.skipWhiteSpace()
        guard inner.at == expression.count, first.failure == 0 else {
            // As above: the inner failure's message at the place of the variable.
            let message = first.failure > 0 ? inner.failures[first.failure - 1].message : "a variable that is not one element: $\(name)"
            return failed(PatternFailure(message: message, offset: start), start: start, end: end)
        }
        // The same element, at the place of the variable; its source is the variable's.
        var token = Token(kind: first.kind, value: first.value, start: start, end: end, sourceLength: source.0, sourceKind: source.1)
        switch first.kind {
        case .literal, .escaped, .bracketed, .named:
            return token
        case .string:
            strings.append(inner.strings[Int(first.value)])
            token.value = UInt32(strings.count - 1)
            return token
        case .set:
            sets.append(inner.sets[Int(first.value)])
            token.value = UInt32(sets.count - 1)
            return token
        default:
            return failed("a variable that is not one element: $\(name)", at: start, start: start, end: end)
        }
    }

    /// A string literal "{...}" (a bracketed element when it has one code point): escapes are read, \p and \P are
    /// errors, and so is unescaped white space (ICU4C 79 and 80: it was ignored before, it will mean itself in 81).
    mutating func scanString(at i: Int) -> Token {
        var scalars: [Unicode.Scalar] = []
        var j = i + 1
        while j < text.count {
            var value = text[j].value
            var escaped = false
            if value == 0x5C {
                guard j + 1 < text.count else { break }
                let after = text[j + 1].value
                if after == 0x4E {
                    // A named element in a string literal (decision 177).
                    switch scanNamedElement(at: j) {
                    case .success(let (v, end)):
                        value = v
                        j = end
                        escaped = true
                    case .failure(let failure):
                        return failed(failure, start: i, end: j + 2)
                    }
                } else {
                    if after == 0x70 || after == 0x50 { return failed("a property query in a string", at: j, start: i, end: j + 2) }
                    guard let (v, end) = unescape(at: j + 1) else { return failed("a malformed escape", at: j, start: i, end: j + 1) }
                    value = v
                    j = end
                    escaped = true
                }
            } else {
                if PatternParser.isWhiteSpace(value) { return failed("white space in a string literal", at: j, start: i, end: j + 1) }
                j += 1
            }
            if !escaped && value == 0x7D {
                if scalars.count == 1 { return Token(kind: .bracketed, value: scalars[0].value, start: i, end: j) }
                strings.append(scalars)
                return Token(kind: .string, value: UInt32(strings.count - 1), start: i, end: j)
            }
            guard let scalar = Unicode.Scalar(value) else {
                // Swift's strings have no lone surrogates; ICU4C's do (known-differences.md).
                return failed("a surrogate code point in a string", at: j, start: i, end: j)
            }
            scalars.append(scalar)
        }
        return failed("no } at the end of the string", at: i, start: i, end: text.count)
    }

    /// An escape after a "\" at `i` (ICU4C's u_unescapeAt, given 12 UTF-16 units as RuleCharacterIterator does):
    /// \uhhhh, \Uhhhhhhhh, \xhh, \x{h...}, 1 to 3 octal digits, \a \b \e \f \n \r \t \v, \cX; any other character
    /// stands for itself. An escaped lead surrogate and an escaped trail surrogate right after it, in the 12 units, are
    /// one code point.
    func unescape(at i: Int) -> (UInt32, Int)? {
        // The window: 12 UTF-16 units from i.
        var limit = i, units = 0
        while limit < text.count, units + text[limit].utf16.count <= 12 { units += text[limit].utf16.count; limit += 1 }
        return unescape(at: i, limit: limit)
    }

    func unescape(at start: Int, limit: Int) -> (UInt32, Int)? {
        guard start < limit else { return nil }
        var i = start
        let c = text[i].value
        i += 1
        var minimum = 0, maximum = 0, bits = 4, count = 0
        var result: UInt32 = 0
        var braces = false
        switch c {
        case 0x75: (minimum, maximum) = (4, 4)
        case 0x55: (minimum, maximum) = (8, 8)
        case 0x78:
            minimum = 1
            if i < limit && text[i].value == 0x7B { i += 1; braces = true; maximum = 8 } else { maximum = 2 }
        default:
            if (0x30...0x37).contains(c) { (minimum, maximum, count, bits, result) = (1, 3, 1, 3, c - 0x30) }
        }
        if minimum != 0 {
            var last: UInt32 = 0
            while i < limit && count < maximum {
                last = text[i].value
                let digit: UInt32
                if bits == 3 {
                    guard (0x30...0x37).contains(last) else { break }
                    digit = last - 0x30
                } else {
                    guard let d = hexValue(last) else { break }
                    digit = d
                }
                result = result << UInt32(bits) | digit
                i += 1
                count += 1
            }
            if count < minimum { return nil }
            if braces {
                guard i < limit, text[i].value == 0x7D else { return nil }
                i += 1
            }
            if result >= 0x110000 { return nil }
            // A lead surrogate: a trail surrogate as an escape right after it, in the window, joins it.
            if i < limit && (0xD800...0xDBFF).contains(result) && text[i].value == 0x5C && i + 1 < limit {
                if let (trail, end) = unescape(at: i + 1, limit: min(limit, i + 1 + 11)), (0xDC00...0xDFFF).contains(trail) {
                    return (0x10000 + ((result - 0xD800) << 10) + (trail - 0xDC00), end)
                }
            }
            return (result, i)
        }
        switch c {
        case 0x61: return (0x07, i)
        case 0x62: return (0x08, i)
        case 0x65: return (0x1B, i)
        case 0x66: return (0x0C, i)
        case 0x6E: return (0x0A, i)
        case 0x72: return (0x0D, i)
        case 0x74: return (0x09, i)
        case 0x76: return (0x0B, i)
        case 0x63 where i < limit:
            // \cX: control-X.
            return (text[i].value & 0x1F, i + 1)
        default:
            return (c, i)
        }
    }

    /// A property query at `i` ("[:...:]", "\p{...}", "\P{...}"; ICU4C's scanPropertyQueryAfterStart): an "=" or a "≠"
    /// before the value; "\P" or "[:^" negate it outside, "≠" inside, and both together are an error; escapes in it are
    /// skipped whole. The name and the value go to the properties as written (applyPropertyAlias matches them loosely).
    mutating func scanPropertyQuery(at i: Int) -> Token {
        let first = text[i].value, second = text[i + 1].value
        func failed(_ message: String, _ end: Int) -> Token { self.failed(message, at: i, start: i, end: end) }
        var j = i + 2
        guard j < text.count else { return failed("a property query without its end", j) }
        let third = text[j].value
        j += 1
        var exteriorlyNegated = false, interiorlyNegated = false
        var expressionStart = i + 2
        if first == 0x5C {
            guard third == 0x7B else { return failed("\\p without {", j) }
            exteriorlyNegated = second == 0x50
            expressionStart = j
        } else if third == 0x5E {
            exteriorlyNegated = true
            expressionStart = j
        }
        // The scan starts at the name's first character in each form ("[:" without "^" had already passed it, so a name
        // of one character before "=" was read whole: the code review of 2026-11-29).
        j = expressionStart
        guard j < text.count else { return failed("a property query without its end", j) }
        var penultimatePosition = j
        var penultimate = Int64(text[j].value)
        j += 1
        var operatorPosition: Int? = nil
        while j < text.count {
            let lastPosition = j
            var last = Int64(text[j].value)
            j += 1
            if penultimate == 0x5C {
                if last == 0x4E {
                    // A named element in a property query: read and checked, then skipped (ICU4C's scanNamedElementBrackets).
                    switch scanNamedElement(at: penultimatePosition) {
                    case .success(let (_, end)): j = end
                    case .failure(let failure): return self.failed(failure, start: i, end: j)
                    }
                } else {
                    // An escape: skip it whole.
                    guard let (_, end) = unescape(at: penultimatePosition + 1) else { return failed("a malformed escape in a property query", j) }
                    j = end
                }
                last = -1
            } else if operatorPosition == nil && last == 0x3D {
                operatorPosition = lastPosition
            } else if operatorPosition == nil && last == 0x2260 {
                if exteriorlyNegated { return failed("a property query negated twice", j) }
                interiorlyNegated = true
                operatorPosition = lastPosition
            } else if (first == 0x5B && penultimate == 0x3A && last == 0x5D) || (first == 0x5C && last == 0x7D) {
                let limit = first == 0x5B ? j - 2 : j - 1
                var value: String? = nil
                if let operatorPosition {
                    guard operatorPosition + 1 < limit else { return failed("a property query with an empty value", j) }
                    value = String(String.UnicodeScalarView(text[(operatorPosition + 1)..<limit]))
                }
                let name = String(String.UnicodeScalarView(text[expressionStart..<(operatorPosition ?? limit)]))
                var set: UnicodeSet
                if let resolver, let resolved = resolver(String(String.UnicodeScalarView(text[i..<j]))) {
                    set = resolved
                } else {
                    do {
                        set = try propertySet(name, value)
                    } catch {
                        return self.failed((error as? PatternFailure) ?? self.error("\(error)", at: i), start: i, end: j)
                    }
                    if exteriorlyNegated != interiorlyNegated {
                        set.complement()
                        set.removeAllStrings()
                    }
                }
                sets.append(set)
                return Token(kind: .set, value: UInt32(sets.count - 1), start: i, end: j)
            }
            penultimatePosition = lastPosition
            penultimate = last
        }
        return failed("a property query without its end", j)
    }

    // MARK: The grammar (ICU4C's parseUnicodeSet ... parseElements; UTS #61).

    /// A set at the position (the entry of the callers).
    mutating func parseSet() throws -> UnicodeSet { try parseUnicodeSet(depth: 0) }

    /// UnicodeSet ::= property-query | variable | "[" "^"? Content "]".
    mutating func parseUnicodeSet(depth: Int) throws -> UnicodeSet {
        if depth > PatternParser.maximumDepth { throw error("more than \(PatternParser.maximumDepth) levels of nested sets", at: lookahead().start) }
        var result: UnicodeSet
        var complement = false
        // The token first: lookahead() can add to `sets`, and set(of:) must read the array after that.
        let next = lookahead()
        if let set = set(of: next) {
            result = set
            advance()
        } else if accept(0x5B) {
            complement = accept(0x5E)
            result = try parseContent(depth: depth)
            guard accept(0x5D) else { throw unexpected("]") }
        } else {
            throw unexpected("a property query or [")
        }
        if complement {
            result.complement()
            result.removeAllStrings()
        }
        return result
    }

    /// Content: elements and set operations; a "-" at the start or the end is the character; a "$" at the end is
    /// ICU4C's anchor U+FFFF.
    mutating func parseContent(depth: Int) throws -> UnicodeSet {
        var result = UnicodeSet()
        if accept(0x2D) { result.insert(0x2D...0x2D) }
        while !lookahead().isWellFormed || lookahead().kind != .end {
            if accept(0x2D) {
                result.insert(0x2D...0x2D)
                return result
            }
            if lookahead().isSetOperator(0x24) && lookahead2().isSetOperator(0x5D) {
                advance()
                result.insert(0xFFFF...0xFFFF)
                return result
            }
            if lookahead().isSetOperator(0x5D) { return result }
            try parseMutation(&result, depth: depth)
        }
        return result
    }

    mutating func parseMutation(_ result: inout UnicodeSet, depth: Int) throws {
        let next = lookahead()
        if next.isSetOperator(0x5B) || set(of: next) != nil {
            try parseSetOperations(&result, depth: depth)
        } else {
            result.formUnion(try parseElements())
        }
    }

    /// A set and what follows it: "&" set, "-" set (left to right).
    /// The operations apply to the whole content before them, left to right (ICU4C: SetOperation ::= ElementList
    /// UnicodeSet | SetOperation & UnicodeSet | SetOperation - UnicodeSet), so "[a[b]&[a]]" is [a].
    mutating func parseSetOperations(_ result: inout UnicodeSet, depth: Int) throws {
        result.formUnion(try parseUnicodeSet(depth: depth + 1))
        while true {
            if accept(0x26) {
                result.formIntersection(try parseUnicodeSet(depth: depth + 1))
            } else if lookahead().isSetOperator(0x2D) {
                if lookahead2().isSetOperator(0x5D) { return }   // the "-" is the character
                advance()
                result.subtract(try parseUnicodeSet(depth: depth + 1))
            } else {
                return
            }
        }
    }

    /// Elements: a string literal, an element, or a range "first-last" with first < last ("$" is ICU4C's extension).
    mutating func parseElements() throws -> UnicodeSet {
        let next = lookahead()
        if let string = string(of: next) {
            advance()
            var set = UnicodeSet()
            set.insert(String(String.UnicodeScalarView(string)))
            return set
        }
        let first: UInt32
        if lookahead().isSetOperator(0x24) {
            first = 0x24
        } else if let c = lookahead().codePoint {
            first = c
        } else {
            throw unexpected("an element or a string")
        }
        advance()
        guard lookahead().isSetOperator(0x2D), !lookahead2().isSetOperator(0x5D) else { return UnicodeSet(first...first) }
        advance()
        let last: UInt32
        if lookahead().isSetOperator(0x24) {
            if lookahead2().isSetOperator(0x5D) { throw error("a range that ends in the anchor $", at: lookahead().start) }
            last = 0x24
        } else if let c = lookahead().codePoint {
            last = c
        } else {
            throw unexpected("the end of a range")
        }
        guard first < last else { throw error("a range from a code point to a lower or the same one", at: lookahead().start) }
        advance()
        return UnicodeSet(first...last)
    }

    /// A number as ICU4C reads one in a property query (uprv_strtod): white space before it, none after it.
    static func number(_ text: String) -> Double? {
        Double(String(text.drop { $0 == " " || ("\t"..."\r").contains($0) }))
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
                // A binary property: yes or no (the names of PropertyNames).
                guard let v = valueNumber(value, of: property) else { throw error("a value of a binary property: \(value)") }
                wanted = v
            case 0x1000..<0x2000, generalCategoryMask:
                if let v = valueNumber(value, of: property) {
                    wanted = v
                } else if [0x1002, 0x1010, 0x1011].contains(property), let v = PatternParser.number(value), v >= 0, v <= 255, v == v.rounded() {
                    wanted = Int(v)   // a combining class as a number
                } else {
                    throw error("an unknown value \(value) of \(name)")
                }
            case 0x4005:
                // Name (decision 177): the character of a name or a name alias (ICU4C's getCharacterByName).
                guard let names = installedCharacterNames else { throw error("no character names: CharacterNames().install() (module UnicodeNames)") }
                guard let c = names.codePoint(value) else { throw error("an unknown character name: \(value)") }
                return UnicodeSet(c...c)
            case numericValue:
                guard let number = PatternParser.number(value) else { throw error("a numeric value: \(value)") }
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
        // The list of an enumerated property's value is made once for each data (S2, 2026-11-28: it was made from the
        // property's trie for every pattern, 10× ICU4C, which keeps the set of each property and value after its first
        // use: CharacterProperties). Found by the address of the property's data, the property and the value.
        let data = properties.tableAddress(property == generalCategoryMask ? 0x1005 : property == scriptExtensions ? 0x100A : property)
        if let data, let list = KeptList.all.withLock({ $0.first { $0.data == data && $0.property == property && $0.value == wanted }?.list }) {
            return UnicodeSet(list: list)
        }
        guard let list = listOfValue(property, wanted) else {
            throw error(property == generalCategoryMask ? "no data for the general category"
                        : property == scriptExtensions ? "no data for the script extensions" : "no data for the property \(property)")
        }
        // A bound, for patterns made at run time with many values (a few dozen in the patterns of an app).
        if let data { KeptList.all.withLock { if $0.count < 512 { $0.append(KeptList(data: data, property: property, value: wanted, list: list)) } } }
        return UnicodeSet(list: list)
    }

    /// The inversion list of the code points whose value of an enumerated property is the wanted one (nil: no data).
    func listOfValue(_ property: Int, _ wanted: Int) -> [UInt32]? {
        let generalCategoryMask = 0x2000, scriptExtensions = 0x7000
        let map: CodePointMap
        let test: (Int) -> Bool
        if property == generalCategoryMask {
            guard let m = properties.map(0x1005) else { return nil }
            map = m
            test = { wanted & (1 << $0) != 0 }
        } else if property == scriptExtensions {
            guard let m = properties.map(0x100A), let extensions = properties.scriptExtensions else { return nil }
            var list: [UInt32] = []
            var inside = false
            for c in UInt32(0)...0x110000 {
                var now = false
                if c <= 0x10FFFF {
                    if let scripts = extensions.scriptCodes(c) { now = scripts.contains(wanted) } else { now = m.value(c) == wanted }
                }
                if now != inside {
                    list.append(c)
                    inside = now
                }
            }
            return list
        } else {
            guard let m = properties.map(property) else { return nil }
            map = m
            test = { $0 == wanted }
        }
        // By runs of one value (S2, 2026-11-24: a lookup of every code point, 15 ms for a set).
        var list: [UInt32] = []
        var inside = false
        map.forEachRun { first, _, value in
            if test(value) != inside {
                list.append(first)
                inside.toggle()
            }
        }
        if inside { list.append(0x110000) }
        return list
    }
}
