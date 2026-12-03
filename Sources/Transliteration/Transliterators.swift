// The kinds of transliterators, ported from ICU4C 80 (decision 142): Transliterator::filteredTransliterate
// (translit.cpp), RuleBasedTransliterator (rbt.cpp), CompoundTransliterator (cpdtrans.cpp), AnyTransliterator
// (anytrans.cpp), and the built-in ones: Null, Remove, Lower, Upper, Title (casetrn.cpp, titletrn.cpp), NFC, NFD,
// NFKC, NFKD (nortrans.cpp), Hex escapes both ways (esctrn.cpp, unesctrn.cpp), BreakInternal (brktrans.cpp).
// Only non-incremental transliteration is built (ICU4C's transliterate(text)).

import Core
import UnicodeSets
import UnicodeProperties
import UnicodePropertyNames
import UnicodePropertySource
import CharacterNameRegistry
internal import Synchronization

/// What a transliterator does (ICU4C's subclasses of Transliterator): changes the text between pos.start and pos.limit.
class Body: @unchecked Sendable {
    func handle(_ text: inout [UInt32], _ pos: inout Position) { pos.start = pos.limit }
}

/// A transliterator: its identifier, its filter, and what it does.
final class Instance: @unchecked Sendable {
    let id: String
    let filter: UnicodeSet?
    let body: Body

    init(id: String, filter: UnicodeSet? = nil, body: Body) { (self.id, self.filter, self.body) = (id, filter, body) }

    func with(id: String) -> Instance { Instance(id: id, filter: filter, body: body) }

    func with(filter: UnicodeSet?) -> Instance { Instance(id: id, filter: filter, body: body) }

    /// Transliterator::filteredTransliterate, not incremental.
    func filtered(_ text: inout [UInt32], _ index: inout Position, rollback: Bool = false) {
        if filter == nil && !rollback {
            body.handle(&text, &index)
            return
        }
        var globalLimit = index.limit
        while true {
            if let filter {
                while index.start < globalLimit && !filter.contains(text[index.start]) { index.start += 1 }
                index.limit = index.start
                while index.limit < globalLimit && filter.contains(text[index.limit]) { index.limit += 1 }
            }
            if index.limit == index.start { break }
            let limit = index.limit
            body.handle(&text, &index)
            let delta = index.limit - limit
            if index.start != index.limit { index.start = index.limit }
            globalLimit += delta
            if filter == nil { break }
        }
        index.limit = globalLimit
    }

    /// Transliterator::transliterate(text): all of it.
    func transliterate(_ text: inout [UInt32]) {
        var pos = Position(contextStart: 0, contextLimit: text.count, start: 0, limit: text.count)
        filtered(&text, &pos, rollback: true)
    }
}

/// RuleBasedTransliterator: one pass of rules.
final class RuleBased: Body, @unchecked Sendable {
    let data: RuleData

    init(_ data: RuleData) { self.data = data }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        var loopCount = 0
        // ICU4C's guard against rules that never end (an empty match, "a* > x"): 16 passes for each code unit of the text in
        // UTF-16, which counts a scalar above U+FFFF twice (found 2026-11-25 by the rule monkey: "😀" gets 33 "x", not 17).
        var units = 0
        for index in pos.start..<pos.limit { units += text[index] > 0xFFFF ? 2 : 1 }
        let loopLimit = units << 4
        var segments = Segments(data.segmentCount)
        while pos.start < pos.limit && loopCount <= loopLimit && data.transliterate(&text, &pos, &segments) {
            loopCount += 1
        }
    }
}

/// CompoundTransliterator: the transliterators one after the other.
final class Compound: Body, @unchecked Sendable {
    let parts: [Instance]

    init(_ parts: [Instance]) { self.parts = parts }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        if parts.isEmpty {
            pos.start = pos.limit
            return
        }
        let compoundLimit = pos.limit, compoundStart = pos.start
        var delta = 0
        for part in parts {
            pos.start = compoundStart
            let limit = pos.limit
            if pos.start == pos.limit { break }
            part.filtered(&text, &pos)
            if pos.start != pos.limit { pos.start = pos.limit }
            delta += pos.limit - limit
        }
        pos.limit = compoundLimit + delta
    }
}

/// RemoveTransliterator: deletes the text.
final class Remove: Body, @unchecked Sendable {
    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        let length = pos.limit - pos.start
        text.removeSubrange(pos.start..<pos.limit)
        pos.contextLimit -= length
        pos.limit -= length
    }
}

