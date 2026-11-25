// The case properties of ICU4C and the mappings of one code point, ported from ICU4C 80's common/ucase.h and ucase.cpp:
// the 16-bit properties word in a UTrie2, the exceptions with their optional slots, the simple and the full mappings, the
// conditions of SpecialCasing (Final_Sigma, After_I, After_Soft_Dotted, More_Above, Before_Dot) and the languages with
// rules of their own (Turkish and Azeri, Lithuanian, Greek, Dutch, Armenian). The data is ICU4C's own (the kind casemap,
// DataBuild/kind_casemap.py). Decision 127.

import Core

/// The languages whose case mappings differ (UCASE_LOC_* of ICU4C).
enum CaseLocale: Sendable {
    case root, turkish, lithuanian, greek, dutch, armenian

    /// ucase_getCaseLocale of ICU4C: by the language of the locale identifier, in any case (read from its UTF-8, with no
    /// new string).
    init(_ identifier: String) {
        var key: UInt32 = 0
        var length = 0
        for byte in identifier.utf8 {
            if byte == 0x2D || byte == 0x5F || byte == 0x40 { break }
            length += 1
            if length > 3 { self = .root; return }
            key = key << 8 | UInt32(byte >= 0x41 && byte <= 0x5A ? byte | 0x20 : byte)
        }
        switch key {
        case 0x7472, 0x747572, 0x617A, 0x617A65: self = .turkish        // tr, tur, az, aze
        case 0x6C74, 0x6C6974: self = .lithuanian                        // lt, lit
        case 0x656C, 0x656C6C: self = .greek                             // el, ell
        case 0x6E6C, 0x6E6C64: self = .dutch                             // nl, nld
        case 0x6879, 0x687965: self = .armenian                          // hy, hye
        default: self = .root
        }
    }
}

/// The result of a full mapping: the code point unchanged, another code point, or a text (UTF-16 units of ICU4C's data or
/// of the special cases).
enum CaseResult {
    case unchanged
    case code(UInt32)
    case text([UInt32])
}

/// The text around a code point, for the conditions of SpecialCasing (UCaseContextIterator of ICU4C).
struct CaseContext {
    let text: [UInt32]
    /// The code point being mapped is text[start..<limit].
    var start: Int
    var limit: Int
    /// The context does not reach before `lower` nor from `upper` on (the whole text, for ICU4C's string functions).
    let lower: Int
    let upper: Int
}

