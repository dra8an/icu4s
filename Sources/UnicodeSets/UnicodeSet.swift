// A set of code points and strings (decision 133): ICU4C's UnicodeSet without its builder internals. The code points are
// an inversion list (the boundaries of the ranges), as in ICU4C and ICU4X's CodePointInversionList; the strings are kept
// sorted in ICU4C's order (UTF-16 code units). Patterns ("[[:L:]-[a-z]]", "\p{Script=Greek}") are in Pattern.swift. The
// public API is a draft for the user's review (Docs: "New components 2026-11-21").

/// A set of Unicode code points and strings. ICU4C's UnicodeSet.
public struct UnicodeSet: Sendable, Hashable {
    /// The boundaries: the first code point of each range, then the first one after it (0x110000 at the most).
    var list: [UInt32]
    /// The strings that are not one code point, sorted by UTF-16 code units, each once.
    var strings: [String]

    /// The empty set.
    public init() { (list, strings) = ([], []) }

    /// The code points of a range.
    public init(_ range: ClosedRange<UInt32>) {
        (list, strings) = ([], [])
        insert(range)
    }

    package init(list: [UInt32], strings: [String] = []) { (self.list, self.strings) = (list, strings) }

    // The strings are compared and hashed by their scalars, as ICU4C compares code units (code review, 2026-11-29: the
    // synthesized members compared them with String's ==, canonical equivalence, so "[{ae\u{301}}]" == "[{a\u{E1}}]").
    public static func == (lhs: UnicodeSet, rhs: UnicodeSet) -> Bool {
        lhs.list == rhs.list && lhs.strings.count == rhs.strings.count
            && zip(lhs.strings, rhs.strings).allSatisfy { $0.unicodeScalars.elementsEqual($1.unicodeScalars) }
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(list)
        hasher.combine(strings.count)
        for string in strings {
            for scalar in string.unicodeScalars { hasher.combine(scalar.value) }
            hasher.combine(0xFFFF_FFFF as UInt32)   // the end of a string
        }
    }

    // ------------------------------------------------------------------------------------------------ queries

    /// True when the set has no code point and no string.
    public var isEmpty: Bool { list.isEmpty && strings.isEmpty }

    /// The ranges of code points, in order.
    public var ranges: [ClosedRange<UInt32>] { stride(from: 0, to: list.count, by: 2).map { list[$0]...(list[$0 + 1] - 1) } }

    /// The strings of more or less than one code point, in ICU4C's order.
    public var multiCodePointStrings: [String] { strings }

    /// The number of code points and strings (ICU4C's size()).
    public var count: Int { stride(from: 0, to: list.count, by: 2).reduce(strings.count) { $0 + Int(list[$1 + 1] - list[$1]) } }

    /// Whether the set has the code point.
    public func contains(_ c: UInt32) -> Bool {
        // The number of boundaries at or below c, odd inside a range: a binary search without branches for the last
        // of them (S2, 2026-11-24).
        list.withUnsafeBufferPointer { bounds in
            guard !bounds.isEmpty else { return false }
            var low = 0, n = bounds.count
            while n > 1 {
                let half = n / 2
                low = bounds[low + half] <= c ? low + half : low
                n -= half
            }
            return (bounds[low] <= c ? low + 1 : 0) & 1 == 1
        }
    }

    /// Whether the set has the code point.
    public func contains(_ scalar: Unicode.Scalar) -> Bool { contains(scalar.value) }

    /// A string of one code point is that code point; others are looked up among the strings.
    public func contains(_ string: String) -> Bool {
        let scalars = string.unicodeScalars
        if scalars.count == 1 { return contains(scalars.first!) }
        return strings.contains { $0.unicodeScalars.elementsEqual(scalars) }
    }

    // ------------------------------------------------------------------------------------------------ changes

    /// Merges 2 inversion lists by an operation on "inside".
    static func merge(_ a: [UInt32], _ b: [UInt32], _ op: (Bool, Bool) -> Bool) -> [UInt32] {
        var result: [UInt32] = []
        result.reserveCapacity(a.count + b.count)
        var i = 0, j = 0, inA = false, inB = false, inResult = false
        while i < a.count || j < b.count {
            let x = min(i < a.count ? a[i] : .max, j < b.count ? b[j] : .max)
            if i < a.count && a[i] == x { inA.toggle(); i += 1 }
            if j < b.count && b[j] == x { inB.toggle(); j += 1 }
            let inside = op(inA, inB)
            if inside != inResult {
                result.append(x)
                inResult = inside
            }
        }
        return result
    }