/// Replaces each code point of the range by what a function gives, as ICU4C's case mapping transliterators do.
private func replaceEach(_ text: inout [UInt32], _ pos: inout Position, _ map: ([UInt32], Int) -> [UInt32]?) {
    var textPosition = pos.start
    while textPosition < pos.limit {
        let start = textPosition
        textPosition += 1
        if let replacement = map(text, start) {
            text.replaceSubrange(start..<textPosition, with: replacement)
            let delta = replacement.count - 1
            if delta != 0 {
                textPosition += delta
                pos.contextLimit += delta
                pos.limit += delta
            }
        }
    }
    pos.start = textPosition
}

/// LowercaseTransliterator and UppercaseTransliterator (root locale).
final class CaseMap: Body, @unchecked Sendable {
    let engine: Engine
    let upper: Bool

    init(_ engine: Engine, upper: Bool) {
        (self.engine, self.upper) = (engine, upper)
        if !upper { ["properties/Cased", "properties/CI"].forEach(engine.needs) }   // Final_Sigma
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        if pos.start >= pos.limit { return }
        let context = pos
        replaceEach(&text, &pos) { text, i in
            upper ? engine.upper(text[i]) : engine.lower(text, i, context.contextStart, context.contextLimit)
        }
    }
}

/// TitlecaseTransliterator (root locale): the first cased letter after a character that is neither cased nor
/// case-ignorable in title case, the others in lower case.
final class Title: Body, @unchecked Sendable {
    let engine: Engine

    init(_ engine: Engine) {
        self.engine = engine
        ["properties/Cased", "properties/CI"].forEach(engine.needs)
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        if pos.start >= pos.limit { return }
        var doTitle = true
        var start = pos.start - 1
        while start >= pos.contextStart {
            let type = engine.caseType(text[start])
            if type > 0 {
                doTitle = false
                break
            } else if type == 0 {
                break
            }
            start -= 1
        }
        let contextStart = pos.contextStart
        var textPosition = pos.start
        while textPosition < pos.limit {
            let cpStart = textPosition
            let c = text[textPosition]
            textPosition += 1
            let type = engine.caseType(c)
            let replacement = doTitle ? engine.title(c) : engine.lower(text, cpStart, contextStart, pos.contextLimit)
            doTitle = type == 0
            if let replacement {
                text.replaceSubrange(cpStart..<textPosition, with: replacement)
                let delta = replacement.count - 1
                if delta != 0 {
                    textPosition += delta
                    pos.contextLimit += delta
                    pos.limit += delta
                }
            }
        }
        pos.start = textPosition
    }
}

/// NormalizationTransliterator: NFC, NFD, NFKC, NFKD of the range (the segments between boundaries, normalized one by
/// one, give the same as the range at once).
final class Normalize: Body, @unchecked Sendable {
    let normalize: @Sendable (String) -> String

    init(_ normalize: @escaping @Sendable (String) -> String) { self.normalize = normalize }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        if pos.start >= pos.limit { return }
        let normalized = Chars.codePoints(normalize(Chars.string(text[pos.start..<pos.limit])))
        text.replaceSubrange(pos.start..<pos.limit, with: normalized)
        let delta = normalized.count - (pos.limit - pos.start)
        pos.limit += delta
        pos.contextLimit += delta
        pos.start = pos.limit
    }
}

// Decision 177.
/// Any-Name (ICU4C's UnicodeNameTransliterator): each character to "\\N{" its extended name "}". With
/// no names installed (UnicodeNames' CharacterNames.install()), as ICU4C with no name data: like Any-Null.
final class CharacterToName: Body, @unchecked Sendable {
    let names: CharacterNameHooks?

    init(_ names: CharacterNameHooks?) { self.names = names }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        guard let names else { pos.start = pos.limit; return }
        var cursor = pos.start, limit = pos.limit
        while cursor < limit {
            let replacement = Chars.codePoints("\\N{" + names.extendedName(text[cursor]) + "}")
            text.replaceSubrange(cursor..<(cursor + 1), with: replacement)
            cursor += replacement.count
            limit += replacement.count - 1
        }
        pos.contextLimit += limit - pos.limit
        pos.limit = limit
        pos.start = cursor
    }
}

// Decision 177.
/// Name-Any (ICU4C's NameUnicodeTransliterator): "\\N{name}" (white space allowed after the N and around
/// the brace, runs of white space in the name read as one space) to the character of an extended name; a name that is
/// not found stays as it is.
final class NameToCharacter: Body, @unchecked Sendable {
    let names: CharacterNameHooks?
    let legal: Set<UInt32>
    let maxLength: Int