/// ICU4C's case properties, read in place in the data (only pointers and numbers).
package struct CaseProperties: @unchecked Sendable {
    let trie: UTrie2
    let base: UnsafeRawPointer
    let exceptionsAt: Int
    let unfoldAt: Int

    init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        func u32(_ at: Int) -> Int { Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        self.base = base
        trie = UTrie2(UnsafeRawBufferPointer(start: base + u32(0), count: u32(4)))
        exceptionsAt = u32(8)
        unfoldAt = u32(16)
    }

    // ------------------------------------------------------------ the properties word and the exceptions

    static let typeMask: UInt16 = 3
    static let lower: UInt16 = 1, upper: UInt16 = 2, title: UInt16 = 3
    static let ignorable: UInt16 = 4
    static let exception: UInt16 = 8
    static let dotMask: UInt16 = 0x60
    static let softDotted: UInt16 = 0x20, above: UInt16 = 0x40, otherAccent: UInt16 = 0x60

    // The slots of an exception (UCASE_EXC_*).
    static let slotLower = 0, slotFold = 1, slotUpper = 2, slotTitle = 3, slotDelta = 4, slotFullMappings = 7
    static let doubleSlots: UInt16 = 0x100, noSimpleCaseFolding: UInt16 = 0x200, deltaIsNegative: UInt16 = 0x400
    static let conditionalSpecial: UInt16 = 0x4000, conditionalFold: UInt16 = 0x8000

    /// The number of bits set in each byte: the offset of a slot (flagsOffset of ICU4C).
    static let flagsOffset: [UInt8] = (0..<256).map { UInt8($0.nonzeroBitCount) }

    @inline(__always)
    func props(_ c: UInt32) -> UInt16 { UInt16(truncatingIfNeeded: trie.get(c)) }

    @inline(__always)
    func exc(_ index: Int) -> UInt16 { UInt16(littleEndian: base.loadUnaligned(fromByteOffset: exceptionsAt + 2 * index, as: UInt16.self)) }

    /// The 9-bit signed delta of a properties word without an exception.
    @inline(__always)
    static func delta(_ props: UInt16) -> Int32 { Int32(Int16(bitPattern: props) >> 7) }

    @inline(__always)
    static func hasSlot(_ excWord: UInt16, _ slot: Int) -> Bool { excWord & UInt16(1 << slot) != 0 }

    /// GET_SLOT_VALUE of ICU4C: the value of a slot, and the index of its (last) unit. `first` is the index after the word.
    @inline(__always)
    func slot(_ excWord: UInt16, _ slot: Int, _ first: Int) -> (value: UInt32, at: Int) {
        let offset = Int(CaseProperties.flagsOffset[Int(excWord & UInt16((1 << slot) - 1))])
        if excWord & CaseProperties.doubleSlots == 0 {
            return (UInt32(exc(first + offset)), first + offset)
        }
        let at = first + 2 * offset
        return (UInt32(exc(at)) << 16 | UInt32(exc(at + 1)), at + 1)
    }

    /// The type of a code point: none, lower, upper, title.
    @inline(__always)
    func type(_ c: UInt32) -> UInt16 { props(c) & CaseProperties.typeMask }

    /// The type, with the bit "case-ignorable" (4).
    @inline(__always)
    func typeOrIgnorable(_ c: UInt32) -> UInt16 { props(c) & 7 }

    func dotType(_ c: UInt32) -> UInt16 {
        let p = props(c)
        if p & CaseProperties.exception == 0 { return p & CaseProperties.dotMask }
        return (exc(Int(p >> 4)) >> 7) & CaseProperties.dotMask
    }

    // ------------------------------------------------------------ the conditions of SpecialCasing

    /// The code points of the context in one direction from the code point being mapped.
    private func walk(_ context: CaseContext?, forward: Bool, _ visit: (UInt32) -> Bool?) -> Bool {
        guard let context else { return false }
        var at = forward ? context.limit : context.start - 1
        while forward ? at < context.upper : at >= context.lower {
            if let answer = visit(context.text[at]) { return answer }
            at += forward ? 1 : -1
        }
        return false
    }

    func isFollowedByCasedLetter(_ context: CaseContext?, forward: Bool) -> Bool {
        walk(context, forward: forward) { c in
            let type = typeOrIgnorable(c)
            if type & CaseProperties.ignorable != 0 { return nil }
            return type != 0
        }
    }

    func isPrecededBySoftDotted(_ context: CaseContext?) -> Bool {
        walk(context, forward: false) { c in
            let dot = dotType(c)
            if dot == CaseProperties.softDotted { return true }
            return dot != CaseProperties.otherAccent ? false : nil
        }
    }

    func isPrecededByI(_ context: CaseContext?) -> Bool {
        walk(context, forward: false) { c in
            if c == 0x49 { return true }
            return dotType(c) != CaseProperties.otherAccent ? false : nil
        }
    }

    func isFollowedByMoreAbove(_ context: CaseContext?) -> Bool {
        walk(context, forward: true) { c in
            let dot = dotType(c)
            if dot == CaseProperties.above { return true }
            return dot != CaseProperties.otherAccent ? false : nil
        }
    }

    func isFollowedByDotAbove(_ context: CaseContext?) -> Bool {
        walk(context, forward: true) { c in
            if c == 0x307 { return true }
            return dotType(c) != CaseProperties.otherAccent ? false : nil
        }
    }

    // ------------------------------------------------------------ the full mappings

    /// The UTF-16 units of the exceptions from `at`, as code points.
    private func text(_ at: Int, _ count: Int) -> [UInt32] {
        var out: [UInt32] = []
        var index = at
        while index < at + count {
            let unit = UInt32(exc(index))
            if unit & 0xFC00 == 0xD800, index + 1 < at + count {
                out.append(0x10000 + ((unit - 0xD800) << 10) + (UInt32(exc(index + 1)) - 0xDC00))
                index += 2
            } else {
                out.append(unit)
                index += 1
            }
        }
        return out
    }

    @inline(__always)
    private func result(_ value: UInt32, _ c: UInt32) -> CaseResult { value == c ? .unchanged : .code(value) }

    @inline(__always)
    private func applyDelta(_ excWord: UInt16, _ delta: UInt32, _ c: UInt32) -> UInt32 {
        excWord & CaseProperties.deltaIsNegative == 0 ? c &+ delta : c &- delta
    }

    /// ucase_toFullLower of ICU4C.
    func toFullLower(_ c: UInt32, _ context: CaseContext?, _ locale: CaseLocale) -> CaseResult {
        let p = props(c)
        if p & CaseProperties.exception == 0 {
            if p & 2 != 0 { return .code(UInt32(Int32(c) + CaseProperties.delta(p))) }
            return .unchanged
        }
        let first = Int(p >> 4) + 1
        let excWord = exc(first - 1)
        if excWord & CaseProperties.conditionalSpecial != 0 {
            if locale == .lithuanian && (((c == 0x49 || c == 0x4A || c == 0x12E) && isFollowedByMoreAbove(context)) || c == 0xCC || c == 0xCD || c == 0x128) {
                switch c {
                case 0x49: return .text([0x69, 0x307])
                case 0x4A: return .text([0x6A, 0x307])
                case 0x12E: return .text([0x12F, 0x307])
                case 0xCC: return .text([0x69, 0x307, 0x300])
                case 0xCD: return .text([0x69, 0x307, 0x301])
                default: return .text([0x69, 0x307, 0x303])
                }
            } else if locale == .turkish && c == 0x130 {
                return .code(0x69)
            } else if locale == .turkish && c == 0x307 && isPrecededByI(context) {
                return .text([])
            } else if locale == .turkish && c == 0x49 && !isFollowedByDotAbove(context) {
                return .code(0x131)
            } else if c == 0x130 {
                return .text([0x69, 0x307])
            } else if c == 0x3A3 && !isFollowedByCasedLetter(context, forward: true) && isFollowedByCasedLetter(context, forward: false) {
                return .code(0x3C2)   // final sigma
            }
        } else if CaseProperties.hasSlot(excWord, CaseProperties.slotFullMappings) {
            let (full, at) = slot(excWord, CaseProperties.slotFullMappings, first)
            let length = Int(full & 0xF)
            if length != 0 { return .text(text(at + 1, length)) }
        }
        if CaseProperties.hasSlot(excWord, CaseProperties.slotDelta) && p & 2 != 0 {
            return .code(applyDelta(excWord, slot(excWord, CaseProperties.slotDelta, first).value, c))
        }
        if CaseProperties.hasSlot(excWord, CaseProperties.slotLower) {
            return result(slot(excWord, CaseProperties.slotLower, first).value, c)
        }
        return .unchanged
    }

    /// toUpperOrTitle of ICU4C (ucase_toFullUpper, ucase_toFullTitle).
    func toUpperOrTitle(_ c: UInt32, _ context: CaseContext?, _ locale: CaseLocale, upper: Bool) -> CaseResult {
        let p = props(c)
        if p & CaseProperties.exception == 0 {
            if p & CaseProperties.typeMask == CaseProperties.lower { return .code(UInt32(Int32(c) + CaseProperties.delta(p))) }
            return .unchanged
        }
        let first = Int(p >> 4) + 1
        let excWord = exc(first - 1)
        if excWord & CaseProperties.conditionalSpecial != 0 {
            if locale == .turkish && c == 0x69 {
                return .code(0x130)
            } else if locale == .lithuanian && c == 0x307 && isPrecededBySoftDotted(context) {
                return .text([])
            } else if c == 0x587 {
                // ech-yiwn: ԵՎ in Eastern Armenian, else ԵՒ.
                if locale == .armenian { return .text(upper ? [0x535, 0x54E] : [0x535, 0x57E]) }
                return .text(upper ? [0x535, 0x552] : [0x535, 0x582])
            }
        } else if CaseProperties.hasSlot(excWord, CaseProperties.slotFullMappings) {
            var (full, at) = slot(excWord, CaseProperties.slotFullMappings, first)
            at += 1
            at += Int(full & 0xF)          // the lower case string
            full >>= 4
            at += Int(full & 0xF)          // the folding string
            full >>= 4
            if upper {
                full &= 0xF
            } else {
                at += Int(full & 0xF)      // the upper case string
                full = (full >> 4) & 0xF
            }
            if full != 0 { return .text(text(at, Int(full))) }
        }
        if CaseProperties.hasSlot(excWord, CaseProperties.slotDelta) && p & CaseProperties.typeMask == CaseProperties.lower {
            return .code(applyDelta(excWord, slot(excWord, CaseProperties.slotDelta, first).value, c))
        }
        let index: Int
        if !upper && CaseProperties.hasSlot(excWord, CaseProperties.slotTitle) {
            index = CaseProperties.slotTitle
        } else if CaseProperties.hasSlot(excWord, CaseProperties.slotUpper) {
            index = CaseProperties.slotUpper
        } else {
            return .unchanged
        }
        return result(slot(excWord, index, first).value, c)
    }

    /// ucase_toFullFolding of ICU4C. `turkic`: U_FOLD_CASE_EXCLUDE_SPECIAL_I (I folds to dotless ı, İ to i).
    func toFullFolding(_ c: UInt32, turkic: Bool) -> CaseResult {
        let p = props(c)
        if p & CaseProperties.exception == 0 {
            if p & 2 != 0 { return .code(UInt32(Int32(c) + CaseProperties.delta(p))) }
            return .unchanged
        }
        let first = Int(p >> 4) + 1
        let excWord = exc(first - 1)
        if excWord & CaseProperties.conditionalFold != 0 {
            if !turkic {
                if c == 0x49 { return .code(0x69) }
                if c == 0x130 { return .text([0x69, 0x307]) }
            } else {
                if c == 0x49 { return .code(0x131) }
                if c == 0x130 { return .code(0x69) }
            }
        } else if CaseProperties.hasSlot(excWord, CaseProperties.slotFullMappings) {
            var (full, at) = slot(excWord, CaseProperties.slotFullMappings, first)
            at += 1
            at += Int(full & 0xF)
            full = (full >> 4) & 0xF
            if full != 0 { return .text(text(at, Int(full))) }
        }
        if excWord & CaseProperties.noSimpleCaseFolding != 0 { return .unchanged }
        if CaseProperties.hasSlot(excWord, CaseProperties.slotDelta) && p & 2 != 0 {
            return .code(applyDelta(excWord, slot(excWord, CaseProperties.slotDelta, first).value, c))
        }
        let index: Int
        if CaseProperties.hasSlot(excWord, CaseProperties.slotFold) {
            index = CaseProperties.slotFold
        } else if CaseProperties.hasSlot(excWord, CaseProperties.slotLower) {
            index = CaseProperties.slotLower
        } else {
            return .unchanged
        }
        return result(slot(excWord, index, first).value, c)
    }
}
