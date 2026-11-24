// The identifiers of transliterators, ported from ICU4C 80's i18n/tridpars.cpp (TransliteratorIDParser, decision 142):
// "Source-Target/Variant", a filter before it ("[a-z] Latin-Greek"), the inverse in parentheses ("Lower(Upper)"),
// compound identifiers separated by ";" with a global filter at the start or, in parentheses, at the end.

import Core
import UnicodeSets

/// The direction of a transliterator (ICU4C's UTransDirection).
public enum TransliterationDirection: Sendable, Hashable {
    /// As the identifier says: Latin-Greek turns Latin into Greek.
    case forward
    /// The other way: Latin-Greek in reverse turns Greek into Latin.
    case reverse
}

/// The parts of one identifier (ICU4C's TransliteratorIDParser::Specs).
struct Specs {
    var source: String
    var target: String
    var variant: String
    var sawSource: Bool
    var filter: String
}

/// One identifier of a compound one (ICU4C's TransliteratorIDParser::SingleID).
struct SingleID {
    var canonID: String
    var basicID: String
    var filter: String = ""
}

let idDelimiter: UInt32 = 0x3B, targetSeparator: UInt32 = 0x2D, variantSeparator: UInt32 = 0x2F
let openReverse: UInt32 = 0x28, closeReverse: UInt32 = 0x29

extension Engine {
    /// ICU_Utility::parseUnicodeIdentifier.
    func parseUnicodeIdentifier(_ text: [UInt32], _ at: inout Int) -> String {
        var p = at
        var name: [UInt32] = []
        while p < text.count {
            let c = text[p]
            if name.isEmpty {
                guard isIDStart(c) else { return "" }
            } else if !isIDPart(c) {
                break
            }
            name.append(c)
            p += 1
        }
        at = p
        return Chars.string(name)
    }

    /// A set at `at` (ICU4C's UnicodeSet(id, ParsePosition, USET_IGNORE_SPACE, nullptr)): the set and where it ends.
    func parseSet(_ text: [UInt32], _ at: Int) -> (UnicodeSet, Int)? {
        var end = at
        guard let set = try? UnicodeSet(pattern: Chars.scalars(text), at: &end, properties: properties, symbols: nil, resolver: resolvedSet) else { return nil }
        return (set, end)
    }

    /// TransliteratorIDParser::parseFilterID(id, pos, allowFilter).
    func parseFilterSpecs(_ id: [UInt32], _ pos: inout Int, allowFilter: Bool) -> Specs? {
        var first = "", source = "", target = "", variant = "", filter = ""
        var delimiter: UInt32 = 0
        var specCount = 0
        let start = pos
        while true {
            Chars.skipWhiteSpace(id, &pos)
            if pos == id.count { break }
            if allowFilter && filter.isEmpty && UnicodeSet.resemblesPattern(Chars.scalars(id), pos) {
                guard let (_, end) = parseSet(id, pos) else {
                    pos = start
                    return nil
                }
                filter = Chars.string(id[pos..<end])
                pos = end
                continue
            }
            if delimiter == 0 {
                let c = id[pos]
                if (c == targetSeparator && target.isEmpty) || (c == variantSeparator && variant.isEmpty) {
                    delimiter = c
                    pos += 1
                    continue
                }
            }
            if delimiter == 0 && specCount > 0 { break }
            let spec = parseUnicodeIdentifier(id, &pos)
            if spec.isEmpty { break }
            switch delimiter {
            case 0: first = spec
            case targetSeparator: target = spec
            default: variant = spec
            }
            specCount += 1
            delimiter = 0
        }
        if !first.isEmpty {
            if target.isEmpty { target = first } else { source = first }
        }
        if source.isEmpty && target.isEmpty {
            pos = start
            return nil
        }
        var sawSource = true
        if source.isEmpty {
            source = "Any"
            sawSource = false
        }
        if target.isEmpty { target = "Any" }
        return Specs(source: source, target: target, variant: variant, sawSource: sawSource, filter: filter)
    }