    init(_ names: CharacterNameHooks?) {
        self.names = names
        let metrics = names?.nameCharacters()
        legal = metrics?.characters ?? []
        maxLength = (metrics?.maxLength ?? 0) + 1   // ICU4C: room for a trailing space
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        guard let names else { pos.start = pos.limit; return }
        var cursor = pos.start, limit = pos.limit
        var lookingForName = false
        var openPosition = -1
        var name: [UInt32] = []
        while cursor < limit {
            let c = text[cursor]
            if !lookingForName {
                // "\\N~{~": a backslash, N, white space, a brace, white space.
                if c == 0x5C {
                    openPosition = cursor
                    var i = cursor + 1
                    if i < limit && text[i] == 0x4E {
                        i += 1
                        while i < limit && Chars.isWhiteSpace(text[i]) { i += 1 }
                        if i < limit && text[i] == 0x7B {
                            i += 1
                            while i < limit && Chars.isWhiteSpace(text[i]) { i += 1 }
                            if i < limit {
                                lookingForName = true
                                name = []
                                cursor = i
                                continue
                            }
                        }
                    }
                }
                cursor += 1
                continue
            }
            if Chars.isWhiteSpace(c) {
                if !name.isEmpty && name.last != 0x20 {
                    name.append(0x20)
                    if name.count > maxLength { lookingForName = false }
                }
                cursor += 1
                continue
            }
            if c == 0x7D {
                var length = name.count
                if length > 0 && name[length - 1] == 0x20 { length -= 1 }
                if name[..<length].allSatisfy({ c in c < 0x80 && PatternInvariant.isInvariant(c) }),
                   let found = names.codePointOfExtendedName(String(String.UnicodeScalarView(name[..<length].compactMap(Unicode.Scalar.init)))) {
                    cursor += 1
                    text.replaceSubrange(openPosition..<cursor, with: [found])
                    let delta = cursor - openPosition - 1
                    cursor -= delta
                    limit -= delta
                }
                lookingForName = false
                openPosition = -1
                continue
            }
            if legal.contains(c) {
                name.append(c)
                if name.count >= maxLength { lookingForName = false }
                cursor += 1
            } else {
                // Not a character of names: read it again outside a name.
                lookingForName = false
            }
        }
        pos.contextLimit += limit - pos.limit
        pos.limit = limit
        pos.start = cursor
    }
}

/// ICU4C's invariant characters (uinvchar.h).
enum PatternInvariant {
    static func isInvariant(_ c: UInt32) -> Bool {
        (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A) || (c >= 0x30 && c <= 0x39) || [0x20, 0x22, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A,
         0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F, 0x5F].contains(c)
    }
}

/// The digits of a number in a radix, upper case, at least `minimum` of them (ICU_Utility::appendNumber).
private func digits(_ n: UInt32, _ radix: UInt32, _ minimum: Int) -> [UInt32] {
    var out: [UInt32] = []
    var n = n
    repeat {
        let d = n % radix
        out.append(d < 10 ? 0x30 + d : 0x41 + d - 10)
        n /= radix
    } while n > 0
    while out.count < minimum { out.append(0x30) }
    return out.reversed()
}

/// EscapeTransliterator: "U+263A", "☺", "&#x263A;" and the others.
final class Escape: Body, @unchecked Sendable {
    let prefix: [UInt32], suffix: [UInt32]
    let radix: UInt32, minimum: Int
    let supplementals: Bool
    let supplementalHandler: Escape?

    init(_ prefix: String, _ suffix: String, radix: UInt32, minimum: Int, supplementals: Bool, handler: Escape? = nil) {
        self.prefix = Chars.codePoints(prefix)
        self.suffix = Chars.codePoints(suffix)
        self.radix = radix
        self.minimum = minimum
        self.supplementals = supplementals
        supplementalHandler = handler
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        var start = pos.start, limit = pos.limit
        while start < limit {
            let c = text[start]
            var units: [UInt32]
            if c > 0xFFFF && !supplementals {
                // Java: the 2 surrogates, each escaped.
                let v = c - 0x10000
                units = prefix + digits(0xD800 + (v >> 10), radix, minimum) + suffix + prefix + digits(0xDC00 + (v & 0x3FF), radix, minimum) + suffix
            } else if c > 0xFFFF, let handler = supplementalHandler {
                units = handler.prefix + digits(c, handler.radix, handler.minimum) + handler.suffix
            } else {
                units = prefix + digits(c, radix, minimum) + suffix
            }
            text.replaceSubrange(start..<(start + 1), with: units)
            start += units.count
            limit += units.count - 1
        }
        pos.contextLimit += limit - pos.limit
        pos.limit = limit
        pos.start = start
    }
}

/// UnescapeTransliterator: the escapes of the forms of a spec back to code points.
final class Unescape: Body, @unchecked Sendable {
    /// prefix, suffix, radix, minimum and maximum digits.
    let forms: [(prefix: [UInt32], suffix: [UInt32], radix: Int, minimum: Int, maximum: Int)]
    let engine: Engine