    static func before(_ a: String, _ b: String) -> Bool { a.utf16.lexicographicallyPrecedes(b.utf16) }

    /// Adds the code points of a range (those above U+10FFFF are left out).
    public mutating func insert(_ range: ClosedRange<UInt32>) {
        let high = min(range.upperBound, 0x10FFFF)
        guard range.lowerBound <= high else { return }
        list = UnicodeSet.merge(list, [range.lowerBound, high + 1]) { $0 || $1 }
    }

    /// Adds a code point.
    public mutating func insert(_ scalar: Unicode.Scalar) { insert(scalar.value...scalar.value) }

    /// A string of one code point inserts that code point.
    public mutating func insert(_ string: String) {
        let scalars = string.unicodeScalars
        if scalars.count == 1 { insert(scalars.first!); return }
        guard !strings.contains(where: { $0.unicodeScalars.elementsEqual(scalars) }) else { return }
        let at = strings.firstIndex { UnicodeSet.before(string, $0) } ?? strings.count
        strings.insert(string, at: at)
    }

    /// Removes the code points of a range; the strings stay.
    public mutating func remove(_ range: ClosedRange<UInt32>) {
        list = UnicodeSet.merge(list, [range.lowerBound, min(range.upperBound, 0x10FFFF) + 1]) { $0 && !$1 }
    }

    /// Adds the code points and strings of another set.
    public mutating func formUnion(_ other: UnicodeSet) {
        list = UnicodeSet.merge(list, other.list) { $0 || $1 }
        for string in other.strings { insert(string) }
    }

    /// Keeps only the code points and strings that the other set has too.
    public mutating func formIntersection(_ other: UnicodeSet) {
        list = UnicodeSet.merge(list, other.list) { $0 && $1 }
        strings = strings.filter { s in other.strings.contains { $0.unicodeScalars.elementsEqual(s.unicodeScalars) } }
    }

    /// Removes the code points and strings of another set.
    public mutating func subtract(_ other: UnicodeSet) {
        list = UnicodeSet.merge(list, other.list) { $0 && !$1 }
        strings = strings.filter { s in !other.strings.contains { $0.unicodeScalars.elementsEqual(s.unicodeScalars) } }
    }

    /// Keeps the code points and strings that are in one of the two sets but not in both.
    public mutating func formSymmetricDifference(_ other: UnicodeSet) {
        list = UnicodeSet.merge(list, other.list) { $0 != $1 }
        for string in other.strings {
            if let at = strings.firstIndex(where: { $0.unicodeScalars.elementsEqual(string.unicodeScalars) }) { strings.remove(at: at) } else { insert(string) }
        }
    }

    /// The code points that are not in the set; the strings stay (ICU4C's complement()).
    public mutating func complement() { list = UnicodeSet.merge(list, [0, 0x110000]) { !$0 && $1 } }

    /// Removes the strings; the code points stay.
    public mutating func removeAllStrings() { strings = [] }

    /// The code points and strings of both sets.
    public func union(_ other: UnicodeSet) -> UnicodeSet { var copy = self; copy.formUnion(other); return copy }
    /// The code points and strings that both sets have.
    public func intersection(_ other: UnicodeSet) -> UnicodeSet { var copy = self; copy.formIntersection(other); return copy }
    /// This set without the code points and strings of the other.
    public func subtracting(_ other: UnicodeSet) -> UnicodeSet { var copy = self; copy.subtract(other); return copy }
    /// The code points and strings that are in one of the two sets but not in both.
    public func symmetricDifference(_ other: UnicodeSet) -> UnicodeSet { var copy = self; copy.formSymmetricDifference(other); return copy }
    /// The code points that are not in the set; the strings stay (ICU4C's complement()).
    public func complemented() -> UnicodeSet { var copy = self; copy.complement(); return copy }

    // Comparisons (decision 152), with the names of Swift's SetAlgebra (the set has code points and strings, so it does
    // not conform: SetAlgebra has one Element). ICU4C's containsAll is isSuperset(of:), containsNone isDisjoint(with:),
    // containsSome !isDisjoint(with:).