    /// TransliteratorIDParser::parseFilterID(id, pos): the identifier of a function of rules ("&Any-Upper(...)").
    func parseFilterID(_ id: [UInt32], _ pos: inout Int) -> SingleID? {
        let start = pos
        guard let specs = parseFilterSpecs(id, &pos, allowFilter: true) else {
            pos = start
            return nil
        }
        var single = specsToID(specs, .forward)
        single.filter = specs.filter
        return single
    }

    /// TransliteratorIDParser::parseSingleID.
    func parseSingleID(_ id: [UInt32], _ pos: inout Int, _ direction: TransliterationDirection) -> SingleID? {
        let start = pos
        var specsA: Specs? = nil, specsB: Specs? = nil
        var sawParen = false
        for pass in 1...2 {
            if pass == 2 {
                specsA = parseFilterSpecs(id, &pos, allowFilter: true)
                if specsA == nil {
                    pos = start
                    return nil
                }
            }
            if Chars.parseChar(id, &pos, openReverse) {
                sawParen = true
                if !Chars.parseChar(id, &pos, closeReverse) {
                    specsB = parseFilterSpecs(id, &pos, allowFilter: true)
                    if specsB == nil || !Chars.parseChar(id, &pos, closeReverse) {
                        pos = start
                        return nil
                    }
                }
                break
            }
        }
        var single: SingleID
        if sawParen {
            if direction == .forward {
                let b = specsToID(specsB, .forward)
                single = specsToID(specsA, .forward)
                single.canonID += "(" + b.canonID + ")"
                if let specsA { single.filter = specsA.filter }
            } else {
                let a = specsToID(specsA, .forward)
                single = specsToID(specsB, .forward)
                single.canonID += "(" + a.canonID + ")"
                if let specsB { single.filter = specsB.filter }
            }
        } else {
            let specs = specsA!
            if direction == .forward {
                single = specsToID(specs, .forward)
            } else {
                single = specsToSpecialInverse(specs) ?? specsToID(specs, .reverse)
            }
            single.filter = specs.filter
        }
        return single
    }

    /// TransliteratorIDParser::parseGlobalFilter. withParens: -1 either, 0 without, 1 with; on return what was seen.
    func parseGlobalFilter(_ id: [UInt32], _ pos: inout Int, _ direction: TransliterationDirection, _ withParens: inout Int,
                           _ canonID: inout String?) -> UnicodeSet? {
        let start = pos
        if withParens == -1 {
            withParens = Chars.parseChar(id, &pos, openReverse) ? 1 : 0
        } else if withParens == 1 {
            if !Chars.parseChar(id, &pos, openReverse) {
                pos = start
                return nil
            }
        }
        Chars.skipWhiteSpace(id, &pos)
        guard UnicodeSet.resemblesPattern(Chars.scalars(id), pos) else { return nil }
        guard let (filter, end) = parseSet(id, pos) else {
            pos = start
            return nil
        }
        var pattern = Chars.string(id[pos..<end])
        pos = end
        if withParens == 1 && !Chars.parseChar(id, &pos, closeReverse) {
            pos = start
            return nil
        }
        if let id = canonID {
            if direction == .forward {
                if withParens == 1 { pattern = "(" + pattern + ")" }
                canonID = id + pattern + ";"
            } else {
                if withParens == 0 { pattern = "(" + pattern + ")" }
                canonID = pattern + ";" + id
            }
        }
        return filter
    }