    init(_ engine: Engine, _ forms: [(String, String, Int, Int, Int)]) {
        self.engine = engine
        ["properties/gc", "properties/nv"].forEach(engine.needs)   // the digits of any script (u_digit)
        self.forms = forms.map { (Chars.codePoints($0.0), Chars.codePoints($0.1), $0.2, $0.3, $0.4) }
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        var start = pos.start, limit = pos.limit
        while start < limit {
            for form in forms {
                var s = start
                var match = true
                for p in form.prefix {
                    if s >= limit || text[s] != p {
                        match = false
                        break
                    }
                    s += 1
                }
                guard match else { continue }
                var u: UInt32 = 0
                var count = 0
                while s < limit, let d = engine.digit(text[s], form.radix) {
                    s += 1
                    u = u &* UInt32(form.radix) &+ UInt32(d)
                    count += 1
                    if count == form.maximum { break }
                }
                guard count >= form.minimum else { continue }
                for p in form.suffix {
                    if s >= limit || text[s] != p {
                        match = false
                        break
                    }
                    s += 1
                }
                guard match else { continue }
                // A trail surrogate after a lead one makes one code point (as the UTF-16 units of ICU4C do).
                if (0xDC00...0xDFFF).contains(u), start > pos.start, (0xD800...0xDBFF).contains(text[start - 1]) {
                    let lead = text[start - 1]
                    text.replaceSubrange((start - 1)..<s, with: [0x10000 + ((lead - 0xD800) << 10) + (u - 0xDC00)])
                    limit -= s - start
                    start -= 1
                } else {
                    text.replaceSubrange(start..<s, with: [u])
                    limit -= s - start - 1
                }
                break
            }
            if start < limit { start += 1 }
        }
        pos.contextLimit += limit - pos.limit
        pos.limit = limit
        pos.start = start
    }
}

/// BreakTransliterator (Any-BreakInternal): a space between 2 letters or marks at a word boundary.
final class BreakInternal: Body, @unchecked Sendable {
    let engine: Engine

    init(_ engine: Engine) {
        self.engine = engine
        engine.needs("properties/gc")
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        let boundaries = engine.wordBoundaries(text)
        let preceding = boundaries.last { $0 < pos.start } ?? 0
        var inserts: [Int] = []
        for boundary in boundaries where boundary > preceding && boundary < pos.limit {
            if boundary == 0 { continue }
            guard engine.isLetterOrMark(text[boundary - 1]), boundary < text.count, engine.isLetterOrMark(text[boundary]) else { continue }
            inserts.append(boundary)
        }
        for boundary in inserts.reversed() { text.insert(0x20, at: boundary) }
        pos.contextLimit += inserts.count
        pos.limit += inserts.count
        pos.start = pos.limit
    }
}

/// AnyTransliterator: each run of a script through "<script>-<target>", made when first needed.
final class AnyScript: Body, @unchecked Sendable {
    let engine: Engine
    let target: String
    let targetScript: Int
    let cache = Mutex<[Int: Instance?]>([:])

    init(_ engine: Engine, target: String, targetScript: Int) {
        (self.engine, self.target, self.targetScript) = (engine, target, targetScript)
        engine.needs("properties/sc")
    }

    func transliterator(_ source: Int) -> Instance? {
        if source == targetScript || source < 0 { return nil }
        if let cached = cache.withLock({ $0[source] }) { return cached }
        let name = engine.scriptShortName(source)
        // ICU4C would then try "<script>-Latin;Latin-<target>", but with the error code of the first attempt still set,
        // so that attempt always fails: no pivot through Latin, as in ICU4C 80.
        let t = try? engine.createInstance(name + "-" + target, .forward)
        cache.withLock { $0[source] = t }
        return t
    }

    override func handle(_ text: inout [UInt32], _ pos: inout Position) {
        let allStart = pos.start
        var allLimit = pos.limit
        // ScriptRunIterator.
        var textLimit = pos.contextLimit
        var runLimit = pos.contextStart
        while runLimit != textLimit {
            var runStart = runLimit
            var script = -1
            while runStart > pos.contextStart {
                let s = engine.script(text[runStart - 1])
                if s == 0 || s == 1 { runStart -= 1 } else { break }
            }
            while runLimit < textLimit {
                let s = engine.script(text[runLimit])
                if s != 0 && s != 1 {
                    if script == -1 { script = s } else if s != script { break }
                }
                runLimit += 1
            }
            if runLimit <= allStart { continue }
            guard let t = transliterator(script) else {
                pos.start = runLimit
                continue
            }
            pos.start = max(allStart, runStart)
            pos.limit = min(allLimit, runLimit)
            let limit = pos.limit
            t.filtered(&text, &pos)
            let delta = pos.limit - limit
            allLimit += delta
            runLimit += delta
            textLimit += delta
            if runLimit >= allLimit { break }
        }
        pos.limit = allLimit
    }
}