    /// True when every code point and string of the other set is in this one (ICU4C's containsAll).
    public func isSuperset(of other: UnicodeSet) -> Bool {
        UnicodeSet.merge(other.list, list) { $0 && !$1 }.isEmpty && other.strings.allSatisfy { contains($0) }
    }

    /// True when every code point and string of this set is in the other one.
    public func isSubset(of other: UnicodeSet) -> Bool { other.isSuperset(of: self) }

    /// True when the sets have no code point and no string in common (ICU4C's containsNone).
    public func isDisjoint(with other: UnicodeSet) -> Bool {
        UnicodeSet.merge(list, other.list) { $0 && $1 }.isEmpty && !strings.contains { other.contains($0) }
    }

    /// True when this set is a subset of the other one and not equal to it.
    public func isStrictSubset(of other: UnicodeSet) -> Bool { self != other && isSubset(of: other) }

    /// True when this set is a superset of the other one and not equal to it.
    public func isStrictSuperset(of other: UnicodeSet) -> Bool { self != other && isSuperset(of: other) }

    // ------------------------------------------------------------------------------------------------ pattern

    /// The pattern of the set, as ICU4C's toPattern(false) writes it for a set that was not made from a pattern
    /// (UnicodeSet::_generatePattern): ranges, then the strings in braces; "[^...]" when that is shorter.
    public var pattern: String {
        var out = "["
        var i = 0
        var limit = list.count
        // The complement form, when the set has at least 2 ranges, starts at 0, ends at U+10FFFF, and has no strings.
        if list.count >= 4 && list[0] == 0 && list[list.count - 1] == 0x110000 && strings.isEmpty {
            out += "^"
            i = 1
            limit -= 1
        }
        func range(_ start: UInt32, _ end: UInt32) {
            UnicodeSet.append(start, to: &out)
            if start != end {
                if start + 1 != end || start == 0xDBFF { out += "-" }
                UnicodeSet.append(end, to: &out)
            }
        }
        // The inverse form reads the boundaries from index 1: the ranges of the complement, the last ending at 0x10FFFF.
        func bound(_ k: Int) -> UInt32 { k < list.count ? list[k] : 0x110000 }
        while i < limit {
            let start = bound(i), end = bound(i + 1) - 1
            if !(0xD800...0xDBFF).contains(end) {
                range(start, end)
                i += 2
            } else {
                // A range that ends with a lead surrogate: write the ranges of trail surrogates first (as ICU4C).
                let firstLead = i
                i += 2
                while i < limit && bound(i) <= 0xDBFF { i += 2 }
                let firstAfterLead = i
                while i < limit && bound(i) <= 0xDFFF {
                    range(bound(i), bound(i + 1) - 1)
                    i += 2
                }
                var j = firstLead
                while j < firstAfterLead {
                    range(bound(j), bound(j + 1) - 1)
                    j += 2
                }
            }
        }
        for string in strings {
            out += "{"
            for scalar in string.unicodeScalars { UnicodeSet.append(scalar.value, to: &out) }
            out += "}"
        }
        return out + "]"
    }

    /// ICU4C's _appendToPat: controls, surrogates and noncharacters as \uXXXX or \UXXXXXXXX; the syntax characters and
    /// Pattern_White_Space after a backslash.
    static func append(_ c: UInt32, to out: inout String) {
        let alwaysEscaped = c < 0x20 || (0x7F...0x9F).contains(c) || (0xD800...0xDFFF).contains(c) || (0xFDD0...0xFDEF).contains(c) || c & 0xFFFE == 0xFFFE
        if alwaysEscaped {
            let hex = String(c, radix: 16, uppercase: true)
            out += c <= 0xFFFF ? "\\u" + String(repeating: "0", count: 4 - hex.count) + hex : "\\U" + String(repeating: "0", count: 8 - hex.count) + hex
            return
        }
        switch c {
        case 0x5B, 0x5D, 0x2D, 0x5E, 0x26, 0x5C, 0x7B, 0x7D, 0x3A, 0x24: out += "\\"
        case 0x09...0x0D, 0x20, 0x85, 0x200E, 0x200F, 0x2028, 0x2029: out += "\\"
        default: break
        }
        out.unicodeScalars.append(Unicode.Scalar(c)!)
    }
}