    /// TransliteratorIDParser::parseCompoundID.
    func parseCompoundID(_ id: [UInt32], _ direction: TransliterationDirection) -> (canonID: String, list: [SingleID], globalFilter: UnicodeSet?)? {
        var pos = 0
        var withParens = 0
        var list: [SingleID] = []
        var globalFilter: UnicodeSet? = nil
        var canon: String? = ""
        if let filter = parseGlobalFilter(id, &pos, direction, &withParens, &canon) {
            if !Chars.parseChar(id, &pos, idDelimiter) {
                canon = ""
                pos = 0
            }
            if direction == .forward { globalFilter = filter }
        }
        var sawDelimiter = true
        while true {
            guard let single = parseSingleID(id, &pos, direction) else { break }
            if direction == .forward { list.append(single) } else { list.insert(single, at: 0) }
            if !Chars.parseChar(id, &pos, idDelimiter) {
                sawDelimiter = false
                break
            }
        }
        guard !list.isEmpty else { return nil }
        var canonID = canon ?? ""
        canonID += list.map(\.canonID).joined(separator: ";")
        if sawDelimiter {
            withParens = 1
            var c: String? = canonID
            if let filter = parseGlobalFilter(id, &pos, direction, &withParens, &c) {
                _ = Chars.parseChar(id, &pos, idDelimiter)
                if direction == .reverse { globalFilter = filter }
            }
            canonID = c ?? canonID
        }
        Chars.skipWhiteSpace(id, &pos)
        guard pos == id.count else { return nil }
        return (canonID, list, globalFilter)
    }

    /// TransliteratorIDParser::specsToID.
    func specsToID(_ specs: Specs?, _ direction: TransliterationDirection) -> SingleID {
        guard let specs else { return SingleID(canonID: "", basicID: "") }
        var buffer = "", basicPrefix = ""
        if direction == .forward {
            if specs.sawSource { buffer += specs.source + "-" } else { basicPrefix = specs.source + "-" }
            buffer += specs.target
        } else {
            buffer += specs.target + "-" + specs.source
        }
        if !specs.variant.isEmpty { buffer += "/" + specs.variant }
        let basicID = basicPrefix + buffer
        if !specs.filter.isEmpty { buffer = specs.filter + buffer }
        return SingleID(canonID: buffer, basicID: basicID)
    }

    /// TransliteratorIDParser::specsToSpecialInverse: the inverse of "Any-Upper" is "Any-Lower", and so on.
    func specsToSpecialInverse(_ specs: Specs) -> SingleID? {
        guard specs.source.lowercased() == "any", let inverse = specialInverse(specs.target) else { return nil }
        var buffer = specs.filter
        if specs.sawSource { buffer += "Any-" }
        buffer += inverse
        var basicID = "Any-" + inverse
        if !specs.variant.isEmpty {
            buffer += "/" + specs.variant
            basicID += "/" + specs.variant
        }
        return SingleID(canonID: buffer, basicID: basicID)
    }

    /// TransliteratorIDParser::IDtoSTV.
    static func idToSTV(_ id: String) -> (source: String, target: String, variant: String, sawSource: Bool) {
        let chars = Array(id.unicodeScalars)
        let sep = chars.firstIndex(of: "-")
        let v = chars.firstIndex(of: "/") ?? chars.count
        func s(_ r: Range<Int>) -> String { String(String.UnicodeScalarView(chars[r])) }
        var source = "Any", target = "", variant = "", sawSource = false
        if let sep {
            if sep < v {
                if sep > 0 { source = s(0..<sep); sawSource = true }
                target = s((sep + 1)..<v)
                variant = s(v..<chars.count)
            } else {
                if v > 0 { source = s(0..<v); sawSource = true }
                variant = s(v..<sep)
                target = s((sep + 1)..<chars.count)
            }
        } else {
            target = s(0..<v)
            variant = s(v..<chars.count)
        }
        if !variant.isEmpty { variant.removeFirst() }
        return (source, target, variant, sawSource)
    }

    /// TransliteratorIDParser::STVtoID.
    static func stvToID(_ source: String, _ target: String, _ variant: String) -> String {
        var id = source.isEmpty ? "Any" : source
        id += "-" + target
        if !variant.isEmpty { id += "/" + variant }
        return id
    }
}
